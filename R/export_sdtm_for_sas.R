# export_sdtm_for_sas.R - export pharmaversesdtm domains to XPT so SAS can
# read them. Pairs with sas/adsl.sas: both R/01_adsl.R and sas/adsl.sas must
# read from the same SDTM source for PROC COMPARE to be meaningful.
#
# Output : data/xpt/sdtm/{dm,ex,ds,ae}.xpt (gitignored; regenerable)
#
# Note: data/raw/qs.xpt already exists (CDISC Pilot QS, 254 subjects) and is
#       reused as-is in SAS - no re-export needed.

source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))

log_step("export_sdtm_for_sas: start")

OUT <- file.path(PATH_XPT, "sdtm")
if (!dir.exists(OUT)) dir.create(OUT, recursive = TRUE)

# Names in haven::write_xpt are capped at 8 chars (SAS rule) and uppercased.
domains <- c("dm", "ex", "ds", "ae")

for (d in domains) {
  df <- read_pharmaverse(d)
  path <- file.path(OUT, paste0(d, ".xpt"))
  # Strip haven_labelled / factor classes that haven::write_xpt can't handle
  # cleanly on some columns.
  df <- df %>% mutate(across(where(is.factor), as.character))
  haven::write_xpt(df, path, version = 5, name = toupper(d))
  log_step("Wrote %s (%d rows x %d vars, %s KB)",
           path, nrow(df), ncol(df),
           format(round(file.info(path)$size / 1024, 1), big.mark = ","))
}

log_step("export_sdtm_for_sas: done")
message("\nFiles for SAS ODA upload:")
message("  data/xpt/sdtm/dm.xpt, ex.xpt, ds.xpt, ae.xpt")
message("  data/raw/qs.xpt          (already present)")
message("  data/xpt/adsl.xpt        (R reference for PROC COMPARE)")
