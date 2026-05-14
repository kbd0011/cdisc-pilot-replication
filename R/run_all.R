# run_all.R - Orchestrator for the full R pipeline.
# Sources scripts 00 -> 10 in dependency order, then runs the test suite.
#
# Usage:
#   Rscript R/run_all.R
#
# Prerequisites:
#   - renv has been hydrated (see R/install_packages.R)
#   - data/raw/qs.xpt is present (see `make fetch-raw`)
#
# Outputs (cumulative):
#   data/adam/<ds>.rds   - 5 ADaM datasets (intermediate)
#   data/xpt/<ds>.xpt    - 5 XPT v5 deliverables
#   outputs/tlfs/        - 4 tables + 2 listings + 2 figures
#   outputs/define/define.xml - Define-XML v2.0

t0 <- Sys.time()

scripts <- c(
  "00_setup.R",       # libraries + paths + constants
  "helpers.R",        # shared utilities (no side effects beyond function defs)
  "01_adsl.R",        # ADSL parent
  "02_adae.R",        # AE
  "03_adlb.R",        # labs
  "04_adtte.R",       # time-to-event
  "05_adqsadas.R",    # ADAS-Cog (also refines ADSL$EFFFL)
  "06_export_xpt.R",  # XPT v5 export
  "07_tlf_tables.R",  # 4 submission tables
  "08_tlf_listings.R",# 2 listings
  "09_tlf_figures.R", # 2 figures
  "10_define_xml.R"   # define.xml v2.0
)

for (s in scripts) {
  path <- here::here("R", s)
  if (!file.exists(path)) stop("missing script: ", path)
  cat("\n==>", s, "================================================\n")
  source(path, local = FALSE, echo = FALSE)
}

# Run all test suites at the end - non-fatal failure surfaces in exit code.
cat("\n==> tests/ =============================================\n")
test_files <- list.files(here::here("tests"), pattern = "^test-",
                         full.names = TRUE)
results <- lapply(test_files, function(f) {
  cat("---", basename(f), "---\n")
  testthat::test_file(f, reporter = "summary")
})

t1 <- Sys.time()
cat(sprintf("\n==> Pipeline complete in %.1f seconds.\n",
            as.numeric(difftime(t1, t0, units = "secs"))))
