# Tests for ADLB.
library(testthat)
source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))

adlb <- load_adam("adlb")
adsl <- load_adam("adsl")
spec <- read_metadata_spec("adlb")


test_that("ADLB subjects are subset of SAFFL=Y subjects in ADSL", {
  adlb_subj <- unique(adlb$USUBJID)
  saf_subj  <- adsl$USUBJID[adsl$SAFFL == "Y"]
  expect_length(setdiff(adlb_subj, saf_subj), 0)
})

test_that("ABLFL is Y at most once per (USUBJID, PARAMCD)", {
  per_grp <- adlb %>%
    filter(ABLFL == "Y") %>%
    count(USUBJID, PARAMCD)
  expect_true(all(per_grp$n == 1))
})

test_that("Where ABLFL=Y, ADT is non-missing", {
  bl_idx <- which(adlb$ABLFL == "Y")
  expect_true(all(!is.na(adlb$ADT[bl_idx])))
})

test_that("BASE is non-NA when ABLFL=Y", {
  expect_equal(sum(adlb$ABLFL == "Y" & is.na(adlb$BASE), na.rm = TRUE), 0)
})

test_that("CHG = AVAL - BASE within numerical tolerance", {
  has_chg <- !is.na(adlb$CHG)
  expect_equal(
    adlb$CHG[has_chg],
    adlb$AVAL[has_chg] - adlb$BASE[has_chg],
    tolerance = 1e-9
  )
})

test_that("PCHG = CHG / BASE * 100 within tolerance, never on BASE=0", {
  has_pchg <- !is.na(adlb$PCHG)
  expect_equal(
    adlb$PCHG[has_pchg],
    adlb$CHG[has_pchg] / adlb$BASE[has_pchg] * 100,
    tolerance = 1e-9
  )
  # Never compute PCHG when baseline was zero
  expect_equal(sum(!is.na(adlb$PCHG) & adlb$BASE == 0, na.rm = TRUE), 0)
})

test_that("ANRIND is consistent with AVAL / ANRLO / ANRHI", {
  has_range <- !is.na(adlb$AVAL) & !is.na(adlb$ANRLO) & !is.na(adlb$ANRHI)
  lows  <- has_range & adlb$AVAL <  adlb$ANRLO
  highs <- has_range & adlb$AVAL >  adlb$ANRHI
  norms <- has_range & adlb$AVAL >= adlb$ANRLO & adlb$AVAL <= adlb$ANRHI
  expect_true(all(adlb$ANRIND[lows]  == "LOW"))
  expect_true(all(adlb$ANRIND[highs] == "HIGH"))
  expect_true(all(adlb$ANRIND[norms] == "NORMAL"))
})

test_that("AVISITN is 0 for Baseline and matches week number for Week visits", {
  bl <- adlb$AVISIT == "Baseline" & !is.na(adlb$AVISIT)
  expect_true(all(adlb$AVISITN[bl] == 0, na.rm = TRUE))
  wk <- !is.na(adlb$AVISIT) & grepl("^Week ", adlb$AVISIT)
  expected <- as.integer(gsub("Week ", "", adlb$AVISIT[wk]))
  expect_equal(adlb$AVISITN[wk], expected)
})

test_that("ANL01FL=Y includes all baseline and scheduled post-baseline records", {
  bl_idx   <- which(adlb$ABLFL == "Y")
  post_idx <- which(!is.na(adlb$AVISITN) & adlb$AVISITN > 0 & !is.na(adlb$AVAL))
  expect_true(all(adlb$ANL01FL[bl_idx]   == "Y"))
  expect_true(all(adlb$ANL01FL[post_idx] == "Y"))
})

test_that("PARAMN is constant per PARAMCD", {
  per_pcd <- adlb %>%
    group_by(PARAMCD) %>%
    summarise(n_distinct = n_distinct(PARAMN), .groups = "drop")
  expect_true(all(per_pcd$n_distinct == 1))
})

test_that("All spec variables are present and in spec order", {
  expect_equal(names(adlb), toupper(spec$variable))
})

test_that("Spec labels are applied to every variable", {
  for (v in names(adlb)) {
    expect_false(is.null(attr(adlb[[v]], "label")))
  }
})
