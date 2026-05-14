# 08_tlf_listings.R - Generate 2 subject-level listings.
#
#   l_16_2_1_ae      Full AE listing
#   l_16_2_2_lab_oor Lab values outside the normal range

source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))
suppressPackageStartupMessages({
  library(rtables)
  library(rlistings)
})

log_step("08_tlf_listings: start")

adae <- load_adam("adae")
adlb <- load_adam("adlb")

LIST_PDF_OPTS <- list(page_type = "letter", landscape = TRUE,
                      margins = c(0.5, 0.5, 0.5, 0.5),
                      font_size = 7)


# l_16_2_1_ae - Listing of all treatment-emergent adverse events.
build_l_ae <- function() {
  d <- adae %>%
    filter(TRTEMFL == "Y") %>%
    transmute(
      USUBJID, ARM, AGE, SEX,
      AESTDTC, AEENDTC, AETERM, AEDECOD, AESOC,
      AESEV, AESER, AEREL, AEOUT
    ) %>%
    arrange(USUBJID, AESTDTC)

  rlistings::as_listing(
    df         = d,
    key_cols   = c("USUBJID", "AESTDTC"),
    disp_cols  = c("ARM", "AGE", "SEX",
                   "AESTDTC", "AEENDTC", "AETERM", "AEDECOD", "AESOC",
                   "AESEV", "AESER", "AEREL", "AEOUT"),
    main_title = "Listing 16.2.1: Treatment-Emergent Adverse Events",
    subtitles  = "Safety Population",
    main_footer = sprintf("Source: ADAE (data cutoff %s)", format(DATA_CUTOFF))
  )
}


# l_16_2_2_lab_oor - Lab values outside normal range.
build_l_lab_oor <- function() {
  d <- adlb %>%
    filter(ANRIND %in% c("LOW", "HIGH"), ANL01FL == "Y") %>%
    transmute(
      USUBJID, ARM, PARAMCD, PARAM, AVISIT, ADT,
      AVAL, ANRLO, ANRHI, ANRIND
    ) %>%
    arrange(USUBJID, PARAMCD, ADT)

  rlistings::as_listing(
    df         = d,
    key_cols   = c("USUBJID", "PARAMCD", "ADT"),
    disp_cols  = c("ARM", "PARAM", "AVISIT", "ADT",
                   "AVAL", "ANRLO", "ANRHI", "ANRIND"),
    main_title = "Listing 16.2.2: Laboratory Values Outside Normal Range",
    subtitles  = "Safety Population - ANL01FL = Y",
    main_footer = sprintf("Source: ADLB (data cutoff %s)", format(DATA_CUTOFF))
  )
}


# Driver -------------------------------------------------------------------
LISTINGS <- list(
  l_16_2_1_ae      = build_l_ae,
  l_16_2_2_lab_oor = build_l_lab_oor
)

for (name in names(LISTINGS)) {
  log_step("Building %s ...", name)
  lst <- LISTINGS[[name]]()
  out <- file.path(PATH_TLF, paste0(name, ".pdf"))
  do.call(rtables::export_as_pdf,
          c(list(x = lst, file = out), LIST_PDF_OPTS))
  log_step("Wrote %s (%d rows)", out, NROW(lst))
}

log_step("08_tlf_listings: done - 2 listings in %s", PATH_TLF)
