# Thesis outline and road map (as of 12 Dec 2026)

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
| Route shift-share (daily Russian flows) | ~~not built (8 Dec)~~ revised 11 Dec: ENTSOG daily flows downloaded (part 2 shift-share, dating K_t, figures); not used for G | 11 Dec |
| NLD solar and wind | NED.nl hourly values replace ENTSO-E from 25 Jan 2016; before: Ember gap spread over days | 11 Dec |
| Spillovers (coupled power market) | Way 2: consumption-based CI as second main outcome (own emissions + imports × direct neighbour's CI, no transit tracing); Way 3: spillover analysis in the mechanism chapter (neighbours' G weighted by 2017–19 trade shares); Way 1: net imports as mechanism check | 11 Dec |
| Main specification | A continuous G × Cap × crisis; C group dummy as robustness | 8 Dec |
| Trends | none + pre-test; pre-war trends + HonestDiD robustness; switch rule ex ante | 8 Dec |
| Mechanism price variable | binary switch; binned spread extension | 8 Dec |
| Not built | direct emissions (limitations only); consumption-based CI now built (11 Dec, see spillovers) | 26 Nov |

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
11. ~~Daily gas flows~~ decided 11 Dec: ENTSOG daily flows downloaded (G stays pre-war). Open: the API serves only Dec 2021 onward; fetch 2015–Nov 2021 from the TP Archives or not (depends on the part 2 shift-share).
12. **Main specification and crisis periods K_t** (strategy session, before any further tests): exploratory 11 Dec: G × Cap × K near zero for K = 2022 and Sep 2021–Mar 2023; daily switch gives a first signal on coal share (G × Cap × switch +2.6 pp, t 2.0); 12 variants already run.
13. **Decision A (NLD):** scale fossil generation monthly to Ember/CBS? CI 2020–24 still +33 to +57 g/kWh above Ember (fixed 2017–19 split of "Other" assigns too much coal after the coal phase-out).
14. **Weight of part 2** (E × crisis) now that spillovers and consumption-based CI were added.
15. Literature for consumption-based CI / flow tracing (source for way 2).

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
| NLD fix: NED.nl hourly solar, onshore/offshore wind, mix CO2 factor (2016–2024) | `1_download/19_ned_download.py`, `2_build/26_daily_ci.R` §3b | done 11 Dec (36/36 files; CI 2016–19 now −9 to +6 g/kWh vs Ember, 2020–24 still +33 to +57 → decision A) |
| Load and cross-border flows (demand, net imports) | `1_download/17_entsoe_load_flows.py` | running (restarted 12 Dec after overnight network drop): load 314/330, flows 134/1,760 border-years; ~2 days left |
| ENTSOG daily gas flows (Dec 2021–2024) | `1_download/20_entsog_flows.py --start 2021-12` | running 12 Dec (pagination bug fixed: first run kept only the first page) |
| Exploratory G × Cap × crisis tests | `4_analysis/40_explore_triple_interaction.R` | done 11 Dec (console only; see decision 12) |

**Next: strategy session (decision 12, K_t) → first estimate (memo for the January meeting with Prof. Rausch); data chapter draft review; demand into the panel (load nearly complete); net imports and consumption-based CI once flows are in; decision A; CYP source (user).**

## 6. Next steps and milestones

- **This week (7–13 Dec):** Cap rebuild, daily weather; coverage table, mapping, daily CI + validation, daily panel; decisions 1–2 (3–7 decided 7/8 Dec).
- **14–18 Dec:** strategy session (K_t, main specification, scope); first daily estimate of the main design and the mechanism (exploratory).
- ~~18 Dec: meeting~~ (12 Dec: there is no meeting on 18 Dec; the entry was wrong). **January (date open):** meeting with Prof. Rausch: restructured design, scope (part 2, spillovers, consumption-based CI), first results; short memo beforehand.
- **21 Dec – 3 Jan:** break.
- **4–22 Jan:** estimation on the final specification, part 2, Mt CO2e; write methods on Mondays.
- **25 Jan – 5 Feb:** robustness; code freeze 5 Feb.
- **8–26 Feb:** full draft. **12 Mar:** submission.
