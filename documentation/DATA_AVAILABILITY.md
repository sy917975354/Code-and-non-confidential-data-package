# Data Availability

The non-confidential covariate panel and code required to reproduce the exposure construction, model covariates and supplementary source tables are provided in this package. The shared files include anonymized business-district identifiers, anonymized city identifiers, dates, precipitation exposure, lagged precipitation, weather controls, historical rainfall exposure and built-environment or demographic moderators.

Daily business-district consumption amounts, transaction counts, raw business-district names and raw transaction-location strings are not publicly shared because they are subject to data-provider confidentiality restrictions. Researchers seeking to reproduce the full restricted analyses should request access to the restricted consumption outcome data from the data provider or the corresponding author under an appropriate data-use agreement. The required restricted-data schema is provided in `data/restricted_consumption_template.dta` and documented in `documentation/RESTRICTED_DATA_SCHEMA.md`.

The folder `expected_outputs/` contains coefficient-level and source-data tables generated from the full restricted analysis. These files do not contain raw consumption records.

