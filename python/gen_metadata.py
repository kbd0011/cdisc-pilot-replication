"""Generate the 6 ADaM metadata Excel specs in metadata/.

Each ADaM dataset gets a single-sheet .xlsx with these columns:
    dataset | variable | label | type | length | format | codelist |
    origin | derivation | comment

These specs feed:
    R/06_export_xpt.R     - {xportr} applies labels/lengths/formats
    R/10_define_xml.R     - emits define.xml v2.0 from these rows
    python/xpt_metadata_check.py - round-trip XPT vs spec

Edit this file (not the .xlsx outputs) when changing the spec, then re-run:
    python python/gen_metadata.py
"""

from pathlib import Path
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment
from openpyxl.utils import get_column_letter

REPO = Path(__file__).resolve().parent.parent
OUT  = REPO / "metadata"
OUT.mkdir(exist_ok=True)

# Header row formatting (locked first row)
HEADERS = [
    "dataset", "variable", "label", "type", "length", "format",
    "codelist", "origin", "derivation", "comment",
]
HEADER_FILL = PatternFill("solid", fgColor="D9E1F2")
HEADER_FONT = Font(bold=True)


# ---------------------------------------------------------------------------
# ADSL - Subject-level analysis dataset
# ---------------------------------------------------------------------------
ADSL = [
    # From SDTM DM
    ("STUDYID",  "Study Identifier",                     "character", 12, "$12.",   "",          "Predecessor", "DM.STUDYID",                                              ""),
    ("USUBJID",  "Unique Subject Identifier",            "character", 20, "$20.",   "",          "Predecessor", "DM.USUBJID",                                              ""),
    ("SUBJID",   "Subject Identifier for the Study",     "character", 8,  "$8.",    "",          "Predecessor", "DM.SUBJID",                                               ""),
    ("SITEID",   "Study Site Identifier",                "character", 4,  "$4.",    "",          "Predecessor", "DM.SITEID",                                               ""),
    ("AGE",      "Age",                                  "integer",   8,  "8.",     "",          "Predecessor", "DM.AGE",                                                  ""),
    ("AGEU",     "Age Units",                            "character", 8,  "$8.",    "AGEU",      "Predecessor", "DM.AGEU",                                                 ""),
    ("AGEGR1",   "Pooled Age Group 1",                   "character", 6,  "$6.",    "AGEGR1",    "Derived",     "<65 if AGE<65; 65-80 if 65<=AGE<=80; >80 if AGE>80",      ""),
    ("AGEGR1N",  "Pooled Age Group 1 (N)",               "integer",   8,  "8.",     "AGEGR1N",   "Derived",     "1 if AGEGR1='<65'; 2 if '65-80'; 3 if '>80'",             ""),
    ("SEX",      "Sex",                                  "character", 1,  "$1.",    "SEX",       "Predecessor", "DM.SEX",                                                  ""),
    ("SEXN",     "Sex (N)",                              "integer",   8,  "8.",     "SEXN",      "Derived",     "1 if SEX='M'; 2 if SEX='F'",                              ""),
    ("RACE",     "Race",                                 "character", 32, "$32.",   "RACE",      "Predecessor", "DM.RACE",                                                 ""),
    ("RACEN",    "Race (N)",                             "integer",   8,  "8.",     "RACEN",     "Derived",     "Numeric coding of RACE per CDISC controlled terminology", ""),
    ("ETHNIC",   "Ethnicity",                            "character", 32, "$32.",   "ETHNIC",    "Predecessor", "DM.ETHNIC",                                               ""),
    ("COUNTRY",  "Country",                              "character", 3,  "$3.",    "COUNTRY",   "Predecessor", "DM.COUNTRY",                                              ""),
    # Treatment assignment
    ("ARM",      "Description of Planned Arm",           "character", 40, "$40.",   "ARM",       "Predecessor", "DM.ARM",                                                  ""),
    ("ARMCD",    "Planned Arm Code",                     "character", 20, "$20.",   "ARMCD",     "Predecessor", "DM.ARMCD",                                                ""),
    ("ACTARM",   "Description of Actual Arm",            "character", 40, "$40.",   "ARM",       "Predecessor", "DM.ACTARM",                                               ""),
    ("ACTARMCD", "Actual Arm Code",                      "character", 20, "$20.",   "ARMCD",     "Predecessor", "DM.ACTARMCD",                                             ""),
    ("TRT01P",   "Planned Treatment for Period 01",      "character", 40, "$40.",   "TRT",       "Assigned",    "Copy of ARM",                                             ""),
    ("TRT01A",   "Actual Treatment for Period 01",       "character", 40, "$40.",   "TRT",       "Assigned",    "Copy of ACTARM",                                          ""),
    # Reference dates
    ("RFSTDTC",  "Subject Reference Start Date/Time",    "character", 19, "$19.",   "",          "Predecessor", "DM.RFSTDTC",                                              ""),
    ("RFENDTC",  "Subject Reference End Date/Time",      "character", 19, "$19.",   "",          "Predecessor", "DM.RFENDTC",                                              ""),
    ("RFXSTDTC", "Date/Time of First Study Treatment",   "character", 19, "$19.",   "",          "Predecessor", "DM.RFXSTDTC",                                             ""),
    ("RFXENDTC", "Date/Time of Last Study Treatment",    "character", 19, "$19.",   "",          "Predecessor", "DM.RFXENDTC",                                             ""),
    # Derived treatment dates
    ("TRTSDT",   "Date of First Exposure to Treatment",  "date",      8,  "DATE9.", "",          "Derived",     "Date portion of RFXSTDTC (via admiral::derive_vars_dt)",  ""),
    ("TRTEDT",   "Date of Last Exposure to Treatment",   "date",      8,  "DATE9.", "",          "Derived",     "Date portion of RFXENDTC",                                ""),
    ("TRTSDTM",  "Datetime of First Exposure",           "datetime",  8,  "E8601DT.","",         "Derived",     "Datetime version of RFXSTDTC",                            ""),
    ("TRTEDTM",  "Datetime of Last Exposure",            "datetime",  8,  "E8601DT.","",         "Derived",     "Datetime version of RFXENDTC",                            ""),
    ("TRTDURD",  "Total Treatment Duration (Days)",      "integer",   8,  "8.",     "",          "Derived",     "TRTEDT - TRTSDT + 1",                                     ""),
    # Death
    ("DTHDTC",   "Date/Time of Death",                   "character", 19, "$19.",   "",          "Predecessor", "DM.DTHDTC",                                               ""),
    ("DTHDT",    "Date of Death",                        "date",      8,  "DATE9.", "",          "Derived",     "Date portion of DTHDTC (admiral::derive_vars_dt)",        ""),
    ("DTHFL",    "Subject Death Flag",                   "character", 1,  "$1.",    "NY",        "Predecessor", "DM.DTHFL",                                                ""),
    # Disposition
    ("DCSREAS",  "Reason for Discontinuation of Study",  "character", 100,"$100.",  "DCSREAS",   "Derived",     "DS.DSDECOD where DSCAT='DISPOSITION EVENT' and not 'COMPLETED'", ""),
    ("DCSREASP", "Reason Specify for Discontinuation",   "character", 200,"$200.",  "",          "Derived",     "DS.DSTERM when DCSREAS is OTHER",                         ""),
    ("EOSSTT",   "End of Study Status",                  "character", 12, "$12.",   "EOSSTT",    "Derived",     "COMPLETED if DSDECOD='COMPLETED'; DISCONTINUED otherwise",""),
    ("EOTSTT",   "End of Treatment Status",              "character", 12, "$12.",   "EOTSTT",    "Derived",     "Same logic as EOSSTT but on DS with DSCAT='DISPOSITION EVENT'", ""),
    # Population flags
    ("SAFFL",    "Safety Population Flag",               "character", 1,  "$1.",    "NY",        "Derived",     "Y if subject has >=1 EX record (received any randomized dose, active or placebo)", ""),
    ("ITTFL",    "Intent-To-Treat Population Flag",      "character", 1,  "$1.",    "NY",        "Derived",     "Y if randomized (ARM not in screen-failure)",             ""),
    ("EFFFL",    "Efficacy Population Flag",             "character", 1,  "$1.",    "NY",        "Derived",     "Y if SAFFL=Y and >=1 post-baseline ADAS-Cog assessment",  ""),
]

# ---------------------------------------------------------------------------
# ADAE - Adverse events analysis dataset (OCCDS)
# ---------------------------------------------------------------------------
ADAE = [
    ("STUDYID",  "Study Identifier",                     "character", 12, "$12.",   "",       "Predecessor", "DM.STUDYID",                                                ""),
    ("USUBJID",  "Unique Subject Identifier",            "character", 20, "$20.",   "",       "Predecessor", "AE.USUBJID",                                                ""),
    ("ASEQ",     "Analysis Sequence Number",             "integer",   8,  "8.",     "",       "Derived",     "Sequence within USUBJID by ASTDT",                          ""),
    # From AE
    ("AETERM",   "Reported Term for the Adverse Event",  "character", 200,"$200.",  "",       "Predecessor", "AE.AETERM",                                                 ""),
    ("AEDECOD",  "Dictionary-Derived Term",              "character", 200,"$200.",  "",       "Predecessor", "AE.AEDECOD",                                                ""),
    ("AEBODSYS", "Body System or Organ Class",           "character", 200,"$200.",  "",       "Predecessor", "AE.AEBODSYS",                                               ""),
    ("AESOC",    "Primary System Organ Class",           "character", 200,"$200.",  "",       "Predecessor", "AE.AESOC",                                                  ""),
    ("AESEV",    "Severity/Intensity",                   "character", 8,  "$8.",    "AESEV",  "Predecessor", "AE.AESEV",                                                  ""),
    ("ASEVN",    "Analysis Severity (N)",                "integer",   8,  "8.",     "ASEVN",  "Derived",     "1=MILD, 2=MODERATE, 3=SEVERE",                              ""),
    ("AESER",    "Serious Event",                        "character", 1,  "$1.",    "NY",     "Predecessor", "AE.AESER",                                                  ""),
    ("AEREL",    "Causality",                            "character", 16, "$16.",   "AEREL",  "Predecessor", "AE.AEREL",                                                  ""),
    ("AREL",     "Analysis Causality",                   "character", 16, "$16.",   "AEREL",  "Assigned",    "Copy of AEREL",                                             ""),
    ("AEOUT",    "Outcome of Adverse Event",             "character", 32, "$32.",   "AEOUT",  "Predecessor", "AE.AEOUT",                                                  ""),
    ("AESTDTC",  "Start Date/Time of Adverse Event",     "character", 19, "$19.",   "",       "Predecessor", "AE.AESTDTC",                                                ""),
    ("AEENDTC",  "End Date/Time of Adverse Event",       "character", 19, "$19.",   "",       "Predecessor", "AE.AEENDTC",                                                ""),
    # Imputed analysis dates
    ("ASTDT",    "Analysis Start Date",                  "date",      8,  "DATE9.", "",       "Derived",     "Date portion of AESTDTC with M-level imputation",           ""),
    ("AENDT",    "Analysis End Date",                    "date",      8,  "DATE9.", "",       "Derived",     "Date portion of AEENDTC with M-level imputation",           ""),
    ("ADURN",    "Analysis Duration (N)",                "integer",   8,  "8.",     "",       "Derived",     "AENDT - ASTDT + 1",                                         ""),
    ("ADURU",    "Analysis Duration Units",              "character", 8,  "$8.",    "UNIT",   "Assigned",    "DAYS",                                                      ""),
    # Treatment-emergent
    ("TRTEMFL",  "Treatment Emergent Analysis Flag",     "character", 1,  "$1.",    "NY",     "Derived",     "Y if TRTSDT <= ASTDT <= TRTEDT + 30",                       ""),
    # Occurrence flags
    ("AOCCFL",   "1st Occurrence of Any AE Flag",        "character", 1,  "$1.",    "NY",     "Derived",     "Y for first AE per USUBJID (admiral::derive_var_extreme_flag)", ""),
    ("AOCCSFL",  "1st Occurrence by SOC Flag",           "character", 1,  "$1.",    "NY",     "Derived",     "Y for first AE per USUBJID+AESOC",                          ""),
    ("AOCCPFL",  "1st Occurrence by SOC+PT Flag",        "character", 1,  "$1.",    "NY",     "Derived",     "Y for first AE per USUBJID+AESOC+AEDECOD",                  ""),
    # ADSL covariates
    ("ARM",      "Description of Planned Arm",           "character", 40, "$40.",   "ARM",    "Predecessor", "ADSL.ARM",                                                  ""),
    ("ACTARM",   "Description of Actual Arm",            "character", 40, "$40.",   "ARM",    "Predecessor", "ADSL.ACTARM",                                               ""),
    ("TRTSDT",   "Date of First Exposure to Treatment",  "date",      8,  "DATE9.", "",       "Predecessor", "ADSL.TRTSDT",                                               ""),
    ("TRTEDT",   "Date of Last Exposure to Treatment",   "date",      8,  "DATE9.", "",       "Predecessor", "ADSL.TRTEDT",                                               ""),
    ("AGE",      "Age",                                  "integer",   8,  "8.",     "",       "Predecessor", "ADSL.AGE",                                                  ""),
    ("SEX",      "Sex",                                  "character", 1,  "$1.",    "SEX",    "Predecessor", "ADSL.SEX",                                                  ""),
    ("RACE",     "Race",                                 "character", 32, "$32.",   "RACE",   "Predecessor", "ADSL.RACE",                                                 ""),
    ("SAFFL",    "Safety Population Flag",               "character", 1,  "$1.",    "NY",     "Predecessor", "ADSL.SAFFL",                                                ""),
]

# ---------------------------------------------------------------------------
# ADLB - Labs analysis dataset (BDS)
# ---------------------------------------------------------------------------
ADLB = [
    ("STUDYID",  "Study Identifier",                     "character", 12, "$12.",   "",       "Predecessor", "DM.STUDYID",                                                ""),
    ("USUBJID",  "Unique Subject Identifier",            "character", 20, "$20.",   "",       "Predecessor", "LB.USUBJID",                                                ""),
    ("SUBJID",   "Subject Identifier for the Study",     "character", 8,  "$8.",    "",       "Predecessor", "DM.SUBJID",                                                 ""),
    # Parameter
    ("PARAMCD",  "Parameter Code",                       "character", 8,  "$8.",    "PARAMCD","Derived",     "LB.LBTESTCD",                                               ""),
    ("PARAM",    "Parameter",                            "character", 200,"$200.",  "PARAM",  "Derived",     "LB.LBTEST + ' (' + LB.LBSTRESU + ')'",                      ""),
    ("PARAMN",   "Parameter (N)",                        "integer",   8,  "8.",     "PARAMN", "Derived",     "Sequential numeric per PARAMCD",                            ""),
    # Visit
    ("VISIT",    "Visit Name",                           "character", 40, "$40.",   "VISIT",  "Predecessor", "LB.VISIT",                                                  ""),
    ("VISITNUM", "Visit Number",                         "float",     8,  "8.",     "",       "Predecessor", "LB.VISITNUM",                                               ""),
    ("AVISIT",   "Analysis Visit",                       "character", 40, "$40.",   "AVISIT", "Derived",     "Mapped from VISIT (Baseline, Week 2, Week 4, ..., Week 24)",""),
    ("AVISITN",  "Analysis Visit (N)",                   "integer",   8,  "8.",     "AVISITN","Derived",     "0=Baseline, 2=Week 2, 4=Week 4, ..., 24=Week 24",           ""),
    # Dates
    ("ADT",      "Analysis Date",                        "date",      8,  "DATE9.", "",       "Derived",     "Date portion of LB.LBDTC",                                  ""),
    ("ADY",      "Analysis Relative Day",                "integer",   8,  "8.",     "",       "Derived",     "ADT - TRTSDT + 1 (if ADT >= TRTSDT) else ADT - TRTSDT",     ""),
    # Values
    ("AVAL",     "Analysis Value",                       "float",     8,  "8.4",    "",       "Derived",     "LB.LBSTRESN",                                               ""),
    ("AVALC",    "Analysis Value (C)",                   "character", 200,"$200.",  "",       "Derived",     "LB.LBSTRESC when LBSTRESN missing",                         ""),
    # Reference range
    ("ANRLO",    "Analysis Normal Range Lower Limit",    "float",     8,  "8.4",    "",       "Predecessor", "LB.LBSTNRLO",                                               ""),
    ("ANRHI",    "Analysis Normal Range Upper Limit",    "float",     8,  "8.4",    "",       "Predecessor", "LB.LBSTNRHI",                                               ""),
    ("ANRIND",   "Analysis Reference Range Indicator",   "character", 8,  "$8.",    "ANRIND", "Derived",     "LOW/NORMAL/HIGH via admiral::derive_var_anrind",            ""),
    # Baseline + change
    ("ABLFL",    "Baseline Record Flag",                 "character", 1,  "$1.",    "NY",     "Derived",     "Y for last record where ADT <= TRTSDT",                     ""),
    ("BASE",     "Baseline Value",                       "float",     8,  "8.4",    "",       "Derived",     "AVAL where ABLFL=Y, carried to post-baseline rows",         ""),
    ("CHG",      "Change from Baseline",                 "float",     8,  "8.4",    "",       "Derived",     "AVAL - BASE",                                               ""),
    ("PCHG",     "Percent Change from Baseline",         "float",     8,  "8.2",    "",       "Derived",     "(AVAL - BASE) / BASE * 100",                                ""),
    # Analysis flag
    ("ANL01FL",  "Analysis Flag 01",                     "character", 1,  "$1.",    "NY",     "Derived",     "Y for baseline + scheduled post-baseline records",          ""),
    # ADSL covariates
    ("ARM",      "Description of Planned Arm",           "character", 40, "$40.",   "ARM",    "Predecessor", "ADSL.ARM",                                                  ""),
    ("ACTARM",   "Description of Actual Arm",            "character", 40, "$40.",   "ARM",    "Predecessor", "ADSL.ACTARM",                                               ""),
    ("TRTSDT",   "Date of First Exposure to Treatment",  "date",      8,  "DATE9.", "",       "Predecessor", "ADSL.TRTSDT",                                               ""),
    ("AGE",      "Age",                                  "integer",   8,  "8.",     "",       "Predecessor", "ADSL.AGE",                                                  ""),
    ("SEX",      "Sex",                                  "character", 1,  "$1.",    "SEX",    "Predecessor", "ADSL.SEX",                                                  ""),
    ("SAFFL",    "Safety Population Flag",               "character", 1,  "$1.",    "NY",     "Predecessor", "ADSL.SAFFL",                                                ""),
]

# ---------------------------------------------------------------------------
# ADTTE - Time-to-event analysis dataset
# ---------------------------------------------------------------------------
ADTTE = [
    ("STUDYID",  "Study Identifier",                     "character", 12, "$12.",   "",        "Predecessor", "DM.STUDYID",                                               ""),
    ("USUBJID",  "Unique Subject Identifier",            "character", 20, "$20.",   "",        "Predecessor", "ADSL.USUBJID",                                             ""),
    ("PARAMCD",  "Parameter Code",                       "character", 8,  "$8.",    "PARAMCD", "Assigned",    "TTDAE for Time to Discontinuation due to AE",              ""),
    ("PARAM",    "Parameter",                            "character", 200,"$200.",  "PARAM",   "Assigned",    "Time to Discontinuation due to AE",                        ""),
    ("AVAL",     "Analysis Value (Days)",                "float",     8,  "8.",     "",        "Derived",     "Event/censor date - STARTDT (in days)",                    ""),
    ("CNSR",     "Censor",                               "integer",   8,  "8.",     "CNSR",    "Derived",     "0 if event observed, 1 if censored",                       ""),
    ("EVNTDESC", "Event Description",                    "character", 200,"$200.",  "",        "Derived",     "Discontinued due to AE / Death / End of treatment / Last contact", ""),
    ("SRCDOM",   "Source Domain",                        "character", 8,  "$8.",    "",        "Derived",     "Source SDTM domain (DS, AE, etc.)",                        ""),
    ("SRCVAR",   "Source Variable",                      "character", 32, "$32.",   "",        "Derived",     "Source variable name on the source domain",                ""),
    ("SRCSEQ",   "Source Sequence Number",               "integer",   8,  "8.",     "",        "Derived",     "Source --SEQ value",                                       ""),
    ("STARTDT",  "Time-to-Event Origin Date",            "date",      8,  "DATE9.", "",        "Derived",     "ADSL.TRTSDT",                                              ""),
    ("ADT",      "Analysis Date (Event/Censor)",         "date",      8,  "DATE9.", "",        "Derived",     "Date of event or censoring",                               ""),
    # ADSL covariates
    ("ARM",      "Description of Planned Arm",           "character", 40, "$40.",   "ARM",     "Predecessor", "ADSL.ARM",                                                 ""),
    ("ACTARM",   "Description of Actual Arm",            "character", 40, "$40.",   "ARM",     "Predecessor", "ADSL.ACTARM",                                              ""),
    ("AGE",      "Age",                                  "integer",   8,  "8.",     "",        "Predecessor", "ADSL.AGE",                                                 ""),
    ("SEX",      "Sex",                                  "character", 1,  "$1.",    "SEX",     "Predecessor", "ADSL.SEX",                                                 ""),
    ("SAFFL",    "Safety Population Flag",               "character", 1,  "$1.",    "NY",      "Predecessor", "ADSL.SAFFL",                                               ""),
]

# ---------------------------------------------------------------------------
# ADQSADAS - Questionnaire BDS for ADAS-Cog scores
# ---------------------------------------------------------------------------
ADQSADAS = [
    ("STUDYID",  "Study Identifier",                     "character", 12, "$12.",   "",         "Predecessor", "DM.STUDYID",                                              ""),
    ("USUBJID",  "Unique Subject Identifier",            "character", 20, "$20.",   "",         "Predecessor", "QS.USUBJID",                                              ""),
    ("SUBJID",   "Subject Identifier for the Study",     "character", 8,  "$8.",    "",         "Predecessor", "DM.SUBJID",                                               ""),
    # Parameter
    ("PARAMCD",  "Parameter Code",                       "character", 8,  "$8.",    "ADAS_PARAMCD", "Derived", "ACTOT=Total Score; ACITM01-ACITM11=Item scores",          ""),
    ("PARAM",    "Parameter",                            "character", 200,"$200.",  "ADAS_PARAM",   "Derived", "Full text per PARAMCD",                                   ""),
    ("PARAMN",   "Parameter (N)",                        "integer",   8,  "8.",     "ADAS_PARAMN",  "Derived", "Sequential numeric per PARAMCD",                          ""),
    # Visit
    ("VISIT",    "Visit Name",                           "character", 40, "$40.",   "VISIT",    "Predecessor", "QS.VISIT",                                                ""),
    ("VISITNUM", "Visit Number",                         "float",     8,  "8.",     "",         "Predecessor", "QS.VISITNUM",                                             ""),
    ("AVISIT",   "Analysis Visit",                       "character", 40, "$40.",   "AVISIT",   "Derived",     "Mapped from VISIT (Baseline, Week 8, Week 16, Week 24)",  ""),
    ("AVISITN",  "Analysis Visit (N)",                   "integer",   8,  "8.",     "AVISITN",  "Derived",     "0=Baseline, 8=Week 8, 16=Week 16, 24=Week 24",            ""),
    # Dates
    ("ADT",      "Analysis Date",                        "date",      8,  "DATE9.", "",         "Derived",     "Date portion of QS.QSDTC",                                ""),
    ("ADY",      "Analysis Relative Day",                "integer",   8,  "8.",     "",         "Derived",     "ADT - TRTSDT + 1",                                        ""),
    # Values
    ("AVAL",     "Analysis Value",                       "float",     8,  "8.",     "",         "Derived",     "QS.QSSTRESN",                                             ""),
    ("AVALC",    "Analysis Value (C)",                   "character", 200,"$200.",  "",         "Derived",     "QS.QSSTRESC when AVAL missing",                           ""),
    # Baseline + change
    ("ABLFL",    "Baseline Record Flag",                 "character", 1,  "$1.",    "NY",       "Derived",     "Y for last record where ADT <= TRTSDT per PARAMCD",       ""),
    ("BASE",     "Baseline Value",                       "float",     8,  "8.",     "",         "Derived",     "AVAL where ABLFL=Y, carried to post-baseline rows",       ""),
    ("CHG",      "Change from Baseline",                 "float",     8,  "8.",     "",         "Derived",     "AVAL - BASE",                                             ""),
    ("PCHG",     "Percent Change from Baseline",         "float",     8,  "8.2",    "",         "Derived",     "(AVAL - BASE) / BASE * 100",                              ""),
    # Analysis flags
    ("ANL01FL",  "Analysis Flag 01 - Primary",           "character", 1,  "$1.",    "NY",       "Derived",     "Y for Baseline + Week 24 records on PARAMCD='ACTOT'",     ""),
    # ADSL covariates
    ("ARM",      "Description of Planned Arm",           "character", 40, "$40.",   "ARM",      "Predecessor", "ADSL.ARM",                                                ""),
    ("ACTARM",   "Description of Actual Arm",            "character", 40, "$40.",   "ARM",      "Predecessor", "ADSL.ACTARM",                                             ""),
    ("TRTSDT",   "Date of First Exposure to Treatment",  "date",      8,  "DATE9.", "",         "Predecessor", "ADSL.TRTSDT",                                             ""),
    ("AGE",      "Age",                                  "integer",   8,  "8.",     "",         "Predecessor", "ADSL.AGE",                                                ""),
    ("SEX",      "Sex",                                  "character", 1,  "$1.",    "SEX",      "Predecessor", "ADSL.SEX",                                                ""),
    ("SAFFL",    "Safety Population Flag",               "character", 1,  "$1.",    "NY",       "Predecessor", "ADSL.SAFFL",                                               ""),
    ("EFFFL",    "Efficacy Population Flag",             "character", 1,  "$1.",    "NY",       "Predecessor", "ADSL.EFFFL",                                               ""),
]

# ---------------------------------------------------------------------------
# Analysis Results Metadata (ARM) - separate sheet structure
# ---------------------------------------------------------------------------
# ARM tracks TLF -> ADaM -> analysis spec linkage.
ARM_COLS = [
    "tlf_id", "tlf_title", "dataset", "analysis_variable",
    "population", "stratification", "method", "reference_section",
]
ARM_ROWS = [
    ("t_14_1_1_demog",   "Demographic and Baseline Characteristics by Treatment Arm",
        "ADSL", "AGE, AGEGR1, SEX, RACE", "ITT", "ARM",
        "Descriptive statistics (n, mean, SD, median, range; n, %)", "SAP 5.1"),
    ("t_14_1_2_disp",    "Subject Disposition by Treatment Arm",
        "ADSL", "EOSSTT, DCSREAS", "ITT", "ARM",
        "Counts and percentages", "SAP 5.2"),
    ("t_14_2_1_efficacy","Change from Baseline in ADAS-Cog Total at Week 24",
        "ADQSADAS", "CHG", "EFF", "ARM",
        "MMRM with treatment, visit, treatment*visit, baseline; unstructured covariance", "SAP 6.1"),
    ("t_14_3_1_ae_soc",  "Adverse Events by System Organ Class and Treatment Arm",
        "ADAE", "AOCCSFL=Y, AOCCPFL=Y", "SAF", "ARM x AESOC",
        "Counts and percentages of subjects with >=1 AE", "SAP 7.1"),
    ("l_16_2_1_ae",      "Listing of All Adverse Events",
        "ADAE", "all", "SAF", "USUBJID",
        "Subject-level listing", "SAP App A"),
    ("l_16_2_2_lab_oor", "Listing of Lab Values Outside Normal Range",
        "ADLB", "filter ANRIND in (LOW,HIGH)", "SAF", "USUBJID, PARAM",
        "Subject-level listing", "SAP App B"),
    ("f_14_2_1_km_tte",  "Kaplan-Meier Plot of Time to Discontinuation due to AE",
        "ADTTE", "AVAL, CNSR", "SAF", "ARM",
        "Kaplan-Meier estimator; log-rank p-value; median survival times", "SAP 6.2"),
    ("f_14_2_2_adas_box","Boxplot of ADAS-Cog Change from Baseline by Visit and Treatment Arm",
        "ADQSADAS", "CHG", "EFF", "ARM x AVISIT",
        "Boxplot showing distribution per arm per visit", "SAP 6.3"),
]


def _write_xlsx(filename: str, dataset: str, rows: list[tuple]) -> Path:
    """Write a single-sheet ADaM spec workbook to metadata/<filename>."""
    wb = Workbook()
    ws = wb.active
    ws.title = "Variables"

    # Header
    for col_idx, hdr in enumerate(HEADERS, start=1):
        cell = ws.cell(row=1, column=col_idx, value=hdr)
        cell.font = HEADER_FONT
        cell.fill = HEADER_FILL
        cell.alignment = Alignment(horizontal="left")

    # Data
    for r_idx, row in enumerate(rows, start=2):
        var, label, vtype, length, fmt, codelist, origin, deriv, comment = row
        ws.cell(row=r_idx, column=1, value=dataset)
        ws.cell(row=r_idx, column=2, value=var)
        ws.cell(row=r_idx, column=3, value=label)
        ws.cell(row=r_idx, column=4, value=vtype)
        ws.cell(row=r_idx, column=5, value=length)
        ws.cell(row=r_idx, column=6, value=fmt)
        ws.cell(row=r_idx, column=7, value=codelist)
        ws.cell(row=r_idx, column=8, value=origin)
        ws.cell(row=r_idx, column=9, value=deriv)
        ws.cell(row=r_idx, column=10, value=comment)

    # Column widths
    widths = [10, 12, 42, 12, 8, 12, 14, 14, 60, 30]
    for i, w in enumerate(widths, start=1):
        ws.column_dimensions[get_column_letter(i)].width = w

    # Freeze header
    ws.freeze_panes = "A2"

    out_path = OUT / filename
    wb.save(out_path)
    return out_path


def _write_arm() -> Path:
    """Write the Analysis Results Metadata workbook."""
    wb = Workbook()
    ws = wb.active
    ws.title = "ARM"

    for col_idx, hdr in enumerate(ARM_COLS, start=1):
        cell = ws.cell(row=1, column=col_idx, value=hdr)
        cell.font = HEADER_FONT
        cell.fill = HEADER_FILL

    for r_idx, row in enumerate(ARM_ROWS, start=2):
        for c_idx, value in enumerate(row, start=1):
            ws.cell(row=r_idx, column=c_idx, value=value)

    widths = [20, 60, 12, 30, 12, 20, 70, 18]
    for i, w in enumerate(widths, start=1):
        ws.column_dimensions[get_column_letter(i)].width = w
    ws.freeze_panes = "A2"

    out = OUT / "arm_metadata.xlsx"
    wb.save(out)
    return out


def main() -> None:
    paths = [
        _write_xlsx("adsl_spec.xlsx",     "ADSL",     ADSL),
        _write_xlsx("adae_spec.xlsx",     "ADAE",     ADAE),
        _write_xlsx("adlb_spec.xlsx",     "ADLB",     ADLB),
        _write_xlsx("adtte_spec.xlsx",    "ADTTE",    ADTTE),
        _write_xlsx("adqsadas_spec.xlsx", "ADQSADAS", ADQSADAS),
        _write_arm(),
    ]
    totals = [len(ADSL), len(ADAE), len(ADLB), len(ADTTE), len(ADQSADAS), len(ARM_ROWS)]
    for p, n in zip(paths, totals):
        print(f"wrote {p.relative_to(REPO)}  ({n} rows)")


if __name__ == "__main__":
    main()
