/*****************************************************************************
 * compare_r_sas.sas - PROC COMPARE between R-built ADSL and SAS-built ADSL.
 *
 * Run AFTER adsl.sas. Both implementations must produce the same row/variable
 * set keyed on USUBJID. Success criterion: "NOTE: No unequal values were found."
 *
 * Inputs:
 *   &out./adsl.xpt        (from R, via R/06_export_xpt.R)
 *   &out./sas_adsl.xpt    (from this repo's sas/adsl.sas)
 *
 * Outputs:
 *   &validation./proc_compare.log   - full log (capture from ODA)
 *   &validation./proc_compare.html  - rendered comparison
 *****************************************************************************/

%let out        = ~/cdisc-pilot/xpt;
%let validation = ~/cdisc-pilot/validation;

libname rxpt xport "&out./adsl.xpt"     access=readonly;
libname sxpt xport "&out./sas_adsl.xpt" access=readonly;

proc copy in=rxpt out=work; select adsl; run;
data r_adsl; set adsl; run;

proc copy in=sxpt out=work; select adsl; run;
data s_adsl; set adsl; run;

proc datasets lib=work nolist;
  delete adsl;
quit;

/* HTML for human inspection */
ods html file="&validation./proc_compare.html" style=htmlblue;
title "PROC COMPARE: R ADSL vs SAS ADSL";

proc compare base=r_adsl compare=s_adsl
             listall printall
             method=absolute
             criterion=1e-9;
  id USUBJID;
run;

ods html close;
title;

/* Tabular summary for downstream parsing */
proc compare base=r_adsl compare=s_adsl
             out=_diffs outnoequal noprint
             method=absolute criterion=1e-9;
  id USUBJID;
run;

proc sql noprint;
  select count(*) into :n_diffs from _diffs;
quit;
%put NOTE: PROC COMPARE diff rows: &n_diffs.;

%if &n_diffs. = 0 %then %do;
  %put NOTE: R and SAS ADSL implementations are numerically equivalent.;
%end;
%else %do;
  %put WARNING: R and SAS ADSL differ on &n_diffs. cells - inspect proc_compare.html;
%end;
