# Methods and new data sections: writing notes

Prepared 8 Dec 2026 for the write-up on **Thu 10 Dec**; status updated 10 Dec. Built from `docs/decisions_log.md` (German, with full reasoning), `docs/planning/thesis_outline.md` and the scripts named below. Design freeze until the write-up: new ideas go to the idea list in the outline, not into the design.

How to read each block:
- **Decision**: what we do.
- **Why**: the argument for the text.
- **Source**: what to cite. "(to check)" = not yet read closely enough to cite.
- **Code**: where it is implemented. ✅ = done, 🔨 = to build (planned script name).
- **Numbers**: values to report (fill in once the scripts have run).

Rule of thumb as in the data chapter: the main text says *what* and *why*; the *how exactly* goes to the appendix with a pointer to the code.

---

## Overview: decisions → code

| Section | Decision | Code | Status |
|---|---|---|---|
| 3.1 Outcome | Daily CI = ENTSO-E generation × Ember lifecycle factors (TUR: EPİAŞ, GBR: NESO) | `1_download/14`–`16` → `2_build/26_daily_ci.R` | ✅ 10 Dec |
| 3.1 Mapping | ENTSO-E types → Ember categories; "Other" as Ember allocates it | `2_build/26_daily_ci.R` (`map_type`, section 3) | ✅ decided 10 Dec |
| 3.2 G_i | Pre-war gas share of generation, Eurostat nrg_bal_peh, 2017–19 | `2_build/22_monthly_panel.R` §4.1, `build_country_vars()` | ✅ |
| 3.2 Cap_i | All fossil capacity dirtier than gas / total capacity, 2017–19 | `2_build/22_monthly_panel.R` §1.5, §5.1b, §5.2 (`cap_dirty_share_pre`); GBR, CHE from `1_download/18_entsoe_capacity.py` | ✅ 10 Dec |
| 3.3 E_i | RU_i × G_i, gas network solve with storage | `2_build/21_gas_network.R` (`solve_network()`, `solve_months()`) | ✅ |
| 3.4 Prices | TTF, API2, EUA daily, carry-forward, ECB USD/EUR | `2_build/24_prices.R` (`read_investing()`) | ✅ |
| 3.4 ρ | Eurostat electricity-only plants, else L&K country, else L&K mean | `2_build/23_efficiency.R` (`pick_rho()`) | ✅ |
| 3.4 MC, switch, spread | MC_f = (p_f + η_f p_EUA)/ρ_f | `2_build/25_marginal_costs.R` | ✅ |
| 3.5 Wind, solar | Daily capacity factors, C3S ADM0 | `1_download/12_era5_download.py` | ✅ downloaded |
| 3.5 Degree days | C3S definition rebuilt daily from gridded t2m + C3S pop weights | `1_download/13_era5_t2m_grid.py` → `2_build/27_weather_daily.R` | ✅ 10 Dec, check passed |
| 3.5 Hydro | Monthly IWP value on every day of the month | `2_build/27_weather_daily.R` | ✅ |
| 3.6 Daily panel | country × day, all of the above | `2_build/28_daily_panel.R` → `daily_panel.rds` | ✅ 10 Dec (joins only; K_t and samples not yet) |
| 3.6 Samples | same runs on several samples; unequal series lengths allowed; CYP kept (alternative source searched) | estimation script | ✅ decided 10 Dec |
| (mechanism) | Load and cross-border flows (demand, net imports) | `1_download/17_entsoe_load_flows.py` | ⏳ download slow (server errors) |
| 4.1 Main design | Spec A: G × Cap × crisis | estimation script | 🔨 (14–18 Dec) |
| 4.2 Trends | none + pre-test; pre-war trends + HonestDiD as robustness | estimation script | 🔨 |
| 4.3 Mechanism | L&K switch, country × year FE; binned spread | estimation script | 🔨 |
| 4.4 Part 2 | E_i × crisis beyond G × crisis, daily | estimation script | 🔨 |
| 4.5 Inference | clusters by country; wild cluster bootstrap | estimation script | 🔨 package missing |

---

## 3.4 Prices and marginal costs (new section, fully decided)

### Price series
- **Decision**: daily closing prices of the ICE Dutch TTF front-month future (EUR/MWh), the API2 CIF ARA front-month coal future MTFc1 (USD/t) and EU emission allowances (EUR/t), from investing.com, 2015–2025.
- **Why**: identical to Liebensteiner & Kimani (2026), so the mechanism step is directly comparable; TTF is the European gas benchmark and API2 the coal benchmark for north-west Europe.
- **Source**: L&K (2026), Section 3.2.
- **Code**: ✅ `2_build/24_prices.R` → `data/processed/prices_daily.rds`.
- **Checks to mention**: no duplicates; gaps only on weekends and holidays; API2 about 250 trading days per year, TTF and EUA about 257.

### Days without a price
- **Decision**: the last close is carried forward, each series separately; carried days are flagged (`*_filled`). Robustness: trading days only.
- **Why**: power is produced every day; L&K do not document their handling, but their observation count (19,363 for 6 countries, 2015–2023) shows they use all calendar days.
- **Code**: ✅ `2_build/24_prices.R`.

### Exchange rate
- **Decision**: API2 in EUR/t = USD/t ÷ ECB euro reference rate (USD per EUR) on the same day, carried forward on days without a fixing.
- **Source**: ECB reference rates (series EXR.D.USD.EUR.SP00.A), downloaded 7 Dec 2026.
- **Code**: ✅ `2_build/24_prices.R`.

### Marginal-cost formula
- **Equation**: MC_{f,i,t} = (p_{f,t} + η_f · p^{EUA}_t) / ρ_{f,i}, in EUR/MWh_el, f ∈ {gas, hard coal}.
- **Source**: L&K (2026), eq. (1).
- **Parameters**:
  - η (emission factor, tCO2/MWh_th): gas 0.2008, hard coal 0.3382 (L&K; IPCC 2006, UBA 2022).
  - Coal heating value: 6,000 kcal/kg NAR = 6.978 MWh_th/t (Argus/McCloskey API 2 methodology). p_coal = API2 EUR/t ÷ 6.978.
  - TTF used as is (EUR/MWh). **Name as a simplification**: TTF energy is on a gross calorific value basis (Regulation (EU) 2015/703, Art. 13), η and ρ on a net basis; converting would make gas about 11 % dearer. Not converted, to follow L&K.
  - Lignite is not in the formula (as L&K): it has no market price, low fuel costs and mostly runs as base load. It stays in the outcome. Note for the text: in countries with almost no hard coal (SRB, BIH, MKD, BGR, partly CZE) the switch is a signal that coal becomes cheap relative to gas rather than an exact switching point.
- **Code**: ✅ `2_build/25_marginal_costs.R` → `data/processed/mc_daily.rds` (columns `gas_dearer`, `spread`).

### Efficiencies ρ
- **Decision**: one fixed value per country and fuel, mean 2017–19:
  1. Eurostat: ρ = gross electricity (GEP_MAPE, GWh × 3.6) / fuel input (TI_EHG_MAPE_E, TJ) of main-activity electricity-only plants (no CHP). Used only if these plants produce ≥ 50 % of the fuel's electricity and ≥ 1 TWh per year.
  2. Else L&K (2026) Table A2 for the country.
  3. Else the mean of the six L&K countries.
- **Why**: electricity-only plants so that CHP heat does not distort ρ; pre-war values so the crisis dispatch (part load) is not in ρ. **Name**: the 50 % / 1 TWh thresholds are our own choice; robustness with 25 % / 75 % and the L&K mean for all countries.
- **Rejected (one sentence each)**: rebuilding Platts plant data (1–2 days for little gain); backing ρ out of Ember factors (no relation for gas, correlation −0.17).
- **Code**: ✅ `2_build/23_efficiency.R` (`pick_rho()`), check `code/checks/check_eurostat_efficiency.R`, table `output/tables/checks/efficiency.csv`.
- **Numbers**: which countries use which rule (from `efficiency.csv`); comparison with L&K Table A2 for the six overlap countries.

### Switch and spread
- gas_dearer_{i,t} = 1(MC_gas > MC_coal) (L&K eq. 2); spread_{i,t} = MC_gas − MC_coal (EUR/MWh_el).
- **Numbers**: share of days with gas_dearer = 1 per year (2022: 98 % of country-days).

---

## 3.2 Update: switching capacity Cap_i

- **Decision** (8 Dec): Cap_i = capacity of all fossil plants dirtier than gas (hard coal, lignite, oil shale, peat, oil, including peat-only and oil-only plants, plus the multi-fuel categories that can burn solid fuels) ÷ total net capacity, mean 2017–19, Eurostat nrg_inf_epc.
- **Why**: the outcome is carbon intensity, not coal generation. Every switch from gas to a dirtier fuel raises it, so oil shale (EST), peat (FIN, IRL) and oil (islands) count too. This is deliberately broader than L&K (2026, Section 3.1), who count only hard coal and lignite because their outcome is coal generation.
- **Name**: multi-fuel units that can also burn gas sit on both sides; kept, since switching inside one plant is also switching.
- **Sample**: all 35 countries (L&K select 6 by an ex-ante rule; here Cap_i is a variable whose effect is estimated, not a selection criterion).
- **Code**: ✅ `2_build/22_monthly_panel.R` §1.5 (P1000 added), §5.1b, §5.2 → `cap_dirty_share_pre`. Formula: (C0000 + P1000 + O4000 + SF_LF + SF_G3000 + SF_LF_G3000) / TOTAL. LF_G3000 (liquid + gas) not included. GBR and CHE from ENTSO-E installed capacity 2017–19 (`1_download/18_entsoe_capacity.py`, flag `cap_from_entsoe`): GBR 0.110; CHE 0 (ENTSO-E lists only hydro and nuclear).
- **Check for the text**: ENTSO-E vs Eurostat on the 31 countries with both: correlation 0.971, mean difference −0.004.
- **Numbers**: highest Cap CYP 0.84, MLT 0.81 (oil), EST 0.75, POL 0.72, CZE 0.60; cor(G, Cap) = −0.04 (old solid-fuel measure −0.39).

## 3.1 Update: ENTSO-E "Other" (evidence for decision 1, 10 Dec)

- ENTSO-E "Other" = generation the operator did not assign to a fuel. Compared with Ember per fuel, 2017–19 annual means: in most countries "Other" equals the ENTSO-E shortfall against Ember in exactly one fuel, which shows how Ember allocates it.
  - ITA: Other 55.0 TWh (21.7 %) = gas gap 55.0 TWh → gas (CHP plants).
  - SWE: 8.5 TWh (5.5 %) = bioenergy gap 8.5 → bioenergy (biomass CHP).
  - BEL, SVK, LVA, LTU, HUN, SRB: = other fossil gap → other fossil.
  - NLD: 35.5 TWh (32.9 %), spread over gas 21.3, coal 4.6, bio 4.3, other ren. 3.2, other fossil 1.6 (Ember uses CBS for NLD).
  - "Other renewable" (CZE, SVK, HUN, HRV) = other renewables gap exactly.
- **Decision (10 Dec)**: follow Ember's implied allocation per country: ITA → gas, SWE → bioenergy, NLD split by its positive 2017–19 gaps in gas, coal, bioenergy, other fossil and other renewables (gas 0.61, hard coal 0.13, bio 0.12, other ren. 0.09, other fossil 0.05; solar/wind gaps excluded, they are small plants ENTSO-E does not record), rest → other fossil. Source: Ember data themselves + methodology.
- **Effect on the monthly validation** (mean CI difference to Ember): SWE +22 → −0.1, ITA +46 → +17 (cor 0.925 → 0.998), NLD +154 → +71 g/kWh (rest: ENTSO-E covers only 91 % of Dutch generation). MKD (+74) and AUT (+15) unchanged, so not caused by "Other"; cause open, to name.

## 3.5 Update: daily weather

- **Built 10 Dec** (`2_build/27_weather_daily.R` → `weather_daily.rds`, 36 countries, 2015–2024). Weight per grid cell = C3S mask (area share of the cell in the country) × C3S population weight, normalised per country.
- **Check passed**: daily HDD/CDD summed to months vs the monthly C3S series: correlation 1.000 in all 36 countries, mean difference < 0.1 degree days (`output/tables/checks/hdd_cdd_daily_vs_c3s.csv`). So the rebuild reproduces C3S's own aggregation; one sentence in the text, table in the appendix.

- **Wind and solar**: daily onshore wind (6 MW turbine, 135 m hub height, as the monthly data) and solar PV capacity factors, C3S `sis-energy-global-reanalysis`, country level. ✅ downloaded 8 Dec (Jan 2010 – Oct 2026).
- **Degree days**: C3S publishes HDD/CDD only monthly. Rebuilt daily with the C3S definition: HDD = 18 − T if T < 15 °C, else 0; CDD = T − 21 if T ≥ 24 °C, else 0; T = daily mean 2 m temperature per grid cell; population-weighted to countries with the C3S weights and mask.
  - Source: C3S Product User Guide, "Electricity and Energy Demand Models", section 2.1 (https://confluence.ecmwf.int/x/rGYEJQ).
  - Temperature: ERA5 daily statistics (`derived-era5-single-levels-daily-statistics`), 0.25°, UTC days, because the C3S dataset's gridded temperature is hourly and global only.
  - Why not the country temperature directly: it is an area mean, and degree days of a mean are not the mean of degree days.
  - Check: daily values summed to months vs the monthly C3S HDD/CDD.
  - Code: ✅ `1_download/13_era5_t2m_grid.py` (running) → 🔨 R step.
- **Hydro**: the monthly capacity-weighted precipitation (IWP, n-month accumulation) is assigned to each day. Why: C3S does not publish it daily on purpose ("disaggregating n-month accumulations to a daily scale would be artificial", Hydropower Conversion Models, https://confluence.ecmwf.int/x/3WYEJQ); hydro output depends on rain over past months.

---

## 4. Empirical strategy

### 4.1 Main design: gas dependence, switching capacity and the 2022 crisis

- **Equation** (spec A, decided 8 Dec):

  CI_{it} = α_t + γ_{i,m(t)} + β1 G̃_i K_t + β2 C̃ap_i K_t + **β3 G̃_i C̃ap_i K_t** + W_{it}'δ + ε_{it}

  - i = country (35), t = day (2015–2024).
  - α_t: day fixed effects. They absorb everything common to all countries on a day: fuel and carbon prices, the crisis itself, EU-wide demand. The price shock is therefore not estimated; only differences between countries are.
  - γ_{i,m(t)}: country × calendar-month fixed effects (level and seasonality per country).
  - G̃, C̃ap: centred at the sample mean, so β1 is the effect of gas dependence at average Cap.
  - K_t: crisis indicator; event-study version with period dummies relative to the reference period.
  - W_{it}: daily weather (HDD, CDD, wind, solar, IWP).
- **Reading**: the crisis effect of one unit of G is β1 + β3 · Cap_i. β3 = the switching channel: gas dependence raises CI more where dirtier capacity exists. β1 = the effect of gas dependence without switching capacity (imports, demand, other fuels).
- **Contribution vs L&K**: L&K assume (footnote 2) that systems without a coal-gas margin react less and drop them; here this is estimated across all 35 countries.
- **Robustness (spec C)**: binary "switching country" = G and Cap above the median, × K_t; thresholds varied. Spec B (G × K and Cap × K without interaction) as an intermediate column.
- **Reference period**: Mar 2017 – Feb 2020 (decided 3 Dec; Mar 2019 – Feb 2020 as robustness, it was an outlier year).
- ⚠️ **To confirm before writing**: the crisis periods. The exploratory test (3 Dec) used: COVID Mar 2020 – Jun 2021, anticipation Jul 2021 – Feb 2022, acute Mar 2022 – Feb 2023, adjustment Mar 2023 – Dec 2024. Not formally decided yet.
- **Identification assumption**: without the crisis, CI in countries with different G × Cap would have moved in parallel (conditional on FE and weather). With a continuous treatment, comparing different doses needs a stronger version of parallel trends. Source (to check): Callaway, Goodman-Bacon & Sant'Anna, "Difference-in-Differences with a Continuous Treatment".
- **Threats to name**: country-specific shocks in 2022 (French nuclear outages, drought and low hydro; handling still open, e.g. leave-one-out); gas price caps in ESP, PRT, GRC (robustness without them, as L&K exclude them); few countries high in both G and Cap (about 6–7) → precision.
- **Mt CO2e**: extra emissions 2022–23 = estimated CI effect × generation (decided 7 Dec; no separate emissions variable).

### 4.2 Pre-trends and trend handling (decided 8 Dec)

- **Main**: event study without trends, with a joint F-test on the pre-periods.
- **Why name the risk**: coal countries were already decarbonising faster before 2022 (convergence; data review 26 Nov, test 3 Dec). If high-Cap countries were on a falling path, a coal comeback is masked and the effect underestimated. Pre-tests have low power (Roth 2022, "Pretest with Caution").
- **Robustness**: (i) country-specific linear trends estimated only on Jan 2015 – Feb 2020 and extrapolated (each country against its own pre-war path; picks up your earlier idea, formerly `Idee..txt`); (ii) HonestDiD sensitivity bounds (Rambachan & Roth 2023).
- **Rule fixed in advance**: if the pre-test clearly fails, the trend version becomes the main specification.
- **Rejected**: country trends estimated on the full sample (they absorb part of a dynamic treatment effect).

### 4.3 Mechanism: short-run switching within years

- **Equation**: Y_{it} = μ_{i,y(t)} + λ_{m(t)} + ω_{dow(t)} + θ · D_{it} (× G_i, Cap_i) + W_{it}'δ + ε_{it}
  - μ_{i,y}: country × year FE; λ: calendar month; ω: day of week (as L&K).
  - D_{it}: the switch 1(MC_gas > MC_coal), country-specific through ρ_i.
- **Why both designs (option 3, decided 7 Dec)**: with country × year FE alone, 2022 drops out (switch = 1 on 98 % of 2022 country-days), but the research question is about 2022. So: the main design for the level effect of 2022, the mechanism design for the short-run switching.
- **Price variable** (decided 8 Dec): binary switch as base (comparable to L&K); extension: spread in quantile bins, which shows the threshold and the saturation in 2022 (once all switchable capacity runs, a higher spread adds nothing; cf. the capacity limit on abatement in Abrell, Kosch & Rausch 2022).
- **Outcomes** (decided 7 Dec): (a) exact decomposition CI_it = Σ_f EF_if · s_ift, same regression with each source group's EF · share as outcome, so the coefficients add up to the CI effect (coal, gas, oil and other fossil, nuclear, hydro, wind + solar, bioenergy and other); (b) volumes per source group in % of mean daily pre-war generation (shows demand and imports); (c) log coal generation (L&K comparison).

### 4.4 Part 2: Russian dependence beyond the price shock

- **Equation**: main design plus β4 · Ẽ_i · K_t.
- **Reading**: since E_i = RU_i × G_i and G_i × K_t is already in the model, β4 measures only the Russian part: two countries with the same gas dependence but different Russian shares.
- **Frequency** (decided 8 Dec): daily, because medium-run adjustment (storage, rerouting, LNG) can hide short-run reactions in monthly data; the monthly version is kept to compare short and medium run.
- **Exploratory monthly result (3 Dec)**: no CI effect; the gas share falls (−2.3 pp per SD of E in the acute phase), hydro and imports rise slightly.
- **Shift-share with daily ENTSOG flows (revised 11 Dec, was "outlook only" on 8 Dec)**: E_it = pre-war Russian share_i × daily Russian supply_t (Nord Stream, Yamal/Mallnow, Ukraine transit, TurkStream, Baltic/Finnish points). Many step-downs in 2022 instead of one jump; supply cuts are political decisions (plausibly exogenous). Download `1_download/20_entsog_flows.py`. Not used for G (gas flows react to the power sector; transit ≠ consumption). Event study around the dated supply cuts (idea, open).

### 4.5 Spillovers through electricity trade (decided 11 Dec)

- **Why**: the power market is coupled. A gas-dependent country can import coal power instead of switching itself, so production-based CI shows the effect in the neighbour. The exploratory tests fit this (Cap × switch works, G alone hardly).
- **Way 2, second main outcome**: consumption-based CI, next to production-based CI.
  CI^cons_{it} = (E_it + Σ_j M_{ji,t} · CI_{jt}) / (Gen_it + Σ_j M_{ji,t}),  M_{ji,t} = physical flow from neighbour j into i.
  Simplification to name: the direct neighbour's average CI; transit is not traced. 🔨 Literature on flow tracing / consumption-based intensity to find and cite.
- **Way 3, mechanism chapter**: neighbours' gas dependence G^N_i = Σ_j w_ij G_j, w_ij = share of j in i's trade (imports + exports) 2017–19 (pre-war, like G and Cap). Question: do countries with Cap raise coal output more on switch days when their neighbours are gas-dependent? Term: G^N_i × C̃ap_i × D_it next to the own terms.
- **Way 1, simple check**: net imports as outcome, ~ G × switch and Cap × switch.
- **Data**: ENTSO-E physical flows per directed border (download running 11 Dec).
- **Limits**: G^N varies only across countries (same power issue as G); flows do not say which plant produced the power.

### 4.6 Exploratory tests, 11 Dec (not the main specification)

Script `code/4_analysis/40_explore_triple_interaction.R`: daily, 34 countries, day FE + country × month FE, weather with country-specific slopes, clustered by country. Per 1 SD of G and Cap:

| Outcome | X_t | G × Cap × X | G × X | Cap × X |
|---|---|---|---|---|
| CI (g/kWh) | 2022 | +1.5 (t 0.1) | −13.8 | −5.4 |
| CI | Sep 21 – Mar 23 | −2.9 (t −0.2) | −12.6 | −7.9 |
| CI | switch | +8.9 (t 0.7) | +14.6 (t 1.8) | +20.6 (t 2.0) |
| Coal share (pp) | switch | **+2.6 (t 2.0)** | **+2.8 (t 2.9)** | **+2.8 (t 2.7)** |
| Coal share | 2022 / wide | −2.1 / −2.5 | n.s. | n.s. |
| any | linear spread | ≈ 0 | ≈ 0 | ≈ 0 |

- Reading: a crisis dummy has one jump only and G × Cap varies across 34 countries only (minimum detectable effect on CI ≈ 40 g/kWh per SD). The switch varies over time (2015–18 gas often dearer, 2019–20 cheaper, from 2021 dearer) and identifies from many episodes. The linear spread fails because switching is a threshold (2022 spread mean 104 EUR/MWh).
- Unexplained: gas share rises in the crisis where G × Cap is high (+2.8 pp, t 2.8, wide K).
- ⚠️ 12 variants run: fix the main specification in the strategy session before testing further; report the others openly.
- Suggested for the strategy session: switch instead of crisis dummy as the time variable; coal share as mechanism outcome; country-specific weather slopes.

### 4.7 Inference

- Standard errors clustered by country (35 clusters).
- Wild cluster bootstrap because of the few clusters and the few countries in the high-G × high-Cap cell. 🔨 `fwildclusterboot` not installed.
- Leave-one-country-out for the main coefficients.

---

## Open before / while writing

1. Crisis periods K_t (see 4.1) — confirm.
2. Read Callaway, Goodman-Bacon & Sant'Anna before citing.
3. Handling of country-specific 2022 shocks (FRA nuclear, drought).
4. After ENTSO-E: mapping (decision 1) and sample rule (decision 2) → section 3.1 daily.
