# Thesis outline and road map (as of 10 Dec 2026)

*The Carbon Cost of Gas Dependence: Evidence from Europe's 2022 Energy Crisis*

One page to keep the overview. Details of every decision: `docs/decisions_log.md`. Time plan: `docs/planning/work_plan.md`.

## 1. Research question in one sentence

How much did Europe's dependence on gas raise the carbon intensity of electricity when gas became expensive in 2022, through which channel (switching gas to coal), and did dependence on *Russian* gas matter beyond the common price shock?

## 2. Chapter outline

| # | Chapter | Content | Status |
|---|---|---|---|
| 1 | Introduction | Question, crisis 2022, main result, contribution (L&K 2026 short-run switch vs. our 2022 level effect across 35 countries; Russian dependence via the gas network) | not started |
| 2 | Background and literature | Gas crisis 2022, merit order and fuel switching, EU ETS; L&K 2026, Abrell/Kosch/Rausch 2022, gas dependence literature | reading list exists |
| 3 | Data | 3.1 Electricity generation and CI (Ember monthly; ENTSO-E daily + Ember factors). 3.2 Gas dependence G_i and switching capacity Cap_i. 3.3 Russian dependence E_i (gas network solve). 3.4 Prices and marginal costs (TTF, API2, EUA, ECB, ρ, η). 3.5 Weather and controls. 3.6 Samples and descriptives | 3.2, 3.3, 3.5 drafted (`writing/thesis/data.md`); 3.1 daily and 3.4 new |
| 4 | Empirical strategy | 4.1 Main: crisis design (DiD / event study, daily). 4.2 Mechanism: L&K switch within years. 4.3 Part 2: Russian dependence beyond price. 4.4 Inference (clusters, wild bootstrap), pre-trends | design decided 7–8 Dec (spec, trends, price variable); write-up to do |
| 5 | Results I: gas dependence and the 2022 crisis | Effect on CI and coal generation by Cap_i and G_i; event-study figure; extra Mt CO2e 2022–23 | to do |
| 6 | Results II: mechanism | Daily switch (gas dearer than coal) → coal generation, within-year | to do |
| 7 | Results III: Russian dependence | E_i beyond price; mechanism outcomes (gas down, imports, hydro; exploratory 3 Dec: no CI effect) | exploratory only |
| 8 | Robustness | Efficiency variants, thresholds, trends, leave-one-out, samples, monthly Ember vs daily ENTSO-E | to do |
| 9 | Discussion and conclusion | Carbon cost, policy (security of supply vs climate), limitations (lifecycle factors, GCV/NCV, no direct emissions, no consumption-based CI) | to do |
| A | Appendix | Gas network solve formulas, data cleaning steps, ENTSO-E mapping, country pages | partly exists |

## 3. Decisions taken (short)

| Topic | Decision | Date |
|---|---|---|
| Framing | Main part = gas dependence × fuel prices; part 2 = Russian dependence beyond price | 3 Dec |
| Reference period | Mar 2017 – Feb 2020 | 3 Dec |
| Frequency | **B: daily, all countries** (ENTSO-E A75, 2015–2024) | 7 Dec |
| Price series | TTF, API2, EUA front month, investing.com (as L&K) | 7 Dec |
| Days without price | last close carried forward, per series, flagged | 7 Dec |
| USD/EUR | ECB reference rate | 7 Dec |
| Efficiencies ρ | Eurostat (electricity-only plants, 2017–19, ≥50 % and ≥1 TWh), else L&K country, else L&K mean | 7 Dec |
| Coal heating value | 6,000 kcal/kg NAR = 6.978 MWh_th/t (Argus API 2) | 7 Dec |
| Gas GCV/NCV | not converted, as L&K (named as simplification) | 7 Dec |
| Lignite | not in the marginal-cost formula (as L&K) | 7 Dec |
| Emissions / CI | Ember lifecycle factors per country and fuel | 7 Dec |
| Identification | **Option 3**: main = crisis design on daily data (day FE, country × month-of-year FE); mechanism = L&K switch with country × year FE | 7 Dec |
| Main outcome | **Daily CI** (ENTSO-E × Ember factors); Mt CO2e from CI effect × generation | 7 Dec |
| Mechanism outcomes | (a) exact decomposition of CI into source contributions EF × share (all countries); (b) volumes as % of pre-war daily generation; (c) log coal generation for the L&K comparison | 7 Dec |
| Cap_i definition | all fossil capacity dirtier than gas incl. oil shale, peat, oil | 8 Dec |
| Sample (main) | all 35; price-cap countries in, excluded as robustness | 8 Dec |
| Part 2 frequency | daily (monthly as comparison) | 8 Dec |
| Daily weather | C3S degree days rebuilt daily (grid, pop.-weighted); IWP monthly per day; wind/solar daily | 8 Dec |
| Route shift-share (daily Russian flows) | not built: disproportionate rebuild; outlook only | 8 Dec |
| Main specification | A continuous G × Cap × crisis; C group dummy as robustness | 8 Dec |
| Trends | none + pre-test; pre-war trends + HonestDiD robustness; switch rule ex ante | 8 Dec |
| Mechanism price variable | binary switch; binned spread extension | 8 Dec |
| Not built | direct emissions, consumption-based CI (limitations only) | 26 Nov |

## 4. Open decisions (in this order)

1. ~~Mapping ENTSO-E → Ember~~ decided 10 Dec: follow Ember's implied allocation of "Other" (ITA → gas, SWE → bioenergy, NLD split by 2017–19 gaps, rest → other fossil).
2. ~~Sample rule~~ decided 10 Dec: same runs on several samples; unequal series lengths allowed; CYP kept (user searches an alternative daily source).
3. ~~Outcome(s)~~ decided 7 Dec (see above).
4. ~~How Cap_i and G_i enter~~ decided 8 Dec: A (continuous G × Cap × crisis, centred) main, C (median group dummy, thresholds varied) robustness; Cap = all fossil capacity dirtier than gas / total capacity; all 35 countries. Open before estimation: country-specific 2022 shocks (FRA nuclear, drought).
4b. ~~Daily ERA5~~ decided 8 Dec: wind/solar daily (downloaded); degree days rebuilt daily from gridded 2m temperature with C3S thresholds and population weights; IWP monthly value assigned to each day.
5. ~~Trends~~ decided 8 Dec: main without trends + pre-trend test; robustness pre-war country trends extrapolated + HonestDiD; if pre-test clearly fails, trend version becomes main.
6. ~~Price variable~~ decided 8 Dec: binary switch (L&K) base; spread in quantile bins as extension.
7. ~~Part 2 frequency~~ decided 8 Dec: daily (short-run reactions hidden in the monthly panel); monthly version kept as short- vs medium-run comparison.
8. **Instruments** JKM / Newcastle: use or leave out (not urgent).
9. ~~Idea `Idee..txt`~~ (counterfactual pre-war trend): now the trend robustness in decision 5; file deleted 8 Dec (in git 53c30d6).
10. Optional idea (8 Dec): event study around country-specific, dated Russian supply cuts in 2022 (POL/BGR, FIN/NLD/DNK, Nord Stream 1 cuts and stop). Check literature and source the dates first; decide later whether it fits.

## 5. Data build: steps

| Step | Script | Status |
|---|---|---|
| Monthly panel (Ember, Eurostat, gas network, weather) | `01a`, `01`, `01b`, `2_build/22_monthly_panel.R` | done |
| ENTSO-E download | `1_download/14_entsoe_generation.py` | done 8 Dec (303 files; MLT 2021 no data) |
| Cap_i rebuild: add oil-only and peat-only plants; fill GBR, CHE | `2_build/22_monthly_panel.R`, `1_download/18_entsoe_capacity.py` | done 10 Dec (`cap_dirty_share_pre`; ENTSO-E vs Eurostat cor 0.971) |
| Daily weather: wind/solar daily, IWP monthly per day | `2_build/27_weather_daily.R` | done 10 Dec |
| Daily degree days from gridded t2m + C3S pop weights; check vs monthly C3S | `1_download/13_era5_t2m_grid.py`, `2_build/27_weather_daily.R` | done 10 Dec (cor 1.000 all countries) |
| Efficiencies ρ | `2_build/23_efficiency.R` | done |
| Daily prices + ECB | `2_build/24_prices.R` | done |
| Marginal costs, switch, spread | `2_build/25_marginal_costs.R` | done |
| ENTSO-E coverage table | (first look 8 Dec, in chat) | done |
| TUR from EPİAŞ, GBR from NESO (2015–2024) | `1_download/15_epias_generation.py`, `16_neso_gbr_generation.py` | done 8 Dec (TUR = Ember; GBR ~0.88 of Ember, GB only) |
| ENTSO-E → daily generation by Ember category, daily CI | `2_build/26_daily_ci.R` | done 10 Dec (decision 1 mapping) |
| Validation: daily CI → monthly vs Ember `ci_gen` | in `26_daily_ci.R` → `output/tables/checks/daily_ci_vs_ember.csv` | 10 Dec: ≤ 2 g/kWh for most; NLD +71 (ENTSO-E covers 91 %), MKD +74, ITA +17, AUT +15 (cause open), SWE −0.1; CHE, CYP, XKX poor |
| Daily country pages | `3_describe/37_daily_country_pages.R` | done 8 Dec (provisional) |
| Daily panel: country × day with G_i, Cap_i, E_i, weather, prices, MC | `2_build/28_daily_panel.R` | done 10 Dec (119,936 × 54; joins only) |
| Load and cross-border flows (demand, net imports) | `1_download/17_entsoe_load_flows.py` | running (monthly queries; slow, server errors) |

**Next: load/flows download → add demand and net imports; CYP source (user); estimation strategy write-up (crisis periods K_t still open).**

## 6. Next steps and milestones

- **This week (7–13 Dec):** Cap rebuild, daily weather; coverage table, mapping, daily CI + validation, daily panel; decisions 1–2 (3–7 decided 7/8 Dec).
- **14–18 Dec:** first daily estimate of the main design and the mechanism (exploratory); slides or memo for Prof. Rausch.
- **18 Dec:** meeting: restructured design, decisions, first results.
- **21 Dec – 3 Jan:** break.
- **4–22 Jan:** estimation on the final specification, part 2, Mt CO2e; write methods on Mondays.
- **25 Jan – 5 Feb:** robustness; code freeze 5 Feb.
- **8–26 Feb:** full draft. **12 Mar:** submission.
