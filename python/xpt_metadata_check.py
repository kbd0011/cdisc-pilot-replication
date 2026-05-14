"""Cross-check each XPT file's variable labels and column lengths against
its metadata Excel spec.

Reads each xpt in data/xpt/<ds>.xpt and compares column order, labels, and
observed character lengths to metadata/<ds>_spec.xlsx.

Usage:
    python python/xpt_metadata_check.py \\
        --xpt-dir data/xpt \\
        --meta-dir metadata \\
        --out outputs/validation/xpt_metadata_check.json

Exit code 0 if all datasets pass, 1 otherwise.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import click
import pandas as pd
import pyreadstat

DATASETS = ["adsl", "adae", "adlb", "adtte", "adqsadas"]


def _check_one(ds: str, xpt_dir: Path, meta_dir: Path) -> dict:
    xpt_path  = xpt_dir / f"{ds}.xpt"
    spec_path = meta_dir / f"{ds}_spec.xlsx"

    if not xpt_path.exists():
        return {"dataset": ds.upper(), "ok": False,
                "errors": [f"missing XPT: {xpt_path}"]}
    if not spec_path.exists():
        return {"dataset": ds.upper(), "ok": False,
                "errors": [f"missing spec: {spec_path}"]}

    df, meta = pyreadstat.read_xport(str(xpt_path))
    spec = pd.read_excel(spec_path)
    spec_vars = [v.upper() for v in spec["variable"].tolist()]
    xpt_vars  = [c.upper() for c in df.columns]

    errors: list[str] = []

    # 1. Column order matches spec order
    if xpt_vars != spec_vars:
        errors.append(
            f"column order mismatch:\n  spec: {spec_vars}\n  xpt:  {xpt_vars}"
        )

    # 2. Every spec variable has a label, and it matches.
    labels = meta.column_names_to_labels  # dict[name] -> label
    for _, row in spec.iterrows():
        v   = str(row["variable"]).upper()
        exp = str(row["label"])
        got = labels.get(v) or labels.get(v.lower()) or ""
        if got != exp:
            errors.append(f"{v}: label mismatch (expected {exp!r}, got {got!r})")

    # 3. Character lengths do not exceed spec length.
    for _, row in spec.iterrows():
        if row["type"] != "character":
            continue
        v   = str(row["variable"]).upper()
        cap = int(row["length"])
        if v not in df.columns:
            continue
        s = df[v].dropna().astype(str)
        if len(s) == 0:
            continue
        obs = int(s.str.len().max())
        if obs > cap:
            errors.append(f"{v}: observed length {obs} > spec length {cap}")

    return {
        "dataset": ds.upper(),
        "ok": not errors,
        "n_vars_spec": len(spec_vars),
        "n_vars_xpt":  len(xpt_vars),
        "n_rows": int(len(df)),
        "errors": errors,
    }


@click.command()
@click.option("--xpt-dir",  type=click.Path(exists=True, path_type=Path),
              default=Path("data/xpt"), show_default=True)
@click.option("--meta-dir", type=click.Path(exists=True, path_type=Path),
              default=Path("metadata"), show_default=True)
@click.option("--out", type=click.Path(path_type=Path),
              default=Path("outputs/validation/xpt_metadata_check.json"),
              show_default=True)
def main(xpt_dir: Path, meta_dir: Path, out: Path) -> None:
    out.parent.mkdir(parents=True, exist_ok=True)
    results = [_check_one(d, xpt_dir, meta_dir) for d in DATASETS]
    report = {
        "all_ok": all(r["ok"] for r in results),
        "n_datasets": len(results),
        "n_failed": sum(1 for r in results if not r["ok"]),
        "results": results,
    }
    out.write_text(json.dumps(report, indent=2))

    for r in results:
        status = "OK" if r["ok"] else "FAIL"
        click.echo(f"{status} {r['dataset']:9s}  rows={r['n_rows']:>6d}  "
                   f"vars={r['n_vars_xpt']}  errors={len(r['errors'])}")
    if report["all_ok"]:
        click.echo(f"\nAll datasets pass. Report: {out}")
    else:
        click.echo(f"\n{report['n_failed']} dataset(s) failed. See {out}",
                   err=True)
        sys.exit(1)


if __name__ == "__main__":
    main()
