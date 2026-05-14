# Tests for XPT v5 export.
# Reads each xpt back with haven and verifies labels, lengths, types, and
# column order match the metadata spec.
library(testthat)
source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))

DATASETS <- c("adsl", "adae", "adlb", "adtte", "adqsadas")


test_that("All 5 XPT files exist", {
  for (ds in DATASETS) {
    p <- file.path(PATH_XPT, paste0(ds, ".xpt"))
    expect_true(file.exists(p), info = sprintf("missing: %s", p))
  }
})


# Per-dataset checks ------------------------------------------------------
for (ds in DATASETS) {
  spec_ds <- read_metadata_spec(ds)
  xpt_df  <- haven::read_xpt(file.path(PATH_XPT, paste0(ds, ".xpt")))
  rds_df  <- load_adam(ds)

  test_that(sprintf("%s: row count round-trips", toupper(ds)), {
    expect_equal(nrow(xpt_df), nrow(rds_df))
  })

  test_that(sprintf("%s: column names match spec in spec order", toupper(ds)), {
    expect_equal(names(xpt_df), toupper(spec_ds$variable))
  })

  test_that(sprintf("%s: every variable has a non-empty label", toupper(ds)), {
    for (v in names(xpt_df)) {
      lbl <- attr(xpt_df[[v]], "label")
      expect_true(!is.null(lbl) && nzchar(lbl),
                  info = sprintf("%s.%s label missing", toupper(ds), v))
    }
  })

  test_that(sprintf("%s: labels match spec exactly", toupper(ds)), {
    for (i in seq_len(nrow(spec_ds))) {
      v <- toupper(spec_ds$variable[i])
      expect_equal(attr(xpt_df[[v]], "label"), spec_ds$label[i],
                   info = sprintf("%s.%s", toupper(ds), v))
    }
  })

  test_that(sprintf("%s: variable types align with spec", toupper(ds)), {
    for (i in seq_len(nrow(spec_ds))) {
      v <- toupper(spec_ds$variable[i])
      expected_char <- spec_ds$type[i] == "character"
      got_char      <- is.character(xpt_df[[v]])
      expect_equal(got_char, expected_char,
                   info = sprintf("%s.%s expected %s, got %s",
                                  toupper(ds), v,
                                  if (expected_char) "character" else "numeric",
                                  class(xpt_df[[v]])[1]))
    }
  })

  test_that(sprintf("%s: character variable lengths do not exceed spec", toupper(ds)), {
    for (i in seq_len(nrow(spec_ds))) {
      if (spec_ds$type[i] != "character") next
      v <- toupper(spec_ds$variable[i])
      max_obs <- max(nchar(xpt_df[[v]]), na.rm = TRUE)
      if (is.infinite(max_obs)) max_obs <- 0
      expect_true(max_obs <= spec_ds$length[i],
                  info = sprintf("%s.%s observed length %d > spec length %d",
                                 toupper(ds), v, max_obs, spec_ds$length[i]))
    }
  })
}
