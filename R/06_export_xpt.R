# 06_export_xpt.R - Convert all .rds ADaM files to XPT v5.
# Applies labels, lengths, types, and column order from the metadata Excel
# specs via {xportr}, then writes XPT v5 to data/xpt/.
#
# Inputs : data/adam/<dataset>.rds, metadata/<dataset>_spec.xlsx
# Output : data/xpt/<dataset>.xpt (one per ADaM)

source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))

log_step("06_export_xpt: start")

DATASETS <- c("adsl", "adae", "adlb", "adtte", "adqsadas")

#' Read a metadata spec and return it in xportr's expected format.
#' xportr expects columns: dataset, variable, label, type, length, format.
build_xportr_metadata <- function(dataset_name) {
  spec <- read_metadata_spec(dataset_name)
  spec %>%
    transmute(
      dataset  = toupper(dataset),
      variable = toupper(variable),
      label    = label,
      # xportr's type vocabulary: "character" / "numeric"
      type     = case_when(
        type %in% c("integer", "float", "numeric",
                    "date", "datetime")     ~ "numeric",
        type == "character"                 ~ "character",
        TRUE                                ~ type
      ),
      length   = as.integer(length),
      format   = format,
      order    = dplyr::row_number()
    )
}

export_one <- function(dataset_name) {
  log_step("Exporting %s ...", toupper(dataset_name))

  df       <- load_adam(dataset_name)
  metadata <- build_xportr_metadata(dataset_name)
  out_path <- file.path(PATH_XPT, paste0(dataset_name, ".xpt"))
  domain   <- toupper(dataset_name)

  xpt_ready <- df %>%
    xportr_type(metadata = metadata,  domain = domain) %>%
    xportr_length(metadata = metadata, domain = domain) %>%
    xportr_label(metadata = metadata,  domain = domain) %>%
    xportr_order(metadata = metadata,  domain = domain) %>%
    xportr_format(metadata = metadata, domain = domain)

  # xpt_validate returns "No issues" or a character vector of issues.
  issues <- xpt_validate(xpt_ready)
  if (length(issues) > 0 && !identical(issues, character(0))) {
    cli::cli_alert_warning(
      "{toupper(dataset_name)}: {length(issues)} xpt_validate issue{?s}: {.field {issues}}"
    )
  }

  xportr_write(xpt_ready, path = out_path)

  size_kb <- round(file.info(out_path)$size / 1024, 1)
  log_step("Wrote %s (%d rows x %d vars, %s KB)",
           out_path, nrow(xpt_ready), ncol(xpt_ready), format(size_kb, big.mark=","))
}

# Run all 5 ----------------------------------------------------------------
for (ds in DATASETS) {
  export_one(ds)
}

log_step("06_export_xpt: done - %d XPT files in %s",
         length(DATASETS), PATH_XPT)
