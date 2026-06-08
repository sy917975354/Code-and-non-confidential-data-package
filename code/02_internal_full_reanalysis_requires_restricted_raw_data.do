version 17
clear all
set more off
set linesize 255

global out "outputs/nature_reanalysis"
cap mkdir "outputs"
cap mkdir "$out"
cap log close
log using "$out/reanalysis_nature_structure.log", replace text

display "Nature-structure reanalysis started: " c(current_date) " " c(current_time)

cap which reghdfe
if _rc {
    display as error "reghdfe is not installed. Install reghdfe/ftools before running this script."
    exit 111
}

program define make_rain5
    args src dst
    cap drop `dst'
    gen byte `dst' = .
    replace `dst' = 0 if `src' == 0
    replace `dst' = 1 if `src' > 0   & `src' <= 10  & !missing(`src')
    replace `dst' = 2 if `src' > 10  & `src' <= 25  & !missing(`src')
    replace `dst' = 3 if `src' > 25  & `src' <= 50  & !missing(`src')
    replace `dst' = 4 if `src' > 50  & `src' <= 100 & !missing(`src')
    replace `dst' = 5 if `src' > 100 & !missing(`src')
    label define rain5_lbl 0 "0 mm" 1 "(0,10] mm" 2 "(10,25] mm" 3 "(25,50] mm" 4 "(50,100] mm" 5 ">100 mm", replace
    label values `dst' rain5_lbl
end

program define prep_base
    cap confirm variable lny
    if _rc {
        gen double lny = log(交易金额) if 交易金额 > 0
    }
    cap confirm variable temp
    if _rc {
        rename 平均气温 temp
    }
    cap confirm variable busarea
    if _rc {
        encode 商圈, gen(busarea)
    }
    cap confirm variable city
    if _rc {
        encode 交易城市, gen(city)
    }
    cap confirm variable county
    if _rc {
        encode 交易区县, gen(county)
    }
    cap confirm variable pm25_24h
    if !_rc {
        global pmvar "pm25_24h"
    }
    else {
        global pmvar "pm25_24"
    }
    global controls "c.temp##c.temp ${pmvar} 最大风速 相对湿度"
    global absorb_main "i.Holiday i.DOW i.Epidemic i.交易日期 i.busid_id#i.year#i.month"
end

program define post_lc
    syntax anything(name=expr), HANDLE(name) MODULE(string) MODEL(string) TERM(string)
    cap quietly lincom `expr'
    if _rc {
        post `handle' ("`module'") ("`model'") ("`term'") (.) (.) (.) (.) (.) (.) (.)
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
        post `handle' ("`module'") ("`model'") ("`term'") (`b') (`se') (`lb') (`ub') (`pct') (`pct_lb') (`pct_ub')
    }
end

postfile MAIN str32 module str40 model str80 term double beta se lb ub pct pct_lb pct_ub using "$out/main_coefficients.dta", replace
postfile DYN str32 module str40 model str80 term double beta se lb ub pct pct_lb pct_ub using "$out/dynamic_coefficients.dta", replace
postfile REC byte rain_bin str20 rain_label double beta0 pct0 beta_cum4 pct_cum4 beta_cum7 pct_cum7 recovery_share irrecoverable_pct using "$out/recovery_metrics.dta", replace

* ---------------------------------------------------------------------------
* 1. Exposure-response threshold: from rainfall effect to resilience threshold
* ---------------------------------------------------------------------------
display "MODULE 1: baseline rainfall threshold"
use "data/dta/df.dta", clear
prep_base
make_rain5 pre rain5

reghdfe lny ib0.rain5 ${controls}, absorb(${absorb_main}) vce(cluster busid_id)
estimates save "$out/model_01_threshold", replace
forvalues k = 1/5 {
    local lab : label rain5_lbl `k'
    post_lc `k'.rain5, handle(MAIN) module("threshold") model("business_district") term("`lab'")
}

* City aggregate model: checks whether losses survive spatial substitution.
preserve
collapse (sum) 交易金额 交易笔数 (mean) pre temp ${pmvar} 最大风速 相对湿度, by(交易城市 交易日期 Holiday DOW Epidemic year month)
gen double lny = log(交易金额) if 交易金额 > 0
encode 交易城市, gen(city_agg)
make_rain5 pre rain5
reghdfe lny ib0.rain5 c.temp##c.temp ${pmvar} 最大风速 相对湿度, absorb(i.Holiday i.DOW i.Epidemic i.交易日期 i.city_agg#i.year#i.month) vce(cluster city_agg)
estimates save "$out/model_01b_city_aggregate", replace
forvalues k = 1/5 {
    local lab : label rain5_lbl `k'
    post_lc `k'.rain5, handle(MAIN) module("spatial_substitution") model("city_aggregate") term("`lab'")
}
restore

* ---------------------------------------------------------------------------
* 2. Dynamic recovery: delayed consumption versus irrecoverable losses
* ---------------------------------------------------------------------------
display "MODULE 2: lagged recovery and irrecoverable loss"
use "data/dta/df_lag_new.dta", clear
prep_base
bysort busid_id (交易日期): gen long busid_trend = _n
make_rain5 pre rain5_0
local lag_terms "ib0.rain5_0"
forvalues l = 1/7 {
    make_rain5 pre_`l' rain5_`l'
    local lag_terms "`lag_terms' ib0.rain5_`l'"
}

reghdfe lny `lag_terms' ${controls} busid_trend, absorb(${absorb_main}) vce(cluster busid_id)
estimates save "$out/model_02_dynamic_lag7", replace

forvalues k = 1/5 {
    local lab : label rain5_lbl `k'
    forvalues l = 0/7 {
        post_lc `k'.rain5_`l', handle(DYN) module("daily_lag") model("lag7") term("`lab'_lag`l'")
    }
    local expr4 "`k'.rain5_0"
    local expr7 "`k'.rain5_0"
    forvalues l = 1/4 {
        local expr4 "`expr4' + `k'.rain5_`l'"
    }
    forvalues l = 1/7 {
        local expr7 "`expr7' + `k'.rain5_`l'"
    }
    post_lc `expr4', handle(DYN) module("cumulative") model("cum0_4") term("`lab'_cum0_4")
    post_lc `expr7', handle(DYN) module("cumulative") model("cum0_7") term("`lab'_cum0_7")

    quietly lincom `k'.rain5_0
    local b0 = r(estimate)
    local pct0 = 100 * (exp(`b0') - 1)
    quietly lincom `expr4'
    local b4 = r(estimate)
    local pct4 = 100 * (exp(`b4') - 1)
    quietly lincom `expr7'
    local b7 = r(estimate)
    local pct7 = 100 * (exp(`b7') - 1)
    local same_loss = cond(`pct0' < 0, -`pct0', 0)
    local net_loss  = cond(`pct4' < 0, -`pct4', 0)
    local recovery = .
    if `same_loss' > 0 {
        local recovery = (`same_loss' - `net_loss') / `same_loss'
    }
    local irrecoverable = cond(`pct4' < 0, `pct4', 0)
    post REC (`k') ("`lab'") (`b0') (`pct0') (`b4') (`pct4') (`b7') (`pct7') (`recovery') (`irrecoverable')
}

* ---------------------------------------------------------------------------
* 3. Adaptation: historical rainfall as a continuous moderator
* ---------------------------------------------------------------------------
display "MODULE 3: historical adaptation"
egen city_tag = tag(city)
summarize his_pre if city_tag, detail
local his_med = r(p50)
summarize his_pre if city_tag
gen double his_z = (his_pre - r(mean)) / r(sd)
gen byte his_high = his_pre >= `his_med' if !missing(his_pre)

reghdfe lny ib0.rain5_0##c.his_z ${controls} busid_trend, absorb(${absorb_main}) vce(cluster busid_id)
estimates save "$out/model_03_historical_adaptation", replace
forvalues k = 1/5 {
    local lab : label rain5_lbl `k'
    post_lc `k'.rain5_0#c.his_z, handle(MAIN) module("adaptation") model("interaction_slope") term("`lab'_x_historical_rainfall_z")
    post_lc `k'.rain5_0 + (-1)*`k'.rain5_0#c.his_z, handle(MAIN) module("adaptation") model("low_historical_rainfall_z=-1") term("`lab'")
    post_lc `k'.rain5_0, handle(MAIN) module("adaptation") model("mean_historical_rainfall_z=0") term("`lab'")
    post_lc `k'.rain5_0 + `k'.rain5_0#c.his_z, handle(MAIN) module("adaptation") model("high_historical_rainfall_z=1") term("`lab'")
}

* Dynamic response estimated separately by historical-rainfall group. This is
* kept as exploratory because group splits can lose tail-event precision.
forvalues g = 0/1 {
    preserve
    keep if his_high == `g'
    reghdfe lny `lag_terms' ${controls} busid_trend, absorb(${absorb_main}) vce(cluster busid_id)
    estimates save "$out/model_03b_dynamic_hisgroup_`g'", replace
    forvalues k = 1/5 {
        local lab : label rain5_lbl `k'
        local expr4 "`k'.rain5_0"
        forvalues l = 1/4 {
            local expr4 "`expr4' + `k'.rain5_`l'"
        }
        post_lc `expr4', handle(DYN) module("adaptation_dynamic") model("his_high_`g'_cum0_4") term("`lab'")
    }
    restore
}

* ---------------------------------------------------------------------------
* 4. Mechanisms: infrastructure, surface, age structure and wealth
* ---------------------------------------------------------------------------
display "MODULE 4: mechanisms"
use "data/dta/dta_busid_baselineConsumption.dta", clear
prep_base
make_rain5 pre rain5_0

local mech_vars "his_pre log_road road_length tub_density impervious_ratio oldRatio per_capital Nearby_Bus_Stops sub_point"
foreach z of local mech_vars {
    cap confirm variable `z'
    if !_rc {
        cap drop z_`z'
        quietly summarize `z' if !missing(`z')
        if r(N) > 0 & r(sd) > 0 {
            gen double z_`z' = (`z' - r(mean)) / r(sd)
            reghdfe lny ib0.rain5_0##c.z_`z' ${controls}, absorb(${absorb_main}) vce(cluster busid_id)
            estimates save "$out/model_04_mechanism_`z'", replace
            post_lc 5.rain5_0#c.z_`z', handle(MAIN) module("mechanism") model("interaction_slope") term(">100mm_x_`z'_z")
            post_lc 5.rain5_0 + (-1)*5.rain5_0#c.z_`z', handle(MAIN) module("mechanism") model("`z'_z=-1") term(">100 mm")
            post_lc 5.rain5_0 + 5.rain5_0#c.z_`z', handle(MAIN) module("mechanism") model("`z'_z=1") term(">100 mm")
        }
    }
}

* Joint mechanism model. If collinearity makes some terms unstable, interpret
* the separate models above as primary mechanism evidence.
cap reghdfe lny ib0.rain5_0##c.z_his_pre ib0.rain5_0##c.z_log_road ib0.rain5_0##c.z_tub_density ib0.rain5_0##c.z_impervious_ratio ib0.rain5_0##c.z_oldRatio ib0.rain5_0##c.z_per_capital ${controls}, absorb(${absorb_main}) vce(cluster busid_id)
if !_rc {
    estimates save "$out/model_04b_mechanism_joint", replace
    foreach z in his_pre log_road tub_density impervious_ratio oldRatio per_capital {
        post_lc 5.rain5_0#c.z_`z', handle(MAIN) module("mechanism_joint") model("joint_interaction_slope") term(">100mm_x_`z'_z")
    }
}

* ---------------------------------------------------------------------------
* 5. Daytime versus nighttime rain as a mobility-disruption diagnostic
* ---------------------------------------------------------------------------
display "MODULE 5: daytime versus nighttime rainfall"
use "data/dta/df_10mm.dta", clear
prep_base
make_rain5 light_pre light5
make_rain5 night_pre night5
reghdfe lny ib0.light5 ib0.night5 ${controls}, absorb(${absorb_main}) vce(cluster busid_id)
estimates save "$out/model_05_day_night", replace
forvalues k = 1/5 {
    local lab : label rain5_lbl `k'
    post_lc `k'.light5, handle(MAIN) module("diagnostic") model("daytime_rain") term("`lab'")
    post_lc `k'.night5, handle(MAIN) module("diagnostic") model("nighttime_rain") term("`lab'")
    post_lc `k'.light5 - `k'.night5, handle(MAIN) module("diagnostic") model("day_minus_night") term("`lab'")
}

postclose MAIN
postclose DYN
postclose REC

use "$out/main_coefficients.dta", clear
export delimited using "$out/main_coefficients.csv", replace
use "$out/dynamic_coefficients.dta", clear
export delimited using "$out/dynamic_coefficients.csv", replace
use "$out/recovery_metrics.dta", clear
export delimited using "$out/recovery_metrics.csv", replace

display "Nature-structure reanalysis completed: " c(current_date) " " c(current_time)
log close
