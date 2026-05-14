# Tests for ADAE.
library(testthat)
source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))

adae <- load_adam("adae")
adsl <- load_adam("adsl")
spec <- read_metadata_spec("adae")


test_that("Every row has a TRTEMFL of Y or N", {
  expect_true(all(adae$TRTEMFL %in% c("Y", "N")))
})

test_that("TRTEMFL=Y subjects are subset of SAFFL=Y subjects in ADSL", {
  te_subj  <- unique(adae$USUBJID[adae$TRTEMFL == "Y"])
  saf_subj <- adsl$USUBJID[adsl$SAFFL == "Y"]
  expect_length(setdiff(te_subj, saf_subj), 0)
})

test_that("ASEVN matches AESEV", {
  expect_true(all(
    (adae$AESEV == "MILD"     & adae$ASEVN == 1) |
    (adae$AESEV == "MODERATE" & adae$ASEVN == 2) |
    (adae$AESEV == "SEVERE"   & adae$ASEVN == 3) |
    (is.na(adae$AESEV)        & is.na(adae$ASEVN))
  ))
})

test_that("AREL is identical to AEREL", {
  expect_equal(adae$AREL, adae$AEREL, ignore_attr = TRUE)
})

test_that("AOCCFL/AOCCSFL/AOCCPFL are only Y for treatment-emergent rows", {
  for (v in c("AOCCFL", "AOCCSFL", "AOCCPFL")) {
    n_violations <- sum(adae[[v]] == "Y" & adae$TRTEMFL != "Y", na.rm = TRUE)
    expect_equal(n_violations, 0,
                 info = sprintf("%s=Y on non-TE rows: %d", v, n_violations))
  }
})

test_that("AOCCFL=Y is unique per subject (one first AE per USUBJID)", {
  per_subj <- adae %>%
    filter(AOCCFL == "Y") %>%
    count(USUBJID)
  expect_true(all(per_subj$n == 1))
})

test_that("AOCCSFL=Y is unique per (USUBJID, AESOC)", {
  per_grp <- adae %>%
    filter(AOCCSFL == "Y") %>%
    count(USUBJID, AESOC)
  expect_true(all(per_grp$n == 1))
})

test_that("AOCCPFL=Y is unique per (USUBJID, AESOC, AEDECOD)", {
  per_grp <- adae %>%
    filter(AOCCPFL == "Y") %>%
    count(USUBJID, AESOC, AEDECOD)
  expect_true(all(per_grp$n == 1))
})

test_that("ASEQ is sequential 1..N per USUBJID", {
  per_subj <- adae %>%
    arrange(USUBJID, ASEQ) %>%
    group_by(USUBJID) %>%
    summarise(
      ok_start = ASEQ[1] == 1,
      ok_seq   = all(diff(ASEQ) == 1),
      .groups  = "drop"
    )
  expect_true(all(per_subj$ok_start))
  expect_true(all(per_subj$ok_seq))
})

test_that("ADURN is non-negative where computed", {
  has_both <- !is.na(adae$ASTDT) & !is.na(adae$AENDT)
  expect_true(all(adae$ADURN[has_both] >= 1, na.rm = TRUE))
})

test_that("All spec variables are present in ADAE", {
  missing_spec <- setdiff(toupper(spec$variable), names(adae))
  expect_length(missing_spec, 0)
})

test_that("ADAE column order matches spec order", {
  expect_equal(names(adae), toupper(spec$variable))
})

test_that("Spec labels are applied to every variable", {
  for (v in names(adae)) {
    expect_false(is.null(attr(adae[[v]], "label")))
  }
})
