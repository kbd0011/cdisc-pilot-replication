"""Parse a Pinnacle 21 Community validation report into a structured JSON
summary suitable for README badges and CI artifacts.

Pinnacle 21 Community emits two artifact types on disk after a validation
run: an .xlsx report and a .pdf summary. This script reads the .xlsx, counts
issues by severity and by rule, and emits JSON + a one-line badge string.

Usage:
    python python/pinnacle21_parser.py \\
        --report outputs/validation/pinnacle21_adam.xlsx \\
        --out    outputs/validation/pinnacle21_summary.json

The P21 .xlsx normally has at least these sheets: Issue Summary, Issue Details,
Datasets. Column names are stable across recent P21 versions.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import click
import pandas as pd


def _badge_color(n_errors: int, n_warnings: int) -> str:
    if n_errors == 0 and n_warnings == 0:
        return "brightgreen"
    if n_errors == 0:
        return "yellow"
    return "red"


def _parse(report_path: Path) -> dict:
    book = pd.read_excel(report_path, sheet_name=None)

    # Try the most common sheet names Pinnacle 21 uses.
    detail_sheet = next(
        (s for s in book if s.lower() in (
            "issue details", "issuedetails", "details", "validation results"
        )),
        None,
    )
    if detail_sheet is None:
        # Best-effort: take the largest sheet
        detail_sheet = max(book, key=lambda s: len(book[s]))

    df = book[detail_sheet]

    # Normalize columns: P21 has "Severity" or "Type" depending on rule set.
    cols = {c.lower(): c for c in df.columns}
    sev_col = cols.get("severity") or cols.get("type") or cols.get("issue type")
    rule_col = cols.get("rule id") or cols.get("ruleid") or cols.get("rule")
    msg_col = cols.get("message") or cols.get("description")
    ds_col  = cols.get("dataset") or cols.get("domain")

    severity = df[sev_col].astype(str).str.lower() if sev_col else pd.Series(dtype=str)
    n_errors   = int((severity == "error").sum())
    n_warnings = int((severity == "warning").sum())
    n_notes    = int((severity == "note").sum())
    n_total    = int(len(df))

    by_rule = (
        df.groupby([rule_col, sev_col]).size().reset_index(name="n").to_dict("records")
        if rule_col and sev_col else []
    )
    by_dataset = (
        df.groupby([ds_col, sev_col]).size().reset_index(name="n").to_dict("records")
        if ds_col and sev_col else []
    )

    return {
        "source_file": str(report_path),
        "sheet_used": detail_sheet,
        "n_total_issues": n_total,
        "n_errors": n_errors,
        "n_warnings": n_warnings,
        "n_notes": n_notes,
        "by_rule": by_rule,
        "by_dataset": by_dataset,
        "badge": {
            "label": "Pinnacle 21",
            "message": (f"{n_errors} errors, {n_warnings} warnings"
                        if n_errors + n_warnings > 0 else "0 issues"),
            "color": _badge_color(n_errors, n_warnings),
            "schemaVersion": 1,
        },
    }


@click.command()
@click.option("--report", type=click.Path(exists=True, path_type=Path),
              required=True, help="Pinnacle 21 Community .xlsx report")
@click.option("--out", type=click.Path(path_type=Path),
              default=Path("outputs/validation/pinnacle21_summary.json"),
              show_default=True)
def main(report: Path, out: Path) -> None:
    out.parent.mkdir(parents=True, exist_ok=True)
    summary = _parse(report)
    out.write_text(json.dumps(summary, indent=2, default=str))

    e = summary["n_errors"]
    w = summary["n_warnings"]
    n = summary["n_notes"]
    click.echo(f"P21: errors={e}, warnings={w}, notes={n}")
    click.echo(f"  badge: {summary['badge']['message']} ({summary['badge']['color']})")
    click.echo(f"  full summary: {out}")
    if e > 0:
        sys.exit(1)


if __name__ == "__main__":
    main()
