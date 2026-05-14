# 04_adtte.R - Time-to-Event Analysis Dataset.
# Single parameter: TTDAE = Time to Discontinuation due to Adverse Event.
# Event   : DS record with DSDECOD == "ADVERSE EVENT".
# Censor  : (priority) death -> end of treatment -> last contact.
#
# Inputs : pharmaversesdtm::ds, data/adam/adsl.rds, data/adam/adae.rds
# Output : data/adam/adtte.rds

source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))

log_step("04_adtte: start")

# 1. Sources --------------------------------------------------------------
ds   <- read_pharmaverse("ds")
adsl <- load_adam("adsl")

# Pre-derive an analysis date on DS so derive_param_tte can use it.
# Prefix "DSST" yields DSSTDT (SDTM-naming-aligned).
ds_dt <- ds %>%
  derive_vars_dt(new_vars_prefix = "DSST", dtc = DSSTDTC) %>%
  select(-any_of("DSSTDTF"))


# 2. Event + censor sources -----------------------------------------------
# Event: first DS record with DSDECOD == "ADVERSE EVENT".
ae_disc_event <- event_source(
  dataset_name = "ds",
  filter       = DSCAT == "DISPOSITION EVENT" & DSDECOD == "ADVERSE EVENT",
  date         = DSSTDT,
  set_values_to = exprs(
    EVNTDESC = "Discontinued due to Adverse Event",
    SRCDOM   = "DS",
    SRCVAR   = "DSSTDTC",
    SRCSEQ   = DSSEQ
  )
)

# Censor #1: death (highest priority) - DTHDT carried on ADSL.
death_cnsr <- censor_source(
  dataset_name = "adsl",
  filter       = !is.na(DTHDT),
  date         = DTHDT,
  set_values_to = exprs(
    EVNTDESC = "Death",
    SRCDOM   = "ADSL",
    SRCVAR   = "DTHDT",
    SRCSEQ   = NA_integer_
  )
)

# Censor #2: end of treatment (TRTEDT) - applies to subjects still on study.
trtedt_cnsr <- censor_source(
  dataset_name = "adsl",
  filter       = !is.na(TRTEDT),
  date         = TRTEDT,
  set_values_to = exprs(
    EVNTDESC = "End of Treatment",
    SRCDOM   = "ADSL",
    SRCVAR   = "TRTEDT",
    SRCSEQ   = NA_integer_
  )
)

# Censor #3: last contact - fallback for subjects with neither death nor TRTEDT.
# Use the latest DS record date as a proxy for last subject contact.
last_contact <- ds_dt %>%
  group_by(STUDYID, USUBJID) %>%
  summarise(LASTDT = max(DSSTDT, na.rm = TRUE), .groups = "drop") %>%
  mutate(LASTDT = if_else(is.infinite(LASTDT), as.Date(NA), LASTDT))

last_cnsr <- censor_source(
  dataset_name = "lastcontact",
  filter       = !is.na(LASTDT),
  date         = LASTDT,
  set_values_to = exprs(
    EVNTDESC = "Last Contact",
    SRCDOM   = "DS",
    SRCVAR   = "DSSTDTC",
    SRCSEQ   = NA_integer_
  )
)


# 3. Build TTDAE parameter via admiral ------------------------------------
adtte_base <- derive_param_tte(
  dataset_adsl     = adsl %>% filter(SAFFL == "Y"),
  source_datasets  = list(ds = ds_dt, adsl = adsl, lastcontact = last_contact),
  start_date       = TRTSDT,
  event_conditions = list(ae_disc_event),
  censor_conditions = list(death_cnsr, trtedt_cnsr, last_cnsr),
  set_values_to = exprs(
    PARAMCD = "TTDAE",
    PARAM   = "Time to Discontinuation due to Adverse Event"
  )
)


# 4. Compute AVAL (days from start to event/censor) ------------------------
adtte_aval <- adtte_base %>%
  mutate(
    AVAL = as.numeric(ADT - STARTDT)
  )


# 5. Merge ADSL covariates for analysis -----------------------------------
adsl_cov <- adsl %>%
  select(USUBJID, ARM, ACTARM, AGE, SEX, SAFFL)

adtte_full <- adtte_aval %>%
  left_join(adsl_cov, by = "USUBJID")


# 6. Apply spec + save ----------------------------------------------------
adtte <- adtte_full %>%
  apply_metadata("adtte") %>%
  arrange(USUBJID)

log_step("ADTTE built: %d records, %d events (CNSR=0), %d censored",
         nrow(adtte), sum(adtte$CNSR == 0), sum(adtte$CNSR == 1))

save_adam(adtte, "adtte")

log_step("04_adtte: done")
