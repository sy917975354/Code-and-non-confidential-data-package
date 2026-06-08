# Codebook for shared non-confidential files

## `data/shareable_panel_covariates.dta`

Unit of observation: anonymized business district by date.

| Variable | Description |
|---|---|
| `bd_id` | Anonymized business-district identifier. |
| `city_id` | Anonymized city identifier. |
| `date` | Stata daily date. |
| `date_trend` | Numeric date trend index from the analysis data. |
| `year` | Calendar year. |
| `month` | Calendar month. |
| `dow` | Day of week. |
| `holiday` | Holiday indicator/category used in the main models. |
| `epidemic` | Epidemic-period indicator/category used in the main models. |
| `precipitation_mm` | Daily precipitation in millimetres. |
| `daytime_precipitation_mm` | Daytime precipitation in millimetres. |
| `nighttime_precipitation_mm` | Nighttime precipitation in millimetres. |
| `precipitation_lag1_mm` to `precipitation_lag7_mm` | Lagged daily precipitation, 1-7 days. |
| `rain_bin0` | Current-day rainfall bin: 0, 0-10, 10-25, 25-50, 50-100, >100 mm. |
| `rain_bin_lag1` to `rain_bin_lag7` | Lagged rainfall bins. |
| `daytime_rain_bin` | Daytime rainfall bin. |
| `nighttime_rain_bin` | Nighttime rainfall bin. |
| `temp_c` | Daily mean temperature in degrees Celsius. |
| `pm25_24h` | 24-hour PM2.5 concentration. |
| `max_wind` | Maximum wind speed. |
| `relative_humidity` | Relative humidity. |
| `his_pre` | Historical rainfall exposure. |
| `historical_rain_high` | Indicator for high historical rainfall exposure based on the median. |

The file excludes spending amount, transaction count, log spending, raw business-district names, raw city names and raw county names.

## `data/shareable_business_district_attributes.dta`

Unit of observation: anonymized business district.

| Variable | Description |
|---|---|
| `bd_id` | Anonymized business-district identifier. |
| `city_id` | Anonymized city identifier. |
| `his_pre` | Historical rainfall exposure. |
| `log_road` | Log road-density measure. |
| `road_length` | Road length. |
| `tub_density` | Drainage-pipeline density. |
| `impervious_ratio` | Impervious surface ratio. |
| `older_population_share` | Older population share. |
| `per_capita_gdp` | Per-capita GDP. |
| `nearby_bus_stops` | Nearby bus-stop count. |
| `sub_point` | Subway-presence indicator. |

