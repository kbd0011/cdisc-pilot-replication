# 05_adqsadas.R - ADAS-Cog Questionnaire Analysis Dataset (BDS).
# Primary efficacy endpoint: change from baseline in ADAS-Cog total score
# (PARAMCD=ACTOT) at Week 24.
#
# pharmaversesdtm does not ship the CDISC Pilot QS domain, so we read the
# canonical qs.xpt from data/raw/ (downloaded once from cdisc-org repo;
# data/raw/ is gitignored - see data/README.md).
#
# Inputs : data/raw/qs.xpt, data/adam/adsl.rds
# Output : data/adam/adqsadas.rds

source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))

log_step("05_adqsadas: start")

# 1. Sources --------------------------------------------------------------
qs_path <- file.path(PATH_RAW, "qs.xpt")
if (!file.exists(qs_path)) {
  cli::cli_abort(c(
    "QS source missing: {.file {qs_path}}",
    "i" = "Download from https://github.com/cdisc-org/sdtm-adam-pilot-project",
    "i" = "  raw URL: master/updated-pilot-submission-package/900172/m5/datasets/cdiscpilot01/tabulations/sdtm/qs.xpt"
  ))
}
qs   <- haven::read_xpt(qs_path)
adsl <- load_adam("adsl")


# 2. Filter to ADAS-Cog + Safety subjects ---------------------------------
qs_adas <- qs %>%
  filter(QSCAT == "ALZHEIMER'S DISEASE ASSESSMENT SCALE") %>%
  filter(USUBJID %in% adsl$USUBJID[adsl$SAFFL == "Y"])


# 3. Merge ADSL covariates ------------------------------------------------
adsl_cov <- adsl %>%
  select(STUDYID, USUBJID, SUBJID, TRTSDT,
         ARM, ACTARM, AGE, SEX, SAFFL, EFFFL)

adqs_base <- qs_adas %>%
  derive_vars_merged(
    dataset_add = adsl_cov,
    by_vars     = exprs(STUDYID, USUBJID)
  )


# 4. Parameter mapping ----------------------------------------------------
adqs_param <- adqs_base %>%
  mutate(
    PARAMCD = QSTESTCD,
    PARAM   = QSTEST
  )

# Sequential PARAMN, stable order: ACTOT first, then ACITM01..ACITM14.
paramn_lookup <- adqs_param %>%
  distinct(PARAMCD) %>%
  mutate(
    sort_key = case_when(
      PARAMCD == "ACTOT"             ~ 0L,
      grepl("^ACITM\\d+$", PARAMCD)  ~ as.integer(sub("ACITM", "", PARAMCD)),
      TRUE                            ~ 999L
    )
  ) %>%
  arrange(sort_key) %>%
  mutate(PARAMN = row_number()) %>%
  select(PARAMCD, PARAMN)

adqs_param <- adqs_param %>% left_join(paramn_lookup, by = "PARAMCD")


# 5. Visit mapping --------------------------------------------------------
adqs_visit <- adqs_param %>%
  mutate(
    AVISIT = case_when(
      grepl("BASELINE",  VISIT, ignore.case = TRUE) ~ "Baseline",
      grepl("SCREENING", VISIT, ignore.case = TRUE) ~ "Baseline",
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


# 6. Analysis date + relative day -----------------------------------------
adqs_dt <- adqs_visit %>%
  derive_vars_dt(new_vars_prefix = "A", dtc = QSDTC) %>%
  select(-any_of("ADTF")) %>%
  mutate(
    ADY = if_else(
      !is.na(ADT) & !is.na(TRTSDT),
      as.integer(ADT - TRTSDT + if_else(ADT >= TRTSDT, 1L, 0L)),
      NA_integer_
    )
  )


# 7. Analysis values ------------------------------------------------------
adqs_val <- adqs_dt %>%
  mutate(
    AVAL  = QSSTRESN,
    AVALC = if_else(is.na(QSSTRESN), QSSTRESC, NA_character_)
  )


# 8. Baseline flag + baseline value ---------------------------------------
# Pre-treatment subset per (USUBJID, PARAMCD), pick last, then join back.
pre_bl <- adqs_val %>%
  filter(!is.na(ADT) & !is.na(TRTSDT) & ADT <= TRTSDT) %>%
  derive_var_extreme_flag(
    new_var = ABLFL,
    by_vars = exprs(USUBJID, PARAMCD),
    order   = exprs(ADT, QSSEQ),
    mode    = "last"
  ) %>%
  filter(ABLFL == "Y") %>%
  select(USUBJID, PARAMCD, QSSEQ, ABLFL)

adqs_bl <- adqs_val %>%
  left_join(pre_bl, by = c("USUBJID", "PARAMCD", "QSSEQ"))

baseline_lookup <- adqs_bl %>%
  filter(ABLFL == "Y") %>%
  select(USUBJID, PARAMCD, BASE = AVAL)

adqs_chg <- adqs_bl %>%
  left_join(baseline_lookup, by = c("USUBJID", "PARAMCD")) %>%
  mutate(
    CHG  = if_else(!is.na(AVAL) & !is.na(BASE), AVAL - BASE, NA_real_),
    PCHG = if_else(!is.na(CHG) & !is.na(BASE) & BASE != 0,
                   CHG / BASE * 100, NA_real_)
  )


# 9. Primary-analysis flag (ANL01FL) --------------------------------------
# Y for Baseline + Week 24 records on PARAMCD=ACTOT (the primary endpoint).
adqs_anl <- adqs_chg %>%
  mutate(
    ANL01FL = if_else(
      PARAMCD == "ACTOT" &
        AVISIT %in% c("Baseline", "Week 24") &
        !is.na(AVAL),
      "Y", NA_character_
    )
  )


# 10. Refine ADSL EFFFL ---------------------------------------------------
# EFFFL = Y for safety subjects with >=1 post-baseline ACTOT measurement.
eff_subjects <- adqs_anl %>%
  filter(PARAMCD == "ACTOT", AVISITN > 0, !is.na(AVAL)) %>%
  pull(USUBJID) %>%
  unique()

adsl_upd <- adsl %>%
  mutate(EFFFL = if_else(SAFFL == "Y" & USUBJID %in% eff_subjects, "Y", "N"))

# Re-apply spec (preserves labels + ordering) and re-save ADSL.
adsl_upd <- adsl_upd %>% apply_metadata("adsl")
save_adam(adsl_upd, "adsl")
log_step("ADSL EFFFL refined: %d subjects flagged efficacy-evaluable",
         sum(adsl_upd$EFFFL == "Y"))


# 11. Apply ADQSADAS spec + save ------------------------------------------
adqsadas <- adqs_anl %>%
  apply_metadata("adqsadas") %>%
  arrange(USUBJID, PARAMN, AVISITN)

log_step("ADQSADAS built: %d rows, %d subjects, %d parameters",
         nrow(adqsadas), length(unique(adqsadas$USUBJID)),
         length(unique(adqsadas$PARAMCD)))

save_adam(adqsadas, "adqsadas")

log_step("05_adqsadas: done")
