# 02_adae.R - Adverse Events Analysis Dataset (OCCDS).
# One row per AE; carries treatment-emergent flag, occurrence flags by
# AESOC and AESOC+AEDECOD, and ADSL covariates.
#
# Inputs : pharmaversesdtm::ae, data/adam/adsl.rds
# Output : data/adam/adae.rds

source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))

log_step("02_adae: start")

# 1. Sources --------------------------------------------------------------
ae   <- read_pharmaverse("ae")
adsl <- load_adam("adsl")


# 2. Merge ADSL covariates onto AE ----------------------------------------
adsl_cov <- adsl %>%
  select(STUDYID, USUBJID, TRTSDT, TRTEDT,
         ARM, ACTARM, AGE, SEX, RACE, SAFFL)

adae_base <- ae %>%
  derive_vars_merged(
    dataset_add = adsl_cov,
    by_vars     = exprs(STUDYID, USUBJID)
  )


# 3. Date imputation: ASTDT from AESTDTC (month-level), AENDT from AEENDTC
# Month-level imputation: missing day -> 01; missing month -> 01 (i.e., Jan).
adae_dates <- adae_base %>%
  derive_vars_dt(
    new_vars_prefix    = "AST",
    dtc                = AESTDTC,
    highest_imputation = "M",
    date_imputation    = "first"
  ) %>%
  derive_vars_dt(
    new_vars_prefix    = "AEN",
    dtc                = AEENDTC,
    highest_imputation = "M",
    date_imputation    = "last"
  ) %>%
  select(-any_of(c("ASTDTF", "AENDTF")))


# 4. Analysis duration ADURN (days) ---------------------------------------
adae_dur <- adae_dates %>%
  derive_vars_duration(
    new_var      = ADURN,
    new_var_unit = ADURU,
    start_date   = ASTDT,
    end_date     = AENDT,
    out_unit     = "days",
    add_one      = TRUE,
    trunc_out    = FALSE
  )


# 5. Treatment-emergent flag ----------------------------------------------
# Standard window: TRTSDT <= ASTDT <= TRTEDT + 30 days.
adae_temf <- adae_dur %>%
  mutate(
    TRTEMFL = if_else(
      !is.na(ASTDT) & !is.na(TRTSDT) &
        ASTDT >= TRTSDT &
        (is.na(TRTEDT) | ASTDT <= TRTEDT + 30),
      "Y", "N"
    )
  )


# 6. Numeric severity ASEVN ------------------------------------------------
adae_sev <- adae_temf %>%
  mutate(
    ASEVN = case_when(
      AESEV == "MILD"     ~ 1L,
      AESEV == "MODERATE" ~ 2L,
      AESEV == "SEVERE"   ~ 3L,
      TRUE                ~ NA_integer_
    ),
    AREL = AEREL
  )


# 7. Occurrence flags ------------------------------------------------------
# AOCCFL  : 1st treatment-emergent AE per USUBJID
# AOCCSFL : 1st treatment-emergent AE per USUBJID + AESOC
# AOCCPFL : 1st treatment-emergent AE per USUBJID + AESOC + AEDECOD
# Ranking key: ASTDT (earliest), then AESEQ (lower) as tiebreaker.
# admiral::derive_var_extreme_flag has no `filter` arg in this version, so we
# compute on the TE subset and rejoin to ADAE; non-TE rows get NA flags.
te <- adae_sev %>%
  filter(TRTEMFL == "Y") %>%
  derive_var_extreme_flag(
    new_var = AOCCFL,
    by_vars = exprs(USUBJID),
    order   = exprs(ASTDT, AESEQ),
    mode    = "first"
  ) %>%
  derive_var_extreme_flag(
    new_var = AOCCSFL,
    by_vars = exprs(USUBJID, AESOC),
    order   = exprs(ASTDT, AESEQ),
    mode    = "first"
  ) %>%
  derive_var_extreme_flag(
    new_var = AOCCPFL,
    by_vars = exprs(USUBJID, AESOC, AEDECOD),
    order   = exprs(ASTDT, AESEQ),
    mode    = "first"
  ) %>%
  select(USUBJID, AESEQ, AOCCFL, AOCCSFL, AOCCPFL)

adae_occ <- adae_sev %>%
  left_join(te, by = c("USUBJID", "AESEQ"))


# 8. Analysis sequence number ASEQ ----------------------------------------
adae_seq <- adae_occ %>%
  arrange(USUBJID, ASTDT, AESEQ) %>%
  group_by(USUBJID) %>%
  mutate(ASEQ = row_number()) %>%
  ungroup()


# 9. Apply spec + save -----------------------------------------------------
adae <- adae_seq %>%
  apply_metadata("adae") %>%
  arrange(USUBJID, ASEQ)

log_step("ADAE built: %d AEs across %d subjects (%d treatment-emergent)",
         nrow(adae), length(unique(adae$USUBJID)), sum(adae$TRTEMFL == "Y"))

save_adam(adae, "adae")

log_step("02_adae: done")
