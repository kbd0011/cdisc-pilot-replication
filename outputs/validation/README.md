# `outputs/validation/`

This directory holds the pipeline's validation reports. Committed now:
`define_xml_validation.json` and `xpt_metadata_check.json`. The SAS
`PROC COMPARE` and Pinnacle 21 reports described below are added once those
runs are done; neither has been run yet.

## 1. `proc_compare.log` + `proc_compare.html`

From SAS ODA (`sas/compare_r_sas.sas`), not yet run. Compares R-built ADSL
with SAS-built ADSL to `criterion=1e-9`. Success line in the log:

```
NOTE: No unequal values were found.
```

See [sas/README.md](../../sas/README.md) for the ODA run instructions.

## 2. `define_xml_validation.json`

From `python/validate_define.py`. The committed report is the well-formedness
check (valid, 0 errors); the XSD check has not been run. JSON report with:
- `valid`: boolean
- `phase`: "well-formed" or "schema"
- `errors`: list of {line, column, message}

Two modes:
- **Well-formed only** (default, no XSD needed):
  ```bash
  python python/validate_define.py \
      --define outputs/define/define.xml \
      --out outputs/validation/define_xml_validation.json \
      --well-formed-only
  ```
- **Full XSD validation** (requires CDISC Define-XML 2.0 XSD):
  1. Sign in at https://www.cdisc.org (free account)
  2. Download "Define-XML 2.0 Specification" → unzip → place `define2-0-0.xsd`
     at `outputs/define/stylesheet/define2-0-0.xsd`
  3. Also drop `define2-0-0.xsl` there so `define.xml` renders in a browser
  4. Re-run without `--well-formed-only`

## 3. `xpt_metadata_check.json`

From `python/xpt_metadata_check.py`. Per-dataset report comparing each XPT
file's column order, labels, and observed character lengths against the
metadata Excel spec. The committed report shows all 5 datasets matching their
specs. Run with:

```bash
python python/xpt_metadata_check.py
```

## 4. Pinnacle 21 Community reports

Not yet run. P21 is a desktop application, run manually:

1. Open Pinnacle 21 Community.
2. **New Validation**:
   - Validator: **ADaMIG 1.3**
   - Data Type: **ADaM**
   - Source: `data/xpt/` (drag in all 5 XPT files)
   - Define.xml: `outputs/define/define.xml`
3. Run.
4. When complete, export the report (Excel) and save the PDF summary:
   - `outputs/validation/pinnacle21_adam.xlsx`
   - `outputs/validation/pinnacle21_adam.pdf`
5. Parse the Excel for a structured summary:
   ```bash
   python python/pinnacle21_parser.py \
       --report outputs/validation/pinnacle21_adam.xlsx \
       --out    outputs/validation/pinnacle21_summary.json
   ```
   The summary contains a shields.io-compatible badge object you can paste
   into the README.

### Iterating to zero issues

If P21 reports issues:
- **Spec issues** (wrong label, wrong length, wrong type) → edit
  `python/gen_metadata.py`, re-run it to regenerate the specs, re-run `R/06_export_xpt.R`.
- **Derivation issues** (missing required variable, wrong derivation) → edit
  the corresponding `R/0X_<ds>.R` script, re-run, re-export.
- **define.xml issues** → edit `R/10_define_xml.R`, re-run.

Re-run P21 after each round of fixes. **Goal:** zero errors, zero warnings,
notes only.

### Commit policy

Commit `proc_compare.html`, `proc_compare.log`, `pinnacle21_adam.pdf`,
`define_xml_validation.json`, `xpt_metadata_check.json`, and
`pinnacle21_summary.json`. The full
`pinnacle21_adam.xlsx` is also small enough to commit.
