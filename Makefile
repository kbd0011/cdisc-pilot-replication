.PHONY: all pipeline tlfs validate docs ci clean help fetch-raw

R := Rscript
PY := python3

QS_URL := https://raw.githubusercontent.com/cdisc-org/sdtm-adam-pilot-project/master/updated-pilot-submission-package/900172/m5/datasets/cdiscpilot01/tabulations/sdtm/qs.xpt

help:
	@echo "Targets:"
	@echo "  fetch-raw  Download external raw SDTM files (qs.xpt) into data/raw/"
	@echo "  pipeline   Run 00_setup → 10_define_xml in order"
	@echo "  tlfs       Run 07_tlf_tables, 08_tlf_listings, 09_tlf_figures only"
	@echo "  validate   Run Pinnacle 21 + PROC COMPARE + python validators"
	@echo "  docs       Render SAP + ADRG via Quarto"
	@echo "  all        pipeline + validate + docs"
	@echo "  clean      Remove generated outputs"

fetch-raw: data/raw/qs.xpt

data/raw/qs.xpt:
	@mkdir -p data/raw
	curl -sL -o $@ $(QS_URL)
	@echo "Downloaded $@ ($$(du -h $@ | cut -f1))"

pipeline: data/raw/qs.xpt
	$(R) R/run_all.R

tlfs:
	$(R) -e 'source("R/00_setup.R"); source("R/07_tlf_tables.R"); source("R/08_tlf_listings.R"); source("R/09_tlf_figures.R")'

validate:
	@echo "--- define.xml well-formedness check ---"
	$(PY) python/validate_define.py \
	    --define outputs/define/define.xml \
	    --out outputs/validation/define_xml_validation.json \
	    --well-formed-only
	@echo "\n--- XPT metadata roundtrip check ---"
	$(PY) python/xpt_metadata_check.py
	@if [ -f outputs/validation/pinnacle21_adam.xlsx ]; then \
	    echo "\n--- Pinnacle 21 parse ---"; \
	    $(PY) python/pinnacle21_parser.py \
	        --report outputs/validation/pinnacle21_adam.xlsx \
	        --out outputs/validation/pinnacle21_summary.json ; \
	else \
	    echo "\nNote: outputs/validation/pinnacle21_adam.xlsx not found - skipping P21 parse."; \
	    echo "      Run Pinnacle 21 Community manually (see outputs/validation/README.md)"; \
	fi

docs:
	quarto render docs/sap/sap.qmd
	quarto render docs/adrg/adrg.qmd

all: pipeline validate docs

clean:
	rm -f data/adam/*.rds data/xpt/*.xpt
	rm -f outputs/tlfs/*.pdf outputs/tlfs/*.rtf outputs/tlfs/*.png
	rm -f outputs/validation/*.log outputs/validation/*.html outputs/validation/*.json outputs/validation/*.txt
	rm -f outputs/define/define.xml outputs/define/define.html
	rm -f docs/sap/sap.pdf docs/adrg/adrg.pdf
