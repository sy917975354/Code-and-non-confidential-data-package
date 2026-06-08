# Restricted consumption data schema

The restricted outcome file is not included in this public package. To reproduce the full Stata analyses, approved users should provide a Stata file at:

`data/restricted_consumption.dta`

Required variables:

| Variable | Type | Description |
|---|---|---|
| `bd_id` | integer | Anonymized business-district identifier matching `shareable_panel_covariates.dta`. |
| `date` | Stata daily date | Calendar date matching `shareable_panel_covariates.dta`. |
| `spending_amount` | numeric | Restricted daily business-district spending amount. Must be positive for log-outcome observations. |
| `transaction_count` | numeric, optional | Restricted daily transaction count. Used only for optional robustness checks. |

The public code computes `ln_spending = ln(spending_amount)` internally and excludes non-positive spending observations from log-outcome regressions.

