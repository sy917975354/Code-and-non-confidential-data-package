version 17
clear all
set more off
set linesize 255

* Reproduce the main Stata analyses when restricted consumption data are available.
* The public package does not include spending_amount or transaction_count.
* Place an approved restricted file at data/restricted_consumption.dta before running.

global root "."
global data "$root/data"
global out  "$root/results_restricted"
cap mkdir "$out"

cap log close
log using "$out/main_analysis_restricted.log", replace text

cap which reghdfe
if _rc {
    display as error "reghdfe is required. Install with: ssc install reghdfe, replace"
    exit 111
}

cap confirm file "$data/restricted_consumption.dta"
if _rc {
    display as error "Restricted consumption file not found: $data/restricted_consumption.dta"
    display as error "See data/restricted_consumption_template.dta and documentation/RESTRICTED_DATA_SCHEMA.md."
    exit 601
}

program define post_lc
    syntax anything(name=expr), HANDLE(name) MODULE(string) MODEL(string) TERM(string)
    cap quietly lincom `expr'
    if _rc {
        post `handle' ("`module'") ("`model'") ("`term'") (.) (.) (.) (.) (.) (.) (.) (.) (.)
    }
    else {
        local b  = r(estimate)
        local se = r(se)
        local df = r(df)
        if missing(`df') {
            local crit = invnormal(0.975)
        }
        else {
            local crit = invttail(`df', 0.025)
        }
        local lb = `b' - `crit' * `se'
        local ub = `b' + `crit' * `se'
        local pct    = 100 * (exp(`b')  - 1)
        local pct_lb = 100 * (exp(`lb') - 1)
        local pct_ub = 100 * (exp(`ub') - 1)
        post `handle' ("`module'") ("`model'") ("`term'") (`b') (`se') (`lb') (`ub') (`pct') (`pct_lb') (`pct_ub') (e(N)) (e(N_clust))
    }
end

program define add_outcome
    merge 1:1 bd_id date using "$data/restricted_consumption.dta", keep(match) nogen
    cap confirm variable spending_amount
    if _rc {
        display as error "Restricted file must contain spending_amount."
        exit 111
    }
    gen double ln_spending = ln(spending_amount) if spending_amount > 0
end

label define rain5_lbl 0 "0 mm" 1 "(0,10] mm" 2 "(10,25] mm" 3 "(25,50] mm" 4 "(50,100] mm" 5 ">100 mm", replace

postfile MAIN str32 module str48 model str80 term double beta se lb ub pct pct_lb pct_ub N clusters using "$out/main_coefficients.dta", replace
postfile DYN str32 module str48 model str80 term double beta se lb ub pct pct_lb pct_ub N clusters using "$out/dynamic_coefficients.dta", replace

* ---------------------------------------------------------------------------
* 1. Baseline business-district exposure-response.
* ---------------------------------------------------------------------------
use "$data/shareable_panel_covariates.dta", clear
add_outcome
label values rain_bin0 rain5_lbl
reghdfe ln_spending ib0.rain_bin0 c.temp_c##c.temp_c pm25_24h max_wind relative_humidity, ///
    absorb(i.holiday i.dow i.epidemic i.date i.bd_id#i.year#i.month) vce(cluster bd_id)
estimates save "$out/model_01_threshold", replace
forvalues k = 1/5 {
    local lab : label rain5_lbl `k'
    post_lc `k'.rain_bin0, handle(MAIN) module("threshold") model("business_district") term("`lab'")
}

* ---------------------------------------------------------------------------
* 2. City-aggregate validation.
* ---------------------------------------------------------------------------
preserve
collapse (sum) spending_amount (mean) precipitation_mm temp_c pm25_24h max_wind relative_humidity, ///
    by(city_id date year month dow holiday epidemic)
gen double ln_spending = ln(spending_amount) if spending_amount > 0
gen byte rain_bin0 = .
replace rain_bin0 = 0 if precipitation_mm == 0
replace rain_bin0 = 1 if precipitation_mm > 0 & precipitation_mm <= 10 & !missing(precipitation_mm)
replace rain_bin0 = 2 if precipitation_mm > 10 & precipitation_mm <= 25 & !missing(precipitation_mm)
replace rain_bin0 = 3 if precipitation_mm > 25 & precipitation_mm <= 50 & !missing(precipitation_mm)
replace rain_bin0 = 4 if precipitation_mm > 50 & precipitation_mm <= 100 & !missing(precipitation_mm)
replace rain_bin0 = 5 if precipitation_mm > 100 & !missing(precipitation_mm)
label values rain_bin0 rain5_lbl
reghdfe ln_spending ib0.rain_bin0 c.temp_c##c.temp_c pm25_24h max_wind relative_humidity, ///
    absorb(i.holiday i.dow i.epidemic i.date i.city_id#i.year#i.month) vce(cluster city_id)
estimates save "$out/model_01b_city_aggregate", replace
forvalues k = 1/5 {
    local lab : label rain5_lbl `k'
    post_lc `k'.rain_bin0, handle(MAIN) module("spatial_substitution") model("city_aggregate") term("`lab'")
}
restore

* ---------------------------------------------------------------------------
* 3. Distributed lag and recovery.
* ---------------------------------------------------------------------------
label values rain_bin_lag1 rain5_lbl
label values rain_bin_lag2 rain5_lbl
label values rain_bin_lag3 rain5_lbl
label values rain_bin_lag4 rain5_lbl
label values rain_bin_lag5 rain5_lbl
label values rain_bin_lag6 rain5_lbl
label values rain_bin_lag7 rain5_lbl

local lag_terms "ib0.rain_bin0"
forvalues l = 1/7 {
    local lag_terms "`lag_terms' ib0.rain_bin_lag`l'"
}
reghdfe ln_spending `lag_terms' c.temp_c##c.temp_c pm25_24h max_wind relative_humidity, ///
    absorb(i.holiday i.dow i.epidemic i.date i.bd_id#i.year#i.month) vce(cluster bd_id)
estimates save "$out/model_02_dynamic_lag7", replace
forvalues k = 1/5 {
    local lab : label rain5_lbl `k'
    post_lc `k'.rain_bin0, handle(DYN) module("daily_lag") model("lag7") term("`lab'_lag0")
    forvalues l = 1/7 {
        post_lc `k'.rain_bin_lag`l', handle(DYN) module("daily_lag") model("lag7") term("`lab'_lag`l'")
    }
    local expr4 "`k'.rain_bin0"
    local expr7 "`k'.rain_bin0"
    forvalues l = 1/4 {
        local expr4 "`expr4' + `k'.rain_bin_lag`l'"
    }
    forvalues l = 1/7 {
        local expr7 "`expr7' + `k'.rain_bin_lag`l'"
    }
    post_lc `expr4', handle(DYN) module("cumulative") model("cum0_4") term("`lab'_cum0_4")
    post_lc `expr7', handle(DYN) module("cumulative") model("cum0_7") term("`lab'_cum0_7")
}

* ---------------------------------------------------------------------------
* 4. Historical rainfall adaptation.
* ---------------------------------------------------------------------------
egen city_tag = tag(city_id)
summarize his_pre if city_tag
gen double his_z = (his_pre - r(mean)) / r(sd)

reghdfe ln_spending ib0.rain_bin0##c.his_z c.temp_c##c.temp_c pm25_24h max_wind relative_humidity, ///
    absorb(i.holiday i.dow i.epidemic i.date i.bd_id#i.year#i.month) vce(cluster bd_id)
estimates save "$out/model_03_historical_adaptation", replace
forvalues k = 1/5 {
    local lab : label rain5_lbl `k'
    post_lc `k'.rain_bin0#c.his_z, handle(MAIN) module("adaptation") model("interaction_slope") term("`lab'_x_historical_rainfall_z")
    post_lc `k'.rain_bin0 + (-1)*`k'.rain_bin0#c.his_z, handle(MAIN) module("adaptation") model("low_historical_rainfall_z=-1") term("`lab'")
    post_lc `k'.rain_bin0, handle(MAIN) module("adaptation") model("mean_historical_rainfall_z=0") term("`lab'")
    post_lc `k'.rain_bin0 + `k'.rain_bin0#c.his_z, handle(MAIN) module("adaptation") model("high_historical_rainfall_z=1") term("`lab'")
}

* ---------------------------------------------------------------------------
* 5. Mechanism models.
* ---------------------------------------------------------------------------
merge m:1 bd_id using "$data/shareable_business_district_attributes.dta", keep(match) nogen
local mech_vars "his_pre log_road road_length tub_density impervious_ratio older_population_share per_capita_gdp nearby_bus_stops sub_point"
foreach z of local mech_vars {
    cap drop z_`z'
    quietly summarize `z' if !missing(`z')
    if r(N) > 0 & r(sd) > 0 {
        gen double z_`z' = (`z' - r(mean)) / r(sd)
        reghdfe ln_spending ib0.rain_bin0##c.z_`z' c.temp_c##c.temp_c pm25_24h max_wind relative_humidity, ///
            absorb(i.holiday i.dow i.epidemic i.date i.bd_id#i.year#i.month) vce(cluster bd_id)
        estimates save "$out/model_04_mechanism_`z'", replace
        post_lc 5.rain_bin0#c.z_`z', handle(MAIN) module("mechanism") model("interaction_slope") term(">100mm_x_`z'_z")
    }
}

* ---------------------------------------------------------------------------
* 6. Daytime versus nighttime rainfall diagnostic.
* ---------------------------------------------------------------------------
label values daytime_rain_bin rain5_lbl
label values nighttime_rain_bin rain5_lbl
reghdfe ln_spending ib0.daytime_rain_bin ib0.nighttime_rain_bin ///
    c.temp_c##c.temp_c pm25_24h max_wind relative_humidity, ///
    absorb(i.holiday i.dow i.epidemic i.date i.bd_id#i.year#i.month) vce(cluster bd_id)
estimates save "$out/model_05_day_night", replace
forvalues k = 1/5 {
    local lab : label rain5_lbl `k'
    post_lc `k'.daytime_rain_bin, handle(MAIN) module("diagnostic") model("daytime_rain") term("`lab'")
    post_lc `k'.nighttime_rain_bin, handle(MAIN) module("diagnostic") model("nighttime_rain") term("`lab'")
    post_lc `k'.daytime_rain_bin - `k'.nighttime_rain_bin, handle(MAIN) module("diagnostic") model("day_minus_night") term("`lab'")
}

postclose MAIN
postclose DYN

use "$out/main_coefficients.dta", clear
export delimited using "$out/main_coefficients.csv", replace
use "$out/dynamic_coefficients.dta", clear
export delimited using "$out/dynamic_coefficients.csv", replace

display "Restricted main analysis completed: " c(current_date) " " c(current_time)
log close
