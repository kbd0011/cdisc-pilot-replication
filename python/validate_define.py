"""Validate a Define-XML file against the CDISC Define-XML 2.0 XSD schema.

Usage:
    python python/validate_define.py \\
        --define outputs/define/define.xml \\
        --xsd    outputs/define/stylesheet/define2-0-0.xsd \\
        --out    outputs/validation/define_xml_validation.json

Exit code 0 if valid, 1 if not. Writes a JSON report with the full error list.

The XSD must be downloaded separately from CDISC (https://www.cdisc.org -
free account). It is NOT shipped with this repo. Place at:
    outputs/define/stylesheet/define2-0-0.xsd

If no XSD is available, pass `--well-formed-only` to validate XML
well-formedness only (no schema check).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import click
from lxml import etree


@click.command()
@click.option("--define", type=click.Path(exists=True, path_type=Path),
              required=True, help="Path to define.xml")
@click.option("--xsd", type=click.Path(path_type=Path), default=None,
              help="Path to Define-XML 2.0 XSD (define2-0-0.xsd)")
@click.option("--out", type=click.Path(path_type=Path), required=True,
              help="Output JSON report path")
@click.option("--well-formed-only", is_flag=True,
              help="Skip XSD validation; only check XML well-formedness")
def main(define: Path, xsd: Path | None, out: Path, well_formed_only: bool) -> None:
    out.parent.mkdir(parents=True, exist_ok=True)

    # Parse the XML - this catches well-formedness errors.
    try:
        doc = etree.parse(str(define))
    except etree.XMLSyntaxError as e:
        report = {
            "valid": False,
            "phase": "well-formed",
            "errors": [{"line": e.lineno, "message": str(e)}],
            "n_errors": 1,
        }
        out.write_text(json.dumps(report, indent=2))
        click.echo(f"FAIL well-formedness: {e}", err=True)
        sys.exit(1)

    if well_formed_only or xsd is None:
        report = {
            "valid": True,
            "phase": "well-formed",
            "errors": [],
            "n_errors": 0,
            "note": "Well-formedness only - XSD not provided.",
        }
        out.write_text(json.dumps(report, indent=2))
        click.echo(f"OK well-formed (no XSD check): {define}")
        return

    # Schema validation.
    if not xsd.exists():
        click.echo(
            f"XSD not found at {xsd}. Download from https://www.cdisc.org "
            f"(free account) and place at this path, or rerun with "
            f"--well-formed-only.",
            err=True,
        )
        sys.exit(2)

    schema = etree.XMLSchema(etree.parse(str(xsd)))
    is_valid = schema.validate(doc)
    errors = [
        {"line": e.line, "column": e.column, "message": e.message}
        for e in schema.error_log
    ]
    report = {
        "valid": is_valid,
        "phase": "schema",
        "xsd": str(xsd),
        "errors": errors,
        "n_errors": len(errors),
    }
    out.write_text(json.dumps(report, indent=2))

    if is_valid:
        click.echo(f"OK schema-valid: {define}")
    else:
        click.echo(
            f"FAIL schema validation: {len(errors)} error(s). See {out}",
            err=True,
        )
        sys.exit(1)


if __name__ == "__main__":
    main()
