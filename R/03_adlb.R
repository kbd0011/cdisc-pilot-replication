# 03_adlb.R - Laboratory Analysis Dataset (BDS).
# One row per (USUBJID, PARAMCD, ADT). Carries baseline + change-from-baseline
# derivations and ADSL covariates.
#
# Inputs : pharmaversesdtm::lb, data/adam/adsl.rds
# Output : data/adam/adlb.rds

source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))

log_step("03_adlb: start")

# 1. Sources --------------------------------------------------------------
lb   <- read_pharmaverse("lb")
adsl <- load_adam("adsl")


# 2. Merge ADSL covariates ------------------------------------------------
adsl_cov <- adsl %>%
  select(STUDYID, USUBJID, SUBJID, TRTSDT,
         ARM, ACTARM, AGE, SEX, SAFFL)

adlb_base <- lb %>%
  filter(!is.na(LBTESTCD), !is.na(LBSTRESN)) %>%
  derive_vars_merged(
    dataset_add = adsl_cov,
    by_vars     = exprs(STUDYID, USUBJID)
  )


# 3. Parameter mapping ----------------------------------------------------
adlb_param <- adlb_base %>%
  mutate(
    PARAMCD = LBTESTCD,
    PARAM   = if_else(is.na(LBSTRESU) | LBSTRESU == "",
                      LBTEST,
                      paste0(LBTEST, " (", LBSTRESU, ")"))
  )

# Sequential PARAMN per PARAMCD (stable ordering)
paramn_lookup <- adlb_param %>%
  distinct(PARAMCD) %>%
  arrange(PARAMCD) %>%
  mutate(PARAMN = row_number())

adlb_param <- adlb_param %>%
  left_join(paramn_lookup, by = "PARAMCD")


# 4. Visit mapping --------------------------------------------------------
# pharmaversesdtm VISIT levels: SCREENING 1, WEEK 2, WEEK 4, ..., WEEK 26
# (unscheduled/retest visits roll up to nearest scheduled visit).
adlb_visit <- adlb_param %>%
  mutate(
    AVISIT = case_when(
      grepl("SCREENING", VISIT, ignore.case = TRUE) ~ "Baseline",
      grepl("BASELINE",  VISIT, ignore.case = TRUE) ~ "Baseline",
      grepl("WEEK\\s+\\d+", VISIT) ~
        paste("Week", str_extract(VISIT, "\\d+")),
      TRUE ~ as.character(VISIT)
    ),
    AVISITN = case_when(
      AVISIT == "Baseline"        ~ 0L,
      str_detect(AVISIT, "^Week ") ~ as.integer(str_extract(AVISIT, "\\d+")),
      TRUE                         ~ NA_integer_
    )
  )


# 5. Analysis date + relative day -----------------------------------------
adlb_dt <- adlb_visit %>%
  derive_vars_dt(new_vars_prefix = "A", dtc = LBDTC) %>%
  select(-any_of("ADTF")) %>%
  mutate(
    ADY = if_else(
      !is.na(ADT) & !is.na(TRTSDT),
      as.integer(ADT - TRTSDT + if_else(ADT >= TRTSDT, 1L, 0L)),
      NA_integer_
    )
  )


# 6. Analysis values + reference range ------------------------------------
adlb_val <- adlb_dt %>%
  mutate(
    AVAL  = LBSTRESN,
    AVALC = if_else(is.na(LBSTRESN), LBSTRESC, NA_character_),
    ANRLO = LBSTNRLO,
    ANRHI = LBSTNRHI,
    ANRIND = case_when(
      !is.na(AVAL) & !is.na(ANRLO) & AVAL < ANRLO ~ "LOW",
      !is.na(AVAL) & !is.na(ANRHI) & AVAL > ANRHI ~ "HIGH",
      !is.na(AVAL) & !is.na(ANRLO) & !is.na(ANRHI) ~ "NORMAL",
      TRUE ~ NA_character_
    )
  )


# 7. Baseline flag + baseline value ---------------------------------------
# ABLFL = Y for the latest pre-treatment record per (USUBJID, PARAMCD).
# Compute on the pre-treatment subset, then join back so post-treatment rows
# get ABLFL = NA.
pre_bl <- adlb_val %>%
  filter(!is.na(ADT) & !is.na(TRTSDT) & ADT <= TRTSDT) %>%
  derive_var_extreme_flag(
    new_var = ABLFL,
    by_vars = exprs(USUBJID, PARAMCD),
    order   = exprs(ADT, LBSEQ),
    mode    = "last"
  ) %>%
  filter(ABLFL == "Y") %>%
  select(USUBJID, PARAMCD, LBSEQ, ABLFL)

adlb_bl <- adlb_val %>%
  left_join(pre_bl, by = c("USUBJID", "PARAMCD", "LBSEQ"))

# Carry baseline AVAL to all rows for that (USUBJID, PARAMCD)
baseline_lookup <- adlb_bl %>%
  filter(ABLFL == "Y") %>%
  select(USUBJID, PARAMCD, BASE = AVAL)

adlb_chg <- adlb_bl %>%
  left_join(baseline_lookup, by = c("USUBJID", "PARAMCD")) %>%
  mutate(
    CHG  = if_else(!is.na(AVAL) & !is.na(BASE), AVAL - BASE, NA_real_),
    PCHG = if_else(!is.na(CHG) & !is.na(BASE) & BASE != 0,
                   CHG / BASE * 100, NA_real_)
  )


# 8. Analysis flag ANL01FL = Y for baseline + scheduled post-baseline -----
adlb_anl <- adlb_chg %>%
  mutate(
    ANL01FL = if_else(
      (ABLFL == "Y") |
        (!is.na(AVISITN) & AVISITN > 0 & !is.na(AVAL)),
      "Y", NA_character_
    )
  )


# 9. Apply spec + save ----------------------------------------------------
adlb <- adlb_anl %>%
  apply_metadata("adlb") %>%
  arrange(USUBJID, PARAMCD, ADT)

log_step("ADLB built: %d rows across %d subjects, %d parameters",
         nrow(adlb), length(unique(adlb$USUBJID)),
         length(unique(adlb$PARAMCD)))

save_adam(adlb, "adlb")

log_step("03_adlb: done")
