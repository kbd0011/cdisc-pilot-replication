# 07_tlf_tables.R - Generate 4 submission-quality tables.
# All rendered via {rtables}/{tern} and exported to PDF in outputs/tlfs/.
#
# Tables:
#   t_14_1_1_demog    Demographics by treatment arm (ITT)
#   t_14_1_2_disp     Subject disposition by treatment arm (ITT)
#   t_14_2_1_efficacy ADAS-Cog Week 24 change from baseline by ARM (MMRM)
#   t_14_3_1_ae_soc   AE summary by AESOC and treatment arm (Safety)

source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))
suppressPackageStartupMessages({
  library(rtables)
  library(tern)
  library(mmrm)
})

log_step("07_tlf_tables: start")

adsl     <- load_adam("adsl")
adae     <- load_adam("adae")
adqsadas <- load_adam("adqsadas")

PDF_OPTS <- list(page_type = "letter", landscape = TRUE,
                 margins = c(0.5, 0.5, 0.5, 0.5),
                 font_size = 8)


# ----------------------------------------------------------- helper -- #
arm_levels <- c("Placebo", "Xanomeline Low Dose", "Xanomeline High Dose")


# =============================================================== T1 == #
# t_14_1_1_demog - Demographics summary by treatment arm.
build_t_demog <- function() {
  itt <- adsl %>%
    filter(ITTFL == "Y") %>%
    mutate(
      ARM    = factor(ARM, levels = arm_levels),
      AGEGR1 = factor(AGEGR1, levels = c("<65", "65-80", ">80")),
      SEX    = factor(SEX,    levels = c("M", "F")),
      RACE   = factor(RACE)
    )

  # Update display labels on the 4 analyzed vars (apply_metadata already set
  # labels on every column; we override for a friendlier TLF rendering).
  attr(itt$AGE,    "label") <- "Age (years)"
  attr(itt$AGEGR1, "label") <- "Age group"
  attr(itt$SEX,    "label") <- "Sex"
  attr(itt$RACE,   "label") <- "Race"

  lyt <- basic_table(
      title    = "Table 14.1.1: Demographics and Baseline Characteristics",
      subtitles = "Intent-to-Treat Population",
      main_footer = sprintf("Source: ADSL (data cutoff %s) - %s",
                            format(DATA_CUTOFF), format(Sys.Date()))
    ) %>%
    split_cols_by("ARM") %>%
    add_overall_col("All Subjects") %>%
    analyze_vars(
      vars    = "AGE",
      .stats  = c("n", "mean_sd", "median", "range"),
      .labels = c(n = "n", mean_sd = "Mean (SD)",
                  median = "Median", range = "Min, Max")
    ) %>%
    analyze_vars(
      vars    = c("AGEGR1", "SEX", "RACE"),
      .stats  = c("count_fraction"),
      .labels = c(count_fraction = "n (%)")
    )

  build_table(lyt, df = itt)
}


# =============================================================== T2 == #
# t_14_1_2_disp - Subject disposition by treatment arm.
build_t_disp <- function() {
  itt <- adsl %>%
    filter(ITTFL == "Y") %>%
    mutate(
      ARM      = factor(ARM, levels = arm_levels),
      EOSSTT   = factor(EOSSTT, levels = c("COMPLETED", "DISCONTINUED")),
      DCSREAS  = factor(coalesce(DCSREAS, "Not applicable"))
    )

  attr(itt$EOSSTT,  "label") <- "End of study status"
  attr(itt$DCSREAS, "label") <- "Reason for discontinuation"

  lyt <- basic_table(
      title    = "Table 14.1.2: Subject Disposition",
      subtitles = "Intent-to-Treat Population",
      main_footer = sprintf("Source: ADSL (data cutoff %s)", format(DATA_CUTOFF))
    ) %>%
    split_cols_by("ARM") %>%
    add_overall_col("All Subjects") %>%
    analyze_vars(
      vars   = c("EOSSTT", "DCSREAS"),
      .stats = "count_fraction",
      .labels = c(count_fraction = "n (%)")
    )

  build_table(lyt, df = itt)
}


# =============================================================== T3 == #
# t_14_2_1_efficacy - MMRM analysis of ADAS-Cog Week 24 change.
build_t_efficacy <- function() {
  # Subset to EFFFL=Y subjects, ACTOT records at Baseline + scheduled visits.
  eff <- adqsadas %>%
    filter(
      PARAMCD == "ACTOT",
      AVISIT  %in% c("Baseline", "Week 8", "Week 16", "Week 24"),
      USUBJID %in% adsl$USUBJID[adsl$EFFFL == "Y"]
    ) %>%
    mutate(
      ARM    = factor(ARM, levels = arm_levels),
      AVISIT = factor(AVISIT,
                      levels = c("Baseline", "Week 8", "Week 16", "Week 24"))
    )

  # Descriptive: CHG at each visit by ARM.
  desc <- eff %>%
    filter(AVISIT != "Baseline", !is.na(CHG)) %>%
    group_by(ARM, AVISIT) %>%
    summarise(
      n     = n(),
      mean  = round(mean(CHG, na.rm = TRUE), 2),
      sd    = round(sd(CHG,   na.rm = TRUE), 2),
      .groups = "drop"
    ) %>%
    mutate(mean_sd = sprintf("%.2f (%.2f)", mean, sd))

  # MMRM at Week 24: CHG ~ ARM + AVISIT + ARM*AVISIT + BASE, repeated by visit.
  mmrm_df <- eff %>% filter(AVISIT != "Baseline", !is.na(CHG), !is.na(BASE))
  fit <- tryCatch(
    mmrm::mmrm(
      formula = CHG ~ ARM + AVISIT + ARM:AVISIT + BASE + us(AVISIT | USUBJID),
      data    = mmrm_df
    ),
    error = function(e) NULL
  )

  # Build a simple rtable from desc + MMRM contrast at Week 24.
  desc_wide <- desc %>%
    select(ARM, AVISIT, n, mean_sd) %>%
    tidyr::pivot_wider(
      names_from  = AVISIT,
      values_from = c(n, mean_sd),
      names_glue  = "{AVISIT}_{.value}"
    )

  # LS-mean contrast vs Placebo at Week 24 if MMRM fit
  lsmean_text <- "MMRM model did not converge"
  if (!is.null(fit)) {
    emm <- tryCatch(
      emmeans::emmeans(fit, ~ ARM | AVISIT, at = list(AVISIT = "Week 24")),
      error = function(e) NULL
    )
    if (!is.null(emm)) {
      contrast_df <- summary(emmeans::contrast(emm, "trt.vs.ctrl", ref = "Placebo"))
      lsmean_text <- paste0(
        "Week 24 LS-mean diff vs Placebo: ",
        paste(sprintf("%s = %.2f (SE %.2f, p=%.3f)",
                      contrast_df$contrast,
                      contrast_df$estimate,
                      contrast_df$SE,
                      contrast_df$p.value),
              collapse = "; ")
      )
    }
  }

  # Render as a basic rtable
  lyt <- basic_table(
      title       = "Table 14.2.1: Change from Baseline in ADAS-Cog Total at Week 24",
      subtitles   = c("Efficacy Population", "MMRM: CHG ~ ARM + AVISIT + ARM*AVISIT + BASE"),
      main_footer = lsmean_text
    ) %>%
    split_cols_by("ARM") %>%
    split_rows_by("AVISIT", split_label = "Visit", label_pos = "topleft") %>%
    analyze_vars(
      vars    = "CHG",
      .stats  = c("n", "mean_sd"),
      .labels = c(n = "n", mean_sd = "Mean (SD)")
    )

  build_table(lyt, df = mmrm_df)
}


# =============================================================== T4 == #
# t_14_3_1_ae_soc - AE summary by SOC and treatment arm.
build_t_ae_soc <- function() {
  saf <- adae %>%
    filter(TRTEMFL == "Y") %>%
    mutate(
      ARM   = factor(ARM, levels = arm_levels),
      AESOC = factor(AESOC)
    ) %>%
    filter(!is.na(ARM))

  attr(saf$AESOC, "label") <- "Primary System Organ Class"

  lyt <- basic_table(
      title    = "Table 14.3.1: Adverse Events by System Organ Class",
      subtitles = "Safety Population - Treatment-Emergent Adverse Events",
      main_footer = "AE row counts represent subjects with >=1 AE in the SOC. Source: ADAE."
    ) %>%
    split_cols_by("ARM") %>%
    add_overall_col("All Subjects") %>%
    analyze_num_patients(
      vars   = "USUBJID",
      .stats = c("unique"),
      .labels = c(unique = "Subjects with any TEAE"),
      show_labels = "hidden"
    ) %>%
    split_rows_by("AESOC", split_label = "System Organ Class", label_pos = "topleft") %>%
    summarize_num_patients(var = "USUBJID", .stats = "unique",
                           .labels = c(unique = "n (%)"))

  build_table(lyt, df = saf)
}


# ---------------------------------------------------------- driver -- #
TABLES <- list(
  t_14_1_1_demog    = build_t_demog,
  t_14_1_2_disp     = build_t_disp,
  t_14_2_1_efficacy = build_t_efficacy,
  t_14_3_1_ae_soc   = build_t_ae_soc
)

for (name in names(TABLES)) {
  log_step("Building %s ...", name)
  tt   <- TABLES[[name]]()
  out  <- file.path(PATH_TLF, paste0(name, ".pdf"))
  do.call(rtables::export_as_pdf,
          c(list(x = tt, file = out), PDF_OPTS))
  log_step("Wrote %s (%d rows)", out, nrow(tt))
}

log_step("07_tlf_tables: done - 4 tables in %s", PATH_TLF)
