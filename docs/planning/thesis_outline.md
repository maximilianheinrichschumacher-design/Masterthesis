# Thesis outline and road map (as of 7 Dec 2026)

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
| 4 | Empirical strategy | 4.1 Main: crisis design (DiD / event study, daily). 4.2 Mechanism: L&K switch within years. 4.3 Part 2: Russian dependence beyond price. 4.4 Inference (clusters, wild bootstrap), pre-trends | design decided, details open |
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
| Not built | direct emissions, consumption-based CI (limitations only) | 26 Nov |

## 4. Open decisions (in this order)

1. **Mapping ENTSO-E production types → Ember categories** (incl. pumped storage consumption). Draft from Ember methodology → you decide.
2. **Sample rule** for the daily data (after the ENTSO-E coverage table).
3. ~~Outcome(s)~~ decided 7 Dec (see above).
4. **How Cap_i and G_i enter** the main design. Options on the table (7 Dec): A continuous G, Cap and G × Cap × crisis (suggested main), B separately, C ex-ante group rule as L&K Section 3.1 (suggested robustness). Facts: cor(G, Cap) = −0.39; ~7 countries high in both; Cap missing for GBR, CHE; EST Cap 0.75 is oil shale (Ember: other fossil). Sub-points: Cap as capacity vs pre-war coal generation share; country-specific 2022 shocks in the comparison group (FRA nuclear, drought/hydro).
4b. **Daily ERA5 weather** needed for the daily CI (current download is monthly): check whether the CDS dataset offers daily resolution, then re-download.
5. **Trends in the main design:** pre-trend test only, or plus country-specific trends from the pre-war period. Decide before estimating.
6. **Price variable in the mechanism step:** binary switch (L&K) or spread.
7. **Part 2 frequency:** under decision B daily; confirm, or keep the monthly Ember version for E_i.
8. **Instruments** JKM / Newcastle: use or leave out (not urgent).
9. Optional idea (`Idee..txt`): counterfactual extrapolation of the pre-war decarbonisation trend; robustness or descriptive figure.

## 5. Data build: steps

| Step | Script | Status |
|---|---|---|
| Monthly panel (Ember, Eurostat, gas network, weather) | `01a`, `01`, `01b`, `02_build_panel.R` | done |
| ENTSO-E download | `01c_entsoe_download.py` | running (~120 of ~370 files) |
| Efficiencies ρ | `01d_efficiency.R` | done |
| Daily prices + ECB | `01e_prices.R` | done |
| Marginal costs, switch, spread | `01f_marginal_costs.R` | done |
| ENTSO-E coverage table | new | next |
| ENTSO-E → daily generation by Ember category, daily CI | new (`01g_...`) | after mapping decision |
| Validation: daily CI → monthly vs Ember `ci_gen` | new check | after daily CI |
| Daily panel: country × day with G_i, Cap_i, E_i, weather, prices, MC | new (`02b_build_daily_panel.R`) | after the above |

**Start next session with open decision 4 (step 2).**

## 6. Next steps and milestones

- **This week (7–13 Dec):** coverage table, mapping, daily CI + validation, daily panel; decisions 1–5.
- **14–18 Dec:** first daily estimate of the main design and the mechanism (exploratory); slides or memo for Prof. Rausch.
- **18 Dec:** meeting: restructured design, decisions, first results.
- **21 Dec – 3 Jan:** break.
- **4–22 Jan:** estimation on the final specification, part 2, Mt CO2e; write methods on Mondays.
- **25 Jan – 5 Feb:** robustness; code freeze 5 Feb.
- **8–26 Feb:** full draft. **12 Mar:** submission.
