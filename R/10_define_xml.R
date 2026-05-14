# 10_define_xml.R - Generate Define-XML v2.0 from metadata Excel specs.
#
# Output : outputs/define/define.xml
#          outputs/define/stylesheet/define2-0-0.xsl  (user-supplied, see docs)
#
# The Define-XML 2.0 schema (def:DefineVersion="2.0.0") is built directly
# with {xml2}. {metacore} is also available but our flat single-sheet specs
# don't map 1:1 to the metacore P21 format, so we emit XML elements directly.

source(here::here("R", "00_setup.R"))
source(here::here("R", "helpers.R"))
suppressPackageStartupMessages(library(xml2))

log_step("10_define_xml: start")

DATASETS <- c(
  ADSL     = "Subject-Level Analysis Dataset",
  ADAE     = "Adverse Events Analysis Dataset",
  ADLB     = "Laboratory Analysis Dataset",
  ADTTE    = "Time-to-Event Analysis Dataset",
  ADQSADAS = "ADAS-Cog Questionnaire Analysis Dataset"
)

STRUCTURE <- c(
  ADSL     = "One record per subject",
  ADAE     = "One record per subject per adverse event",
  ADLB     = "One record per subject per parameter per visit",
  ADTTE    = "One record per subject per parameter",
  ADQSADAS = "One record per subject per parameter per visit"
)

# ------------------------------------------- helpers --------------------- #

#' Map our spec `type` column to Define-XML DataType.
spec_type_to_datatype <- function(t) {
  vapply(t, function(x) switch(
    x,
    "character" = "text",
    "integer"   = "integer",
    "float"     = "float",
    "numeric"   = "float",
    "date"      = "date",
    "datetime"  = "datetime",
    "text"
  ), character(1))
}

#' Add a <Description><TranslatedText> child to a parent node.
add_description <- function(parent, text, lang = "en") {
  desc <- xml_add_child(parent, "Description")
  xml_add_child(desc, "TranslatedText", text, "xml:lang" = lang)
}


# ------------------------------------------- root ----------------------- #

now_iso <- format(Sys.time(), "%Y-%m-%dT%H:%M:%S")
file_oid <- paste0("DEFINE.", STUDY_ID, ".ADaM.", format(Sys.Date(), "%Y%m%d"))

odm <- xml_new_root(
  "ODM",
  xmlns                = "http://www.cdisc.org/ns/odm/v1.3",
  "xmlns:def"          = "http://www.cdisc.org/ns/def/v2.0",
  "xmlns:xlink"        = "http://www.w3.org/1999/xlink",
  "xmlns:xsi"          = "http://www.w3.org/2001/XMLSchema-instance",
  ODMVersion           = "1.3.2",
  FileType             = "Snapshot",
  FileOID              = file_oid,
  CreationDateTime     = now_iso,
  "def:Context"        = "Other"
)

study <- xml_add_child(odm, "Study", OID = paste0("STUDY.", STUDY_ID))

# GlobalVariables ----------------------------------------------------------
gv <- xml_add_child(study, "GlobalVariables")
xml_add_child(gv, "StudyName",        STUDY_ID)
xml_add_child(gv, "StudyDescription", STUDY_TITLE)
xml_add_child(gv, "ProtocolName",     STUDY_ID)

# MetaDataVersion ----------------------------------------------------------
mdv <- xml_add_child(
  study, "MetaDataVersion",
  OID                  = paste0("MDV.", STUDY_ID, ".ADaM"),
  Name                 = "ADaM Analysis Datasets",
  Description          = "Define-XML for ADaM datasets in the CDISC Pilot replication",
  "def:DefineVersion"  = "2.0.0",
  "def:StandardName"   = "ADaMIG",
  "def:StandardVersion" = "1.3"
)


# Pre-build CommentDef / MethodDef OIDs we will reference repeatedly.
# Each derivation in the spec gets a MethodDef; each (variable-level) comment
# gets a CommentDef. We deduplicate identical strings.
all_specs <- purrr::map_dfr(tolower(names(DATASETS)), function(ds) {
  s <- read_metadata_spec(ds)
  s %>% mutate(dataset = toupper(dataset),
               variable = toupper(variable))
})

unique_methods  <- all_specs %>%
  filter(origin == "Derived", !is.na(derivation), nzchar(derivation)) %>%
  distinct(dataset, variable, derivation) %>%
  mutate(method_oid = sprintf("MT.%s.%s", dataset, variable))

unique_comments <- all_specs %>%
  filter(!is.na(comment), nzchar(comment)) %>%
  distinct(dataset, variable, comment) %>%
  mutate(comment_oid = sprintf("COM.%s.%s", dataset, variable))


# ----------------------------------------- ItemGroupDef per dataset ----- #
for (ds in names(DATASETS)) {
  spec <- read_metadata_spec(tolower(ds))
  spec <- spec %>%
    mutate(variable = toupper(variable),
           order = row_number())

  igd <- xml_add_child(
    mdv, "ItemGroupDef",
    OID                   = paste0("IG.", ds),
    Name                  = ds,
    Repeating             = if (ds == "ADSL") "No" else "Yes",
    IsReferenceData       = "No",
    Purpose               = "Analysis",
    SASDatasetName        = ds,
    "def:Structure"       = STRUCTURE[[ds]],
    "def:Class"           = if (ds == "ADSL") "SUBJECT LEVEL ANALYSIS DATASET"
                            else if (ds == "ADAE") "OCCURRENCE DATA STRUCTURE"
                            else "BASIC DATA STRUCTURE",
    "def:ArchiveLocationID" = paste0("LF.", ds)
  )
  add_description(igd, DATASETS[[ds]])

  for (i in seq_len(nrow(spec))) {
    xml_add_child(
      igd, "ItemRef",
      ItemOID    = sprintf("IT.%s.%s", ds, spec$variable[i]),
      OrderNumber = spec$order[i],
      Mandatory  = "Yes"
    )
  }

  # Archive location leaf (xpt file reference)
  leaf <- xml_add_child(igd, "def:leaf",
                       ID = paste0("LF.", ds),
                       "xlink:href" = sprintf("../../data/xpt/%s.xpt",
                                              tolower(ds)))
  xml_add_child(leaf, "def:title", sprintf("%s.xpt", tolower(ds)))
}


# ----------------------------------------- ItemDef per variable -------- #
for (ds in names(DATASETS)) {
  spec <- read_metadata_spec(tolower(ds))
  spec <- spec %>% mutate(variable = toupper(variable))

  for (i in seq_len(nrow(spec))) {
    item <- xml_add_child(
      mdv, "ItemDef",
      OID      = sprintf("IT.%s.%s", ds, spec$variable[i]),
      Name     = spec$variable[i],
      DataType = spec_type_to_datatype(spec$type[i]),
      Length   = as.character(spec$length[i])
    )
    add_description(item, spec$label[i])

    # Origin
    origin <- xml_add_child(item, "def:Origin", Type = spec$origin[i])
    if (!is.na(spec$derivation[i]) && nzchar(spec$derivation[i]) &&
        spec$origin[i] != "Derived") {
      # Predecessor/Assigned: short pointer text
      add_description(origin, spec$derivation[i])
    }

    # Reference to MethodDef for derivations
    if (spec$origin[i] == "Derived") {
      method_oid <- sprintf("MT.%s.%s", ds, spec$variable[i])
      xml_add_child(item, "def:MethodRef",
                   MethodOID = method_oid)
    }
  }
}


# ----------------------------------------- MethodDef per derivation ---- #
for (i in seq_len(nrow(unique_methods))) {
  m <- xml_add_child(
    mdv, "def:MethodDef",
    OID  = unique_methods$method_oid[i],
    Name = sprintf("Derivation of %s.%s",
                   unique_methods$dataset[i],
                   unique_methods$variable[i]),
    Type = "Computation"
  )
  add_description(m, unique_methods$derivation[i])
}


# ----------------------------------------- CommentDef per comment ----- #
for (i in seq_len(nrow(unique_comments))) {
  c_ <- xml_add_child(
    mdv, "def:CommentDef",
    OID = unique_comments$comment_oid[i]
  )
  add_description(c_, unique_comments$comment[i])
}


# ----------------------------------------- Write out ------------------- #
xml_path <- file.path(PATH_DEFINE, "define.xml")

# Inject the XSL processing instruction at the top.
write_xml(odm, xml_path)
content <- readr::read_file(xml_path)
content <- sub(
  "<\\?xml version=\"1.0\".*?\\?>",
  paste0(
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n",
    "<?xml-stylesheet type=\"text/xsl\" href=\"stylesheet/define2-0-0.xsl\"?>"
  ),
  content,
  perl = TRUE
)
readr::write_file(content, xml_path)

n_items   <- length(xml_find_all(odm, "//ItemDef"))
n_groups  <- length(xml_find_all(odm, "//ItemGroupDef"))
n_methods <- nrow(unique_methods)
n_comm    <- nrow(unique_comments)

log_step("Wrote %s", xml_path)
log_step("  ItemGroupDefs: %d", n_groups)
log_step("  ItemDefs:      %d", n_items)
log_step("  MethodDefs:    %d", n_methods)
log_step("  CommentDefs:   %d", n_comm)
log_step("Place define2-0-0.xsl in %s/stylesheet/ to render in a browser.", PATH_DEFINE)
log_step("10_define_xml: done")
