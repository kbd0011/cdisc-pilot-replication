# `metadata/` — Variable-Level Specifications

One Excel file per ADaM dataset. Columns:

| Column | Description |
|---|---|
| `dataset` | ADSL, ADAE, ADLB, ADTTE, ADQSADAS |
| `variable` | Variable name (uppercase, ≤8 chars per CDISC) |
| `label` | Variable label (≤40 chars) |
| `type` | `character`, `integer`, `float`, or `date` |
| `length` | Numeric length (for XPT v5) |
| `format` | SAS format (e.g., `DATE9.`, `$50.`) |
| `codelist` | Optional CDISC controlled-terminology reference |
| `origin` | `CRF`, `Derived`, `Assigned`, or `Predecessor` |
| `derivation` | Plain-English description (used in define.xml MethodDef) |
| `comment` | Optional define.xml CommentDef text |

These files feed:

- `R/06_export_xpt.R` via `{xportr}` (applies labels, lengths, formats to XPT)
- `R/10_define_xml.R` via `{metacore}` (emits define.xml v2.0)
- `python/xpt_metadata_check.py` (round-trip verification)

## Files

- `adsl_spec.xlsx`
- `adae_spec.xlsx`
- `adlb_spec.xlsx`
- `adtte_spec.xlsx`
- `adqsadas_spec.xlsx`
- `arm_metadata.xlsx` — Analysis Results Metadata

To be authored in **Phase 1**.
