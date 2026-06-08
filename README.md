# Code and non-confidential data package

This folder contains the main non-confidential data files and Stata code for the manuscript on precipitation and business-district consumption.

## Important confidentiality note

Daily business-district spending amounts, transaction counts, raw business-district names and raw transaction-location strings are restricted by the data provider and are not included in this public submission package. The public panel therefore contains weather exposure, date structure, anonymized identifiers and non-consumption covariates only.

Approved users with access to the restricted consumption data can reproduce the main Stata analyses by placing a restricted outcome file in `data/restricted_consumption.dta` or adapting the template in `data/restricted_consumption_template.dta`.

## Folder structure

- `data/`
  - `shareable_panel_covariates.dta` and `.csv`: anonymized business-district-date covariate panel without consumption variables.
  - `shareable_business_district_attributes.dta` and `.csv`: anonymized business-district attributes used in mechanism analyses.
  - `restricted_consumption_template.dta` and `.csv`: schema for the restricted outcome file.
- `code/`
  - `00_make_shareable_data.do`: creates the non-confidential data files from the full local raw data.
  - `01_main_analysis_restricted.do`: reproduces the main Stata analyses when the restricted consumption outcome file is available.
  - `02_internal_full_reanalysis_requires_restricted_raw_data.do`: archived full internal workflow; this file requires the original restricted raw data and is provided for transparency, not for public execution.
- `expected_outputs/`
  - Current coefficient/source tables from the restricted full analysis, containing no raw consumption records.
- `documentation/`
  - Codebook, restricted-data schema and data-availability language.
- `MANIFEST_SHA256.csv`: SHA-256 checksums and byte sizes for all files in this package.

## Software

Analyses were run with Stata 17 or later and require `reghdfe` and its dependencies.

```stata
ssc install reghdfe, replace
ssc install ftools, replace
```

## Reproduction workflow

1. Keep the folder structure unchanged.
2. If you are an approved user, place the restricted consumption file at `data/restricted_consumption.dta`. It must contain `bd_id`, `date`, `spending_amount` and optionally `transaction_count`.
3. Run:

```stata
do code/01_main_analysis_restricted.do
```

Outputs will be written to `results_restricted/`.
