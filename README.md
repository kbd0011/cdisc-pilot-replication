# cdisc-pilot-replication

![pipeline](https://github.com/kbd0011/cdisc-pilot-replication/actions/workflows/pipeline.yml/badge.svg)
![validate](https://github.com/kbd0011/cdisc-pilot-replication/actions/workflows/validate.yml/badge.svg)
![R](https://img.shields.io/badge/R-4.6.0-276DC3?logo=r&logoColor=white)

> An R pipeline that rebuilds the ADaM analysis package for the CDISC SDTM/ADaM Pilot study (`CDISCPILOT01`, xanomeline TTS in mild-to-moderate Alzheimer's disease): five ADaM datasets built with `{admiral}`, exported as XPT v5 from variable-level specs, eight TLFs including an MMRM efficacy analysis, a Define-XML 2.0 file generated from the same specs, and a mock SAP and Analysis Data Reviewer's Guide. Inputs are the public CDISC Pilot SDTM domains.

## What's built

- **Five ADaM datasets with `{admiral}`** - ADSL, ADAE (OCCDS), ADLB and ADQSADAS (BDS), ADTTE - structured to ADaMIG 1.3: population flags, a 30-day treatment-emergent window, month-level AE date imputation, baseline/change derivations, first-occurrence flags, and source provenance on ADTTE (`SRCDOM`, `SRCVAR`, `SRCSEQ`).
- **Spec-driven XPT v5 export** - labels, lengths, types, formats and column order come from one Excel spec per dataset (141 variables in total), applied with `{xportr}`; `xpt_validate()` runs on each dataset before it is written.
- **Define-XML 2.0 generated from the specs** - built with `{xml2}`: 5 dataset definitions, 141 variable definitions with origins, 63 derivation methods, and file references for each XPT.
- **TLFs** - 4 tables (`{rtables}`, `{tern}`), 2 listings (`{rlistings}`), 2 figures (`survminer`, `ggplot2`). The efficacy table fits an MMRM (`{mmrm}`, unstructured covariance) to ADAS-Cog change from baseline at Weeks 8, 16 and 24 and reports Week 24 LS-mean differences versus placebo via `{emmeans}`.
- **Derivation tests** - a testthat suite of 90 tests and 745 expectations at run time, checking population counts, flag consistency, `CHG = AVAL - BASE`, occurrence-flag uniqueness, `ASEQ` ordering, and the XPT files against the specs.
- **Reproducible build** - `renv.lock` pins every R package; a Makefile drives fetch, build, validate and docs; the `pipeline` workflow restores the environment and runs the whole build plus the Python validators on GitHub Actions for each push to `main`.
- **Regulatory documents** - a mock Statistical Analysis Plan (MMRM, ICH E9(R1) estimand, KM/Cox, missing-data sensitivity) and an ADRG following the PHUSE template, both written in Quarto.

## Repository contents

| Deliverable | Path | Format |
|---|---|---|
| 5 ADaM XPT v5 datasets | `data/xpt/*.xpt` | binary, committed |
| 4 tables | `outputs/tlfs/t_*.pdf` | PDF |
| 2 listings | `outputs/tlfs/l_*.pdf` | PDF |
| 2 figures | `outputs/tlfs/f_*.pdf` | PDF |
| Define-XML 2.0 | `outputs/define/define.xml` | XML |
| Validation reports | `outputs/validation/*.json` | JSON |
| Statistical Analysis Plan | `docs/sap/sap.pdf` | PDF |
| Analysis Data Reviewer's Guide | `docs/adrg/adrg.pdf` | PDF |
| SAS cross-check programs | `sas/*.sas` | SAS, not yet run |

## Pipeline architecture

```
pharmaversesdtm                cdisc-org/sdtm-adam-pilot-project
  (DM, EX, DS, AE, LB)           (QS.xpt, fetched into data/raw/)
        │                                  │
        └────────────────┬─────────────────┘
                         ▼
          R/01_adsl.R - R/05_adqsadas.R   ({admiral})
                         │
                         ▼
          data/adam/*.rds  ──►  tests/ (testthat)
                         │
                         ▼
          R/06_export_xpt.R   ({xportr}, specs in metadata/)
                         │
                         ▼
          data/xpt/*.xpt  ──►  python/xpt_metadata_check.py
                         │
        ┌────────────────┴─────────────────┐
        ▼                                  ▼
   R/07 - R/09                       R/10_define_xml.R
   tables, listings, figures         define.xml v2.0 ──► python/validate_define.py
        │                                  │
        ▼                                  ▼
   outputs/tlfs/                     outputs/define/

Set up, not yet run:
   sas/adsl.sas + sas/compare_r_sas.sas   SAS ADSL build and PROC COMPARE against data/xpt/adsl.xpt
   Pinnacle 21 Community (ADaMIG 1.3)     report parsed by python/pinnacle21_parser.py
```

## Reproduce

```bash
git clone https://github.com/kbd0011/cdisc-pilot-replication.git
cd cdisc-pilot-replication

# 1. Restore the exact R package versions pinned in renv.lock
Rscript -e 'renv::restore()'

# 2. Install Python validators
pip install -r requirements.txt

# 3. Download the external SDTM QS domain (qs.xpt, ~33 MB)
make fetch-raw

# 4. Run the whole pipeline
make all
```

`make all` runs three phases:

```
make pipeline   # R/run_all.R: ADaM build, XPT export, TLFs, define.xml, then the testthat suite
make validate   # define.xml well-formedness + XPT-vs-spec check (+ P21 parse once a report exists)
make docs       # Quarto render of the SAP and ADRG to PDF
```

The SAS programs are written for SAS OnDemand for Academics and are run by hand - see [sas/README.md](sas/README.md).

## Results

| Dataset | Rows | Vars | XPT size |
|---|---:|---:|---:|
| ADSL | 306 (254 randomized, 233 in efficacy population) | 39 | 254 KB |
| ADAE | 1,191 (1,122 treatment-emergent) | 31 | 1.3 MB |
| ADLB | 58,700 (46 parameters) | 28 | 40.5 MB |
| ADTTE | 254 (92 events) | 17 | 154 KB |
| ADQSADAS | 12,241 | 26 | 8.2 MB |

The efficacy table (`outputs/tlfs/t_14_2_1_efficacy.pdf`) reports Week 24 LS-mean differences in ADAS-Cog change versus placebo of -1.64 (SE 1.17, p = 0.280) for the low dose and -0.82 (SE 1.15, p = 0.689) for the high dose.

| Check | Result | Evidence |
|---|---|---|
| XPT vs spec: column order, labels, character lengths (`python/xpt_metadata_check.py`) | All 5 datasets match their specs | `outputs/validation/xpt_metadata_check.json` |
| `define.xml` well-formedness (`python/validate_define.py`) | Well-formed, 0 errors | `outputs/validation/define_xml_validation.json` |
| Define-XML 2.0 XSD validation | Supported by `validate_define.py`; needs the CDISC XSD, not yet run | [outputs/validation/README.md](outputs/validation/README.md) |
| testthat suite | 90 tests, 745 expectations, run at the end of `R/run_all.R` | `tests/` |
| Pinnacle 21 Community, ADaMIG 1.3 | Not yet run; steps and report parser in place | [outputs/validation/README.md](outputs/validation/README.md) |
| SAS `PROC COMPARE`, R vs SAS ADSL | Not yet run; programs written | [sas/README.md](sas/README.md) |

## Documentation

- [`docs/sap/sap.pdf`](docs/sap/sap.pdf) - mock Statistical Analysis Plan (MMRM, ICH E9(R1) estimand, KM/Cox, missing-data sensitivity)
- [`docs/adrg/adrg.pdf`](docs/adrg/adrg.pdf) - Analysis Data Reviewer's Guide (PHUSE 2019-07-18 template)
- [`sas/README.md`](sas/README.md) - SAS OnDemand for Academics workflow
- [`outputs/validation/README.md`](outputs/validation/README.md) - validation reports, Pinnacle 21 and XSD steps
- [`data/README.md`](data/README.md) - source data and reproducibility notes
- [`metadata/README.md`](metadata/README.md) - variable-level spec format

## Layout

```
cdisc-pilot-replication/
├── R/                      pipeline scripts (00_setup → 10_define_xml + run_all)
├── sas/                    SAS ADSL build, demographics table, PROC COMPARE (not yet run)
├── python/                 spec generator, define.xml and XPT validators, P21 report parser
├── metadata/               variable-level Excel specs (141 vars across 5 datasets)
├── data/
│   ├── raw/                external SDTM (qs.xpt) - gitignored
│   ├── adam/               R-built ADaM .rds - gitignored
│   └── xpt/                XPT v5 ADaM datasets
├── outputs/
│   ├── tlfs/               4 tables, 2 listings, 2 figures
│   ├── validation/         JSON validation reports
│   └── define/             define.xml + (user-supplied) define2-0-0.{xsd,xsl}
├── docs/
│   ├── sap/sap.pdf
│   └── adrg/adrg.pdf
└── tests/                  testthat (90 tests, 745 expectations)
```

## Scope and limitations

- **External checks still to run.** Pinnacle 21 Community and the SAS `PROC COMPARE` cross-check are set up but have not been run, and no SAS log or output is committed. ADaMIG 1.3 conformance rests on the design and the repo's own checks until the P21 report is in.
- **Define-XML coverage.** `define.xml` carries dataset and variable metadata, origins and derivation methods; codelists, value-level metadata and analysis results metadata are not emitted yet (`metadata/arm_metadata.xlsx` is drafted but not wired in).
- **AE summary table.** `t_14_3_1_ae_soc` uses treatment-emergent AE records rather than Safety-population subjects as the percentage denominator, and its SOC row labels do not print. Both are fixes to make in `R/07_tlf_tables.R`.
- **Test gating.** `R/run_all.R` reports test results without stopping on a failure, so the `pipeline` workflow status reflects the build, not the test outcome.
- **Replication scope.** The outputs have not been compared value-by-value with the original pilot submission's ADaM datasets or TLFs. The SAP also plans analyses the pipeline does not implement (CIBIC+, Cox model, multiple imputation, tipping-point, lab shift tables).

## License

MIT - see `LICENSE`.
