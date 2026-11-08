# SAS Workflow (SAS OnDemand for Academics)

These programs are the SAS side of a planned R-vs-SAS cross-check. `adsl.sas` rebuilds **ADSL** from the same SDTM source the R pipeline uses, `tlf_demog.sas` builds the demographics table in SAS, and `compare_r_sas.sas` runs `PROC COMPARE` between the R and SAS ADSL datasets.

**Status:** written for SAS OnDemand for Academics and not yet run. No SAS log or output is committed; the files below are added once the run is done.

## One-time setup on SAS ODA

1. Sign in: https://welcome.oda.sas.com
2. Open **SAS Studio** (the web IDE).
3. Create a project folder under your home (e.g. `~/cdisc-pilot/`) with these subfolders:
   ```
   ~/cdisc-pilot/
   ├── sdtm/         (DM, EX, DS, AE XPT inputs)
   ├── raw/          (QS XPT input)
   ├── xpt/          (R-built adsl.xpt + SAS-built sas_adsl.xpt)
   ├── adam/         (SAS7BDAT outputs)
   ├── validation/   (compare logs/HTML)
   └── programs/     (adsl.sas + compare_r_sas.sas)
   ```

## Workflow

Run these **once locally** before each SAS pass to produce uploadable XPT files:

```bash
make fetch-raw                       # downloads data/raw/qs.xpt (once)
Rscript R/01_adsl.R                  # builds R ADSL
Rscript R/05_adqsadas.R              # refines EFFFL on ADSL
Rscript R/06_export_xpt.R            # writes data/xpt/adsl.xpt
Rscript R/export_sdtm_for_sas.R      # writes data/xpt/sdtm/{dm,ex,ds,ae}.xpt
```

Upload via SAS Studio (drag-and-drop into the file browser):

| Local file                        | SAS ODA path             |
|-----------------------------------|--------------------------|
| `data/xpt/sdtm/dm.xpt`            | `~/cdisc-pilot/sdtm/`    |
| `data/xpt/sdtm/ex.xpt`            | `~/cdisc-pilot/sdtm/`    |
| `data/xpt/sdtm/ds.xpt`            | `~/cdisc-pilot/sdtm/`    |
| `data/xpt/sdtm/ae.xpt`            | `~/cdisc-pilot/sdtm/`    |
| `data/raw/qs.xpt`                 | `~/cdisc-pilot/raw/`     |
| `data/xpt/adsl.xpt`               | `~/cdisc-pilot/xpt/`     |
| `sas/adsl.sas`                    | `~/cdisc-pilot/programs/`|
| `sas/compare_r_sas.sas`           | `~/cdisc-pilot/programs/`|

Then in SAS Studio:

1. Open `programs/adsl.sas`, click **Run**. Confirm the log ends with
   `NOTE: SAS ADSL built: 306 subjects, 39 variables`.
2. Open `programs/compare_r_sas.sas`, click **Run**. Look for:
   - `NOTE: No unequal values were found.` (PROC COMPARE log line) — or
   - `NOTE: R and SAS ADSL implementations are numerically equivalent.` (custom)

If diffs remain, `validation/proc_compare.html` shows the per-variable diff table.

## Pulling outputs back

Download from SAS ODA:

| SAS ODA path                              | Local path                              |
|-------------------------------------------|-----------------------------------------|
| `~/cdisc-pilot/xpt/sas_adsl.xpt`          | `data/xpt/sas_adsl.xpt`                 |
| `~/cdisc-pilot/validation/proc_compare.html` | `outputs/validation/proc_compare.html` |
| The full ODA log of `compare_r_sas.sas`   | `outputs/validation/proc_compare.log`   |

Commit `proc_compare.html` and `proc_compare.log`; they are the record of the R-vs-SAS comparison.

## What each program does

### `adsl.sas`
Written to mirror `R/01_adsl.R` step by step:
- DM base record selection
- Treatment dates (TRTSDT/TRTEDT/TRTSDTM/TRTEDTM/TRTDURD) from RFXSTDTC/RFXENDTC
- SAFFL from EX (non-missing EXTRT; placebo encoded as EXDOSE=0 in source)
- ITTFL from ARM membership in the three randomized arms
- Disposition variables (EOSSTT, DCSREAS, DCSREASP, EOTSTT) from last DS row per subject where DSCAT='DISPOSITION EVENT' AND DSDECOD≠'SCREEN FAILURE'
- AGEGR1/AGEGR1N, SEXN, RACEN
- DTHDT from DTHDTC; TRT01P=ARM, TRT01A=ACTARM
- EFFFL from QS post-baseline ACTOT presence (mirrors `R/05_adqsadas.R` final pass)

### `compare_r_sas.sas`
- Reads both XPTs into WORK
- `PROC COMPARE` with `id USUBJID`, `method=absolute`, `criterion=1e-9`
- Emits HTML for human review, plus a count of differing cells (`&n_diffs`)

### `tlf_demog.sas`
- Builds Table 14.1.1 (demographics, ITT population) from the SAS ADSL with `PROC MEANS`, `PROC FREQ` and `PROC REPORT`, for side-by-side review with the R table
