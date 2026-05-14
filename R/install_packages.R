# Phase 0 bootstrap: install all R packages, initialize renv, and run a smoke test.
# Run once after cloning, BEFORE attempting any of the pipeline scripts.
#
# Usage from repo root:
#   Rscript R/install_packages.R

# 0. Native build env ------------------------------------------------------
# On macOS, force Homebrew's pkg-config and libraries ahead of any Anaconda
# install. Without this, packages like xml2 link against /opt/anaconda3/lib
# with an @rpath that R cannot resolve at dyn.load time.
if (Sys.info()[["sysname"]] == "Darwin") {
  brew_pkgcfg <- c(
    "/opt/homebrew/opt/libxml2/lib/pkgconfig",
    "/opt/homebrew/opt/openssl@3/lib/pkgconfig",
    "/opt/homebrew/opt/freetype/lib/pkgconfig",
    "/opt/homebrew/opt/harfbuzz/lib/pkgconfig",
    "/opt/homebrew/lib/pkgconfig",
    "/opt/homebrew/share/pkgconfig"
  )
  Sys.setenv(PKG_CONFIG_PATH = paste(brew_pkgcfg, collapse = ":"))
  # xml2's configure script calls `xml2-config` via PATH. Homebrew's libxml2
  # is keg-only (in /opt/homebrew/opt/libxml2/bin), so we must put it first.
  brew_bin <- c(
    "/opt/homebrew/opt/libxml2/bin",
    "/opt/homebrew/opt/openssl@3/bin",
    "/opt/homebrew/bin"
  )
  Sys.setenv(PATH = paste(c(brew_bin, Sys.getenv("PATH")), collapse = ":"))
}

# 1. CRAN mirror -----------------------------------------------------------
options(repos = c(CRAN = "https://cloud.r-project.org"))

# 2. Build-from-source mode (works for Homebrew R 4.6 and CRAN binary R)
# Homebrew R cannot use type="both"; CRAN binary R can prefer binary.
is_homebrew_r <- grepl("homebrew", R.home(), ignore.case = TRUE) ||
                 grepl("/opt/homebrew", R.home())
if (is_homebrew_r) {
  options(pkgType = "source")
} else {
  options(pkgType = "both")
  options(install.packages.compile.from.source = "never")
}

# 3. Package list (per SETUP.md + DESCRIPTION) -----------------------------
# `tern` is excluded here: current CRAN tern requires R >= 4.4, so it's pinned
# to a historical version via remotes::install_version() below.
pkgs <- c(
  # bootstrap
  "renv", "remotes",
  # pharmaverse stack
  "admiral", "admiraldev",
  "pharmaversesdtm",
  "xportr", "metacore", "metatools",
  # TLFs (tern installed separately below)
  "rtables", "rlistings", "gtsummary", "flextable",
  # tidyverse / IO
  "dplyr", "tidyr", "purrr", "stringr", "lubridate",
  "haven", "readr", "yaml", "fs", "here", "cli",
  # survival + plotting
  "survival", "survminer", "ggplot2",
  # MMRM for efficacy table
  "mmrm",
  # testing + reproducibility
  "testthat", "waldo", "knitr", "rmarkdown",
  # XML for define.xml
  "xml2",
  # excel for metadata specs
  "readxl", "writexl"
)

to_install <- setdiff(pkgs, rownames(installed.packages()))
if (length(to_install) > 0) {
  message(sprintf("Installing %d packages from CRAN binaries ...", length(to_install)))
  install.packages(to_install, quiet = TRUE)
}

# Some packages don't ship macOS ARM64 binaries on CRAN and were skipped above.
# Retry from source (pure-R or with simple C++ deps that compile cleanly).
still_missing <- setdiff(pkgs, rownames(installed.packages()))
if (length(still_missing) > 0) {
  message(sprintf("Falling back to source for %d remaining packages: %s",
                  length(still_missing), paste(still_missing, collapse = ", ")))
  install.packages(still_missing, type = "source", quiet = TRUE)
}

# tern: current CRAN release requires R >= 4.4 (we have 4.3). Pin to 0.9.4,
# the last version compatible with R 4.3.
if (!requireNamespace("tern", quietly = TRUE)) {
  message("Installing tern 0.9.4 (last R-4.3-compatible release) ...")
  remotes::install_version("tern", version = "0.9.4", upgrade = "never", quiet = TRUE)
}

# mmrm depends on TMB which is binary-pinned to a specific Matrix ABI. If the
# Matrix version on disk has a newer ABI, TMB must be rebuilt from source.
matrix_ok <- tryCatch({
  suppressWarnings(library(TMB, quietly = TRUE))
  TRUE
}, warning = function(w) !grepl("ABI", conditionMessage(w)),
   error = function(e) FALSE)
if (!matrix_ok) {
  message("Rebuilding TMB from source to match installed Matrix ABI ...")
  install.packages("TMB", type = "source", quiet = TRUE)
}

# 4. Verify everything loads -----------------------------------------------
message("\n--- Verifying installs ---")
missing <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
if (length(missing) > 0) {
  stop("Packages failed to install: ", paste(missing, collapse = ", "))
}
message(sprintf("OK: all %d packages load.", length(pkgs)))

# 5. renv: initialize project library, hydrate from user library, snapshot
if (!requireNamespace("renv", quietly = TRUE)) install.packages("renv")
if (!file.exists("renv.lock")) {
  message("Initializing renv (bare mode) ...")
  renv::init(bare = TRUE, restart = FALSE)
  message("Hydrating renv library from user library ...")
  renv::hydrate(packages = pkgs, prompt = FALSE)
  # Also pull in the pinned tern 0.9.4 we installed via remotes::install_version
  if (!"tern" %in% rownames(installed.packages(lib.loc = renv::paths$library()))) {
    renv::hydrate(packages = "tern", prompt = FALSE)
  }
}
renv::snapshot(prompt = FALSE)

# 6. Smoke test ------------------------------------------------------------
message("\n--- Smoke test: pharmaversesdtm + admiral ---")
suppressPackageStartupMessages({
  library(pharmaversesdtm)
  library(admiral)
})
data("dm", package = "pharmaversesdtm")
stopifnot(nrow(dm) > 250)
message(sprintf("OK: pharmaversesdtm::dm has %d subjects.", nrow(dm)))
# Verify admiral works by deriving a simple variable from DM
adsl_test <- admiral::derive_vars_dt(
  dm,
  new_vars_prefix = "RFST",
  dtc = RFSTDTC
)
stopifnot("RFSTDT" %in% names(adsl_test))
message(sprintf("OK: admiral::derive_vars_dt yields RFSTDT (%d non-NA).",
                sum(!is.na(adsl_test$RFSTDT))))

message("\nPhase 0 bootstrap complete. You may now run `Rscript R/run_all.R`.")
