# Tests for ADTTE.
library(testthat)
source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))

adtte <- load_adam("adtte")
adsl  <- load_adam("adsl")
spec  <- read_metadata_spec("adtte")


test_that("ADTTE has one record per SAFFL=Y subject", {
  saf_n <- sum(adsl$SAFFL == "Y")
  expect_equal(nrow(adtte), saf_n)
  expect_false(anyDuplicated(adtte$USUBJID) > 0)
})

test_that("PARAMCD is uniformly TTDAE", {
  expect_setequal(unique(adtte$PARAMCD), "TTDAE")
})

test_that("CNSR is 0 or 1", {
  expect_setequal(unique(adtte$CNSR), c(0, 1))
})

test_that("AVAL is non-negative for all subjects", {
  expect_true(all(adtte$AVAL >= 0, na.rm = TRUE))
})

test_that("Event subjects (CNSR=0) have EVNTDESC about AE discontinuation", {
  ev <- adtte %>% filter(CNSR == 0)
  expect_true(all(grepl("Adverse Event", ev$EVNTDESC, ignore.case = TRUE)))
})

test_that("All spec variables are present and in spec order", {
  expect_equal(names(adtte), toupper(spec$variable))
})

test_that("Spec labels are applied to every variable", {
  for (v in names(adtte)) {
    expect_false(is.null(attr(adtte[[v]], "label")))
  }
})
