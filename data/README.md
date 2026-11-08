# `data/` — Reproducibility Notice

All inputs are the public CDISC Pilot SDTM data. The repository commits only the derived ADaM XPT files; SDTM inputs are loaded or downloaded at build time, and `data/raw/` and `data/intermediate/` are gitignored.

## How data flows

- **Primary source:** SDTM domains come from the [`{pharmaversesdtm}`](https://github.com/pharmaverse/pharmaversesdtm) R package (installed via `renv::restore()`). Domains used: `dm`, `ae`, `lb`, `ex`, `ds`.
- **External QS source:** `{pharmaversesdtm}` does not ship the CDISC Pilot ADAS-Cog questionnaire data, so `R/05_adqsadas.R` reads `data/raw/qs.xpt`, fetched from the canonical [cdisc-org/sdtm-adam-pilot-project](https://github.com/cdisc-org/sdtm-adam-pilot-project) repo. Run `make fetch-raw` to download.
- **Loaded** by `R/00_setup.R` / `R/helpers.R::read_pharmaverse()`.
- **`data/adam/`** — R-built ADaM datasets as `.rds` (intermediate working artifacts; gitignored).
- **`data/xpt/`** — Final XPT v5 submission deliverables produced by `R/06_export_xpt.R`. These are committed.

## Subdirectories

| Path | Contents | Committed? |
|---|---|---|
| `data/raw/` | External SDTM downloads (`qs.xpt`) | No — gitignored |
| `data/intermediate/` | Staging tables between scripts | No — gitignored |
| `data/adam/` | R-built ADaM `.rds` outputs | No — derivable |
| `data/xpt/` | Final XPT v5 ADaM deliverables | Yes |

## Reproduction

The data is fully reproducible from a clean clone:

```bash
Rscript -e 'renv::restore()'
Rscript R/run_all.R
```

With `data/raw/qs.xpt` in place (`make fetch-raw`), this populates `data/adam/` and `data/xpt/`.
