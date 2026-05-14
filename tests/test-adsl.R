# Tests for ADSL.
# Run via: Rscript -e 'testthat::test_dir("tests")'
library(testthat)

# Load setup + helpers
source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))

adsl <- load_adam("adsl")
dm   <- read_pharmaverse("dm")

# Reusable spec sheet
spec <- read_metadata_spec("adsl")


test_that("ADSL has one row per USUBJID", {
  expect_false(anyDuplicated(adsl$USUBJID) > 0)
  expect_equal(nrow(adsl), nrow(dm))
})

test_that("Every subject in DM appears in ADSL", {
  missing <- setdiff(dm$USUBJID, adsl$USUBJID)
  expect_length(missing, 0)
})

test_that("SAFFL, ITTFL, EFFFL are Y/N (no missings)", {
  for (v in c("SAFFL", "ITTFL", "EFFFL")) {
    expect_true(all(adsl[[v]] %in% c("Y", "N")),
                info = sprintf("%s has unexpected values: %s",
                               v, paste(setdiff(unique(adsl[[v]]), c("Y","N")), collapse=",")))
  }
})

test_that("SAFFL=Y subjects match randomized-and-treated population", {
  # Screen failures should not be in safety pop.
  expect_equal(sum(adsl$ARM == "Screen Failure" & adsl$SAFFL == "Y"), 0)
  # All Placebo + Xanomeline subjects should be in safety pop.
  expect_equal(sum(adsl$SAFFL == "Y"), 254)
})

test_that("ITTFL matches randomized subjects (not Screen Failure)", {
  expect_equal(sum(adsl$ITTFL == "Y"), 254)
  expect_equal(sum(adsl$ARM == "Screen Failure" & adsl$ITTFL == "Y"), 0)
})

test_that("TRTSDT <= TRTEDT where both are present", {
  has_both <- !is.na(adsl$TRTSDT) & !is.na(adsl$TRTEDT)
  expect_true(all(adsl$TRTSDT[has_both] <= adsl$TRTEDT[has_both]))
})

test_that("TRTDURD = TRTEDT - TRTSDT + 1 where treatment dates present", {
  has_both <- !is.na(adsl$TRTSDT) & !is.na(adsl$TRTEDT)
  expected <- as.integer(adsl$TRTEDT[has_both] - adsl$TRTSDT[has_both] + 1)
  expect_equal(as.integer(adsl$TRTDURD[has_both]), expected)
})

test_that("AGEGR1 has only the three documented levels", {
  expect_setequal(unique(adsl$AGEGR1), c("<65", "65-80", ">80"))
})

test_that("AGEGR1N agrees with AGEGR1", {
  expect_true(all(
    (adsl$AGEGR1 == "<65"   & adsl$AGEGR1N == 1) |
    (adsl$AGEGR1 == "65-80" & adsl$AGEGR1N == 2) |
    (adsl$AGEGR1 == ">80"   & adsl$AGEGR1N == 3),
    na.rm = TRUE
  ))
})

test_that("SEXN agrees with SEX", {
  expect_true(all(
    (adsl$SEX == "M" & adsl$SEXN == 1) | (adsl$SEX == "F" & adsl$SEXN == 2),
    na.rm = TRUE
  ))
})

test_that("EOSSTT is one of COMPLETED / DISCONTINUED", {
  expect_true(all(adsl$EOSSTT %in% c("COMPLETED", "DISCONTINUED")))
})

test_that("EOTSTT matches EOSSTT (current derivation)", {
  expect_equal(adsl$EOTSTT, adsl$EOSSTT, ignore_attr = TRUE)
})

test_that("DCSREAS only populated when EOSSTT = DISCONTINUED", {
  expect_equal(sum(!is.na(adsl$DCSREAS) & adsl$EOSSTT == "COMPLETED"), 0)
})

test_that("Death info is internally consistent", {
  # If DTHFL=Y then DTHDT should be non-missing.
  expect_equal(sum(adsl$DTHFL == "Y" & is.na(adsl$DTHDT), na.rm = TRUE), 0)
  # DTHDT non-missing => DTHFL=Y
  expect_equal(sum(!is.na(adsl$DTHDT) & (is.na(adsl$DTHFL) | adsl$DTHFL != "Y")), 0)
})

test_that("TRT01P = ARM and TRT01A = ACTARM", {
  expect_equal(adsl$TRT01P, adsl$ARM,    ignore_attr = TRUE)
  expect_equal(adsl$TRT01A, adsl$ACTARM, ignore_attr = TRUE)
})

test_that("All spec variables are present in ADSL", {
  missing_spec <- setdiff(toupper(spec$variable), names(adsl))
  if (length(missing_spec) > 0) {
    fail(sprintf("Spec variables not in ADSL: %s",
                 paste(missing_spec, collapse = ",")))
  }
  expect_length(missing_spec, 0)
})

test_that("ADSL column order matches spec order", {
  expect_equal(names(adsl), toupper(spec$variable))
})

test_that("Spec labels are applied to every variable", {
  for (v in names(adsl)) {
    expect_false(is.null(attr(adsl[[v]], "label")),
                 info = sprintf("Missing label on %s", v))
  }
})
