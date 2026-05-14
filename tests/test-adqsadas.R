# Tests for ADQSADAS.
library(testthat)
source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))

adqs <- load_adam("adqsadas")
adsl <- load_adam("adsl")
spec <- read_metadata_spec("adqsadas")


test_that("ADQSADAS subjects are SAFFL=Y subjects in ADSL", {
  expect_setequal(unique(adqs$USUBJID), adsl$USUBJID[adsl$SAFFL == "Y"])
})

test_that("PARAMCD includes ACTOT and at least 11 ACITM items", {
  expect_true("ACTOT" %in% adqs$PARAMCD)
  n_items <- sum(grepl("^ACITM\\d+$", unique(adqs$PARAMCD)))
  expect_gte(n_items, 11)
})

test_that("ABLFL is Y at most once per (USUBJID, PARAMCD)", {
  per_grp <- adqs %>%
    filter(ABLFL == "Y") %>%
    count(USUBJID, PARAMCD)
  expect_true(all(per_grp$n == 1))
})

test_that("CHG = AVAL - BASE within tolerance", {
  has_chg <- !is.na(adqs$CHG)
  expect_equal(
    adqs$CHG[has_chg],
    adqs$AVAL[has_chg] - adqs$BASE[has_chg],
    tolerance = 1e-9
  )
})

test_that("ANL01FL=Y rows are only ACTOT at Baseline or Week 24", {
  anl <- adqs %>% filter(ANL01FL == "Y")
  expect_true(all(anl$PARAMCD == "ACTOT"))
  expect_setequal(unique(anl$AVISIT), c("Baseline", "Week 24"))
})

test_that("AVISITN is 0 for Baseline and equal to week number for Week visits", {
  bl_idx <- which(adqs$AVISIT == "Baseline")
  wk_idx <- which(grepl("^Week ", adqs$AVISIT))
  expect_true(all(adqs$AVISITN[bl_idx] == 0))
  expected <- as.integer(gsub("Week ", "", adqs$AVISIT[wk_idx]))
  expect_equal(adqs$AVISITN[wk_idx], expected)
})

test_that("EFFFL on ADSL is consistent with ADQSADAS post-baseline ACTOT", {
  eff_subjects <- adqs %>%
    filter(PARAMCD == "ACTOT", AVISITN > 0, !is.na(AVAL)) %>%
    pull(USUBJID) %>% unique()
  adsl_eff <- adsl$USUBJID[adsl$EFFFL == "Y"]
  expect_setequal(eff_subjects, adsl_eff)
})

test_that("All spec variables are present and in spec order", {
  expect_equal(names(adqs), toupper(spec$variable))
})

test_that("Spec labels are applied to every variable", {
  for (v in names(adqs)) {
    expect_false(is.null(attr(adqs[[v]], "label")))
  }
})
