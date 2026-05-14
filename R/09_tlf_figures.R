# 09_tlf_figures.R - Generate 2 submission figures.
#
#   f_14_2_1_km_tte  Kaplan-Meier curve for time to AE discontinuation
#   f_14_2_2_adas_box Boxplot of ADAS-Cog change from baseline by visit and ARM

source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))
suppressPackageStartupMessages({
  library(survival)
  library(survminer)
  library(ggplot2)
})

log_step("09_tlf_figures: start")

adtte    <- load_adam("adtte")
adqsadas <- load_adam("adqsadas")

arm_levels  <- c("Placebo", "Xanomeline Low Dose", "Xanomeline High Dose")
arm_colors  <- c("Placebo"               = "#2C7BB6",
                 "Xanomeline Low Dose"   = "#FDAE61",
                 "Xanomeline High Dose"  = "#D7191C")


# ============================================================== F1 == #
# f_14_2_1_km_tte - Kaplan-Meier curve for time to AE discontinuation.
build_f_km <- function() {
  d <- adtte %>%
    filter(SAFFL == "Y", PARAMCD == "TTDAE") %>%
    mutate(ARM = factor(ARM, levels = arm_levels))

  # event = 1 - CNSR (admiral CNSR is 0=event, 1=censored)
  fit <- survfit(Surv(AVAL, 1 - CNSR) ~ ARM, data = d)

  p <- ggsurvplot(
    fit,
    data           = d,
    risk.table     = TRUE,
    pval           = TRUE,
    pval.method    = TRUE,
    conf.int       = TRUE,
    surv.median.line = "hv",
    palette        = unname(arm_colors[levels(d$ARM)]),
    legend.title   = "Treatment Arm",
    legend.labs    = levels(d$ARM),
    xlab           = "Time (days)",
    ylab           = "Probability of remaining on study",
    title          = "Figure 14.2.1: Time to Discontinuation due to Adverse Event",
    subtitle       = sprintf("Safety Population (n = %d). Data cutoff %s.",
                             nrow(d), format(DATA_CUTOFF)),
    risk.table.height = 0.30,
    ggtheme        = theme_bw(base_size = 10)
  )

  p
}


# ============================================================== F2 == #
# f_14_2_2_adas_box - Boxplot of ADAS-Cog change from baseline by visit / ARM.
build_f_adas_box <- function() {
  d <- adqsadas %>%
    filter(
      PARAMCD == "ACTOT",
      AVISIT  %in% c("Week 8", "Week 16", "Week 24"),
      !is.na(CHG)
    ) %>%
    mutate(
      ARM    = factor(ARM,    levels = arm_levels),
      AVISIT = factor(AVISIT, levels = c("Week 8", "Week 16", "Week 24"))
    )

  ggplot(d, aes(x = AVISIT, y = CHG, fill = ARM)) +
    geom_hline(yintercept = 0, linetype = "dashed", color = "grey50") +
    geom_boxplot(outlier.size = 0.7, alpha = 0.85) +
    scale_fill_manual(values = arm_colors) +
    labs(
      title    = "Figure 14.2.2: ADAS-Cog Change from Baseline by Visit and Treatment Arm",
      subtitle = sprintf("Efficacy Population (n = %d records). Negative = improvement.",
                         nrow(d)),
      x        = "Visit",
      y        = "Change from baseline in ADAS-Cog total score",
      fill     = "Treatment arm",
      caption  = sprintf("Source: ADQSADAS (data cutoff %s)", format(DATA_CUTOFF))
    ) +
    theme_bw(base_size = 11) +
    theme(legend.position = "bottom")
}


# ----------------------------------------------------------- driver -- #

# 1. KM plot (survminer object - export via ggsave on the constructed grob)
log_step("Building f_14_2_1_km_tte ...")
km_plot <- build_f_km()
km_pdf  <- file.path(PATH_TLF, "f_14_2_1_km_tte.pdf")
km_png  <- file.path(PATH_TLF, "f_14_2_1_km_tte.png")
# ggsurvplot returns a list - the rendered plot is in $plot + $table
km_combined <- survminer::arrange_ggsurvplots(
  list(km_plot), print = FALSE, ncol = 1, nrow = 1
)
ggsave(km_pdf, km_combined, width = 10, height = 7)
ggsave(km_png, km_combined, width = 10, height = 7, dpi = 150)
log_step("Wrote %s and %s", km_pdf, km_png)


# 2. Boxplot
log_step("Building f_14_2_2_adas_box ...")
box_plot <- build_f_adas_box()
box_pdf  <- file.path(PATH_TLF, "f_14_2_2_adas_box.pdf")
box_png  <- file.path(PATH_TLF, "f_14_2_2_adas_box.png")
ggsave(box_pdf, box_plot, width = 9, height = 6)
ggsave(box_png, box_plot, width = 9, height = 6, dpi = 150)
log_step("Wrote %s and %s", box_pdf, box_png)


log_step("09_tlf_figures: done - 2 figures (4 files) in %s", PATH_TLF)
