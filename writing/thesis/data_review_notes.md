# Data Section: Review Notes

*Review of `\section{Data}` in Overleaf (`main.tex`, state of 10 Dec 2026, 10:43), updated for the daily design.*
*The previous review (2 Dec, monthly design with E_i as the treatment) is in git history (`083929a`).*

How to use this file:
- **Part A** says, subsection by subsection, what in your draft still holds, what is outdated by the decisions of 3–10 Dec, and what is missing.
- **Part B** is corrected LaTeX for the paragraphs that stay. Language and LaTeX fixes only, plus the factual corrections marked `% FIX`. Paste over your current text.
- **Part C** is the to-do list: what the 2 Dec list still needs, what is done, what is new.

All numbers come from `writing/thesis/data_chapter_notes.md` (rebuilt 10 Dec), which is the content source for writing. This file only reviews the draft against it. Outside facts (policies, events, papers) are the reviewer's own knowledge: check them before citing.

---

## Part A: Where the draft stands against the current design

The big change since 2 Dec: the chapter now describes a **daily** panel whose main treatment is **gas dependence G_i × switching capacity Cap_i in the 2022 crisis**; Russian dependence E_i is **part 2** ("beyond the price shock"). Your draft is still written around the monthly panel with E_i as the treatment.

| Subsection in Overleaf | Verdict | What to do |
|---|---|---|
| Sample and panel | 🔴 outdated | Rewrite for two panels (daily main, monthly comparison). Daily coverage table, MLT missing, CYP ends Jun 2022, UTC days. The 35/34/31 samples stay for the monthly panel. "February stays untreated" is a monthly argument; the crisis period definition (K_t) is still undecided, so leave a placeholder. |
| Outcome: carbon intensity | 🟠 half valid | The lifecycle paragraph, "why intensity, not emissions" and the production-based paragraph stay. New: daily CI = ENTSO-E (+ NESO, EPİAŞ) generation × Ember factors, the "Other" mapping, the validation against Ember. Caveats paragraph still argues against itself (see A.2). |
| *(missing)* G_i and Cap_i | 🔴 missing | This is now the main treatment and has no subsection. Write it **before** Exposure (order: observed → pre-war differences → prices → controls). |
| Exposure | 🟠 content valid, framing outdated | The network method is still correct and is now part 2. Reframe the opening (E_i × crisis = the Russian part on top of G_i × crisis). Three factual errors (A.3). |
| Prices | 🔴 empty, and holds the controls paragraph | Write the prices / marginal cost / switch subsection. Move the controls paragraph into its own "Weather and controls" subsection. |
| Data quality and limitations | 🔴 empty | Ten points ready in `data_chapter_notes.md` §3.7. |
| Descriptive statistics | 🔴 empty | Numbers in §3.8 of the notes; Table 3 (daily summary) still to build. |
| Appendix tables | 🟠 | `tab_summary_stats` and `tab_exposure_by_country` are still monthly and have no Cap_i / daily CI (rebuild of `35_data_chapter_tables.R` pending). `tab_samples` describes the monthly samples only. |

### A.1 Sample and panel
*Updated for the draft you pasted on 10 Dec (now "country-by-day panel", with a sentence on why daily data).*
- 🔴 **Monthly leftovers contradict the new opening:** "Since it is a monthly panel February stays untreated", and the 35/34/31 samples, which are the **monthly** samples (`tab_samples`). Either say there are two panels, or move the monthly samples to the robustness part.
- 🔴 **"covering 35 countries"**: the daily panel has 34 of the 35 main-sample countries. Malta has no ENTSO-E data in any year. Say so.
- 🔴 **Balanced panel**: you write that it "further drops" BIH, HRV, LUX, TUR from the 34-country Eurostat sample. But `tab_samples` shows 36 minus BIH, HRV, XKX, LUX, TUR = 31, so it **includes CHE**. It is 35 minus four, not nested in the Eurostat sample.
- 🟠 **Why daily:** the idea is right, but "would underestimate the effect" is a claim you can't back up yet. Safer: monthly data average out short-run switching and leave 12 observations a year. Daily data keep it and allow day fixed effects that absorb the common price shock. Cite L&K 2026, who use daily data for the same reason.
- "later periods are excluded because of missing data for the carbon emission intensity": for the daily panel the end is a choice (2024 = last full year of ENTSO-E and prices downloaded), not missing CI. Check and reword.
- "They are not treated as units, so there are no clean controls or comparable treated units": still unclear. Suggested: "they can serve neither as clean controls nor as comparable treated units."
- Western Balkans: name the countries (SRB, BIH, MNE, MKD, XKX) and say XKX is out because the pre-war period is too short (2 months monthly; daily from Aug 2021).
- Balanced panel: you list BIH, HRV, LUX, TUR. Check against `tab_samples` before submitting; the panel has been rebuilt since.
- New for daily: HRV from 2019, BIH from Feb 2017, SRB from Dec 2016, MKD from May 2016; **MLT has no ENTSO-E data at all**. Say unequal lengths are allowed and the same regressions run on several samples (decision 2, 10 Dec).

### A.2 Outcome
- Keep: "I take carbon intensity rather than total emissions …". Good addition since 2 Dec. Typos: "seperate", "scael".
- New paragraph needed: how the **daily** CI is built (formula CI_it = Σ EF · gen / Σ gen), the three generation sources, the "Other" allocation (ITA → gas, SWE → bio, NLD split, rest → other fossil), and the validation (24 of 35 countries within ±2 g/kWh of Ember monthly; NLD, CHE, MKD worse). Your last sentence ("These Lifecycle Emissions factors are then merged with the daily electricity generation…") is the hook; expand it into this paragraph and move it **before** the caveats.
- 🔴 **Caveats paragraph, still not fixed from 2 Dec:**
  - "Nevertheless, the CI indicator should still provide a good estimate. This is because … factors are likely outdated" argues against itself.
  - "the least efficient and dirtiest plants are dispatched last" is now correct (it said "first" on 2 Dec), but the conclusion is missing. Use the one from the notes: the level bias is ambiguous; with factors fixed per country and fuel it enters *changes* only through the fuel mix, and the fixed effects absorb level differences.
  - Factors are **constant over time** per country and fuel (checked 18 Nov). Don't write that factors "are taken from 2017 and outdated"; write that they don't change, so CI measures fuel switching only.
- Placeholders still open: factor table, `Platzhalter-UNNFCC`, Luxembourg import share (79 % of demand, from the notes §3.7).

### A.3 Exposure (now part 2)
- 🔴 **"Gas flows from Ukraine and Belarus are counted as Russian gas."** Wrong for the current model: **Ukraine is a transit node**, only Russia, Belarus and Russian LNG are Russian sources. Ukraine's exports come out ~99.6 % Russian because the solve traces them, not by assumption.
- 🔴 **"In total, 4.3 % of import volume is imputed."** That number refers to all network countries incl. UKR, MDA. For the 35 sample countries in 2017–19: **2.2 %** (1.9 imputed + 0.3 Isaccea). 2019 is 5.5 %, 2020 9.8 %.
- 🔴 **"raises the Russian share of Romanian gas from 4 % to 15 %"**: the decisions log says 4 % → **16 %** (exposure 0.007 → 0.027). Check against the current panel.
- 🟠 ENTSOG: "only covers the last five years 2021–2026" → write "from 2021 onward", and say this means it does **not** touch the 2017–19 exposure.
- 🟠 "missing data for 2019–2020 remain imputed": imputation applies to all years, it is just concentrated in 2019–2020.
- 🟠 The three corridors (Kaliningrad, TurkStream, Kipi) and the Eurostat fallbacks (LVA, EST, MLT, NOR, BIH) are not mentioned. One sentence + appendix table.
- 🟠 Opening: "As main exposure …" → E_i is no longer the main exposure. Lead with what part 2 asks: given the same gas dependence, did countries depending on Russian gas react differently?
- Citations: `\textcite{Eurostat}` and `\textcite{eurostat}` have **no entry** in `references.bib` (undefined). Use `eurostatNaturalGasImport2026` ("import dependency by country of origin" = `nrg_ind_idogas`) for the indicator and the supply formula, and `eurostatNaturalGasImports2026` ("imports – annual data") for the LNG origins. Both keys exist; the 2 Dec review wrongly treated them as a typo. `nrgindiodigas` → `nrg\_ind\_idogas` (code confirmed 3 Dec: **idogas**, not id_gas as in the old review).
- LaTeX still broken: `\text{LNG}{c,t}` → `\text{LNG}_{c,t}`, `p{c,y}` → `p_{c,y}`.
- Notation: the formula uses c, the text uses i. Add one line: RU_i is RU_c averaged over the annual solves 2017, 2018, 2019.

### A.4 G_i (one sentence in Exposure now)
- Move into the new G_i / Cap_i subsection. Add: gross production (`nrg_bal_peh`), 2017–19 summed, why not Ember (SRB, GRC), CHE as the only Ember fallback and its G = 0 problem.
- `eurostatProductionElectricityDerived2022`: check the citation vintage (still open from 2 Dec).

### A.5 Controls paragraph (currently under "Prices")
- Content is right and matches the daily design (IWP monthly per day, wind/solar daily, degree days rebuilt).
- Fix: "the solid-fuel capacity share" is now **Cap_i** (all fossil capacity dirtier than gas) and part of the treatment, not a control. Remove it from the controls list.
- Fix: "Since HDD is not available on daily resolution i recalculate …": say *what* you do (C3S thresholds 18/15 °C and 21/24 °C, per grid cell, weighted by C3S country mask × population) and the check (correlation 1.000 with C3S monthly). Dataset: `derived-era5-single-levels-daily-statistics`. "temperature_m2" → "2 m air temperature".
- "the daily rain variation is not affecting the output rather than the aggregated monthly precipitation is": reword (Part B). Better reason: C3S itself does not publish IWP at daily resolution, since it is an n-month accumulation.

---

## Part B: Corrected LaTeX for the paragraphs that stay

Placeholders are kept. `% FIX` marks a factual change; check those first.

### B.0 Sample and panel (your 10 Dec version, corrected)

```latex
\subsection{Sample and panel}
My empirical analysis is based on a country-by-day panel of European countries: the EU-27 plus Norway, Switzerland, the United Kingdom, Türkiye and the Western Balkans (Serbia, Bosnia and Herzegovina, Montenegro and North Macedonia; see Table~\ref{tab:appendix_samples} for the full list). I use daily data because fuel switching in response to price or supply shocks happens within days: gas can become more expensive than coal for single days or weeks, and plants are redispatched accordingly. Monthly averages smooth out much of this variation and leave only twelve observations per year; daily data keep it and allow day fixed effects that absorb the price shock common to all countries \parencite[as in][]{PLACEHOLDER-LK2026}. % FIX: end of period is a choice for the daily panel
The panel runs from 1 January 2015 to 31 December 2024. Russia, Ukraine and Belarus are excluded because they are directly affected by the war: they can serve neither as clean controls nor as comparable treated units. The crisis begins with Russia's full-scale invasion of Ukraine on 24 February 2022 (PLACEHOLDER: crisis period definition, see Section~\ref{sec:methods}). Pre-war country characteristics are measured over 2017--2019, which avoids the pandemic year 2020 and the price rise of 2021.

% FIX: daily coverage
The main sample has 35 countries. Kosovo is excluded because its data begin only shortly before the war, leaving no meaningful pre-war period. Malta is in the sample but has no daily generation data, since ENTSO-E reports none for any year (PLACEHOLDER: alternative source, or Malta in the monthly analysis only, still undecided). The daily panel is unbalanced: data for Croatia start in 2019, for Bosnia and Herzegovina, Serbia and North Macedonia in 2016--2017, and data for Cyprus end in June 2022 (Table PLACEHOLDER). I do not drop countries with shorter series, but run the main specifications on several samples. In the monthly panel, two further samples serve as robustness checks: one with 34 countries, without Switzerland, for which Eurostat reports no data, and a balanced panel of 31 countries with complete data for 2017--2024, which excludes Bosnia and Herzegovina, Croatia, Luxembourg and Türkiye (Table~\ref{tab:appendix_samples}).
```

Two things to settle before this paragraph is final: the crisis period definition (still undecided) and the L&K citation key (not in `references.bib` yet). Optional footnote: days are UTC calendar days, 1–2 hours off local midnight in continental Europe.

### B.1 Outcome: paragraph 1 (keep, language fixed)

```latex
My main outcome is the carbon intensity of electricity generation, measured in $\mathrm{gCO_2e/kWh}$. I use carbon intensity rather than total emissions in order to separate the fuel-switching channel from the demand-reduction channel: electricity and gas demand fell during the crisis, which lowers total emissions mechanically, whereas intensity is not affected by this scale effect. Emissions are calculated by applying fixed emission factors per fuel to the generation mix \parencite{MonthlyElectricityData}. The indicator therefore reflects changes in the fuel mix rather than changes in emissions within a given fuel. The emission factors cover not only scope~1 but also scope~2 and~3 emissions, i.e.\ life-cycle emissions. These include emissions from the supply chain and from the construction of the capital stock, which means that renewable sources also carry an emission factor, as well as upstream methane, all converted to $\mathrm{CO_2}$ equivalents over a 100-year horizon. % FIX: add next sentence (checked 18 Nov)
The factors differ by country and fuel but are constant over time.
(PLACEHOLDER: short table of life-cycle factors for gas, hard coal, lignite, other fossil, bioenergy and renewables.)
```

### B.2 Outcome: production-based paragraph (keep)

```latex
These intensities are generation-based rather than consumption-based. In countries with high net imports of electricity, such as Luxembourg (net imports of 79\,\% of demand) and Lithuania (73\,\%), the indicator describes a small residual of domestic generation rather than the electricity consumed. Nevertheless, generation-based accounting is the standard basis \parencite{Platzhalter-UNNFCC}, and it captures the mechanism behind the shock: plants are dispatched where they are located, so if generators of a given fuel respond to the shock, the indicator reflects exactly this response.
```

### B.3 Outcome: caveats (rebuilt around the direction of the bias; content from your draft and the notes)

```latex
Two caveats apply. First, the fixed emission factor for gas keeps the upstream emissions of gas-fired generation constant, although the switch from Russian pipeline gas to LNG may have changed supply-chain emissions after 2022 (PLACEHOLDER: source). Second, the factors are averages per fuel and ignore differences between plants (PLACEHOLDER: citation). Within a fuel, the least efficient and most carbon-intensive plants have the highest marginal cost under carbon pricing and are dispatched last, so changes in dispatch happen at plants that are dirtier than average. Changes in intensity are therefore, if anything, understated. Because the factors are constant over time, plant-level differences in levels are absorbed by country fixed effects and affect the estimates only if the within-fuel composition of plants shifted differently across countries.
```

### B.4 Exposure: network paragraphs (keep; corrected)

```latex
The European gas market is highly interconnected, and individual gas molecules cannot be traced: gas mixes in pipelines, hubs and storage facilities. A country buying ``German'' or ``Austrian'' gas was in fact largely buying Russian gas one or two steps upstream, so direct border crossings from Russia understate dependence. Eurostat's indicator \texttt{nrg\_ind\_idogas} \parencite{eurostatNaturalGasImport2026} addresses this problem, but it relies on declared origins and takes only one transit step into account. Following the approach of \textcite{PowerSubstitutionGreat}, I therefore adopt Eurostat's accounting logic but apply it to physical cross-border flows, and I solve the entire network at once instead of stopping after one transit step.

I assume that gas mixes proportionally within each country and trace the Russian share through the network. I use monthly physical gas flows by border point from \textcite{GasTradeFlows}. % FIX: Ukraine is a node, not a source
Russia, Belarus and Russian LNG are treated as Russian sources; Ukraine is a transit node of the network, whose exports are Russian because the solve traces them back to Russia. % FIX: ENTSOG wording
Gaps from 2021 onward are filled with data from \textcite{ENTSOG}, which does not reach back further and therefore does not affect the pre-war exposure. Remaining gaps are imputed with a seasonal carry-forward: a missing month is assigned the mean of the same calendar month in the two preceding years. For example, a missing value for March 2019 at Emden is replaced by the mean of March 2017 and March 2018. % FIX: 4.3 % was all network countries
Over 2017--2019, 2.2\,\% of the gas entering the sample countries is imputed, most of it in 2019.\footnote{Table~\ref{tab:appendix_flow_coverage} in Appendix~\ref{sec:appendix} reports the imputed share by country and border point.}

Missing flows at Isaccea (Ukraine--Romania) are treated separately. In five months of 2017--2019 Isaccea is recorded as zero, while Negru Vodă, the exit point of the same transit line from Romania towards Bulgaria and Turkey, continues to report flows. I therefore set the missing Isaccea flows equal to the Negru Vodă flows multiplied by the median ratio of Isaccea to Negru Vodă flows in months in which both report. % FIX: check 15 vs 16 %
This raises the Russian share of Romanian gas from 4\,\% to 16\,\%; without this fill, the shares of Bulgaria, Greece and North Macedonia would also fall substantially.

Since \textcite{GasTradeFlows} reports LNG arrivals per terminal but not their origin, I account for Russian LNG separately, using Eurostat's annual country-of-origin data \parencite{eurostatNaturalGasImports2026}: $F_{\text{RU-LNG} \rightarrow c,t} = p_{c,y} \cdot \text{LNG}_{c,t}$, where $p_{c,y}$ is the share of Russian LNG in the LNG imports of country $c$ in year $y$ and $\text{LNG}_{c,t}$ is the LNG inflow in month $t$.

For every country, I add up what enters and what leaves. Imports and storage withdrawals form one pool of foreign gas, $\Phi_c = M_c + W_c$, while domestic production is kept separate and treated as non-Russian. Exports are assumed to come out of the foreign pool first, reflecting the transit role of some countries, consistent with the supply formula in \textcite{eurostatNaturalGasImport2026}. Only when a country exports more than its foreign pool is the excess taken as domestic gas. The Russian share of the gas that remains in country $c$ is thus
```

Equations unchanged. In the paragraph after them, fix "$\mathbf{A}$ the gas passed on" → "and $\mathbf{A}$ the gas passed on", and add at the end:

```latex
I solve the network for each year of the base period and define $\mathit{RU}_i$ as the mean of the 2017, 2018 and 2019 solves.
```

### B.5 Weather and controls (own subsection; corrected)

```latex
\subsection{Weather and controls}
Weather variables come from \textcite{copernicusc3sGlobalClimateEnergy2026}. The wind (onshore) and solar photovoltaic capacity factors are available daily at country level; they measure actual over installed output and capture renewable supply. Heating and cooling degree days capture demand for heat and cooling; heating also competes with power generation for gas. C3S publishes them only monthly, so I rebuild them daily from the ERA5 daily mean 2\,m air temperature on a $0.25^\circ$ grid, with the C3S definitions (HDD $= 18 - T$ if $T < 15\,^\circ$C, CDD $= T - 21$ if $T \geq 24\,^\circ$C), computed per grid cell and weighted by the C3S country mask and population.\footnote{Summed to months, the daily values match the published C3S monthly series with a correlation of 1.000 for all countries (Appendix Table PLACEHOLDER).} Precipitation, weighted by installed hydro capacity, proxies hydro availability. It is an accumulation over the preceding months, and C3S does not disaggregate it to days; I assign each day the value of its month. It is zero for countries without hydro capacity.
```

---

## Part C: To-do list

### C.1 Status of the 2 Dec list

| 2 Dec item | Status |
|---|---|
| Merit-order sentence backwards | ✅ fixed in the draft ("dispatched last") |
| Caveats argue against themselves | 🔴 still open → B.3 |
| i vs c notation | 🔴 still open → one line after the formula (B.4) |
| Citation keys | 🔴 still open: `eurostat`/`Eurostat` undefined; Imports vs Import are two real sources (A.3) |
| How monthly shares become the 2017–19 exposure | 🟠 now answered in the notes (mean of annual solves) → B.4 |
| Validation against Eurostat | 🟠 numbers ready (cor 0.993; AUT, SVN, HRV, DEU, SWE, CZE table), not in the draft |
| Storage injections in the balance | 🟠 answered (injections take the supply mix; withdrawals carry last 12 months) → appendix |
| 2022 confounders | 🟠 partly decided: Iberian cap as robustness; FRA nuclear, drought still open before estimation |
| Why intensity, not emissions | ✅ in the draft |
| Ember's underlying sources | ✅ in the draft (now also needed for the daily sources) |
| Name the countries / explain 36 → 35 → 34 → 31 | 🟠 partly (reasons given; names in appendix) |
| Monthly coding of Feb 2022 | ⚪ obsolete for the daily panel; replaced by the crisis period K_t (undecided) |
| Measurement error direction | 🟠 → B.3 |
| Methodological reference (continuous DiD) | 🟡 belongs to the methods chapter now |
| Alternative outcomes | ✅ decided: CI decomposition, volumes, log coal (§3.2.3 of the notes) |
| Consumption-based CI | ✅ decided not to build (limitation) |
| "Price channel is common, E_i identifies the physical loss" | ⚪ superseded: the price channel is now the main part (G_i × Cap_i) |

### C.2 New to write (in this order)

- [ ] **Sample and panel** for daily + monthly (A.1), daily coverage table
- [ ] **Daily CI paragraph**: sources, "Other" mapping, validation (A.2)
- [ ] **G_i and Cap_i subsection** (new, main treatment): definitions, sources, distributions, cor(G, Cap) = −0.04, the small high-high cell (GRC, HUN, MKD, MLT, ROU, TUR)
- [ ] **Exposure reframing** as part 2 + facts (A.3)
- [ ] **Prices subsection**: TTF, API2, EUA (investing.com, as L&K), ECB rate, MC formula, efficiencies, switch; the share of days with gas dearer than coal by year (2019 16 %, 2020 3 %, 2022 98 %)
- [ ] **Weather and controls** as own subsection (B.5)
- [ ] **Data quality and limitations** (10 points, notes §3.7)
- [ ] **Descriptive statistics** (numbers in notes §3.8)

### C.3 Placeholders and references

- [ ] Factor table (Ember gas, coal, lignite, other fossil 700, bio 230 …)
- [ ] `Platzhalter-UNNFCC`
- [ ] LNG upstream emissions source
- [ ] Plant-level heterogeneity citation ("Blabla et al." in `data.md`)
- [ ] Exposure figure `(PLACEHOLDER)` → `\ref{fig:...}`
- [ ] "Appendix Table 1 PLACEHOLDER" → `\ref{tab:appendix_samples}`
- [ ] Keys used in the draft but **missing in `references.bib`**: `eurostat`, `Eurostat`, `ENTSOG`, `GlobalClimateEnergy` (use `copernicusc3sGlobalClimateEnergy2026`). Also needed: ERA5 daily statistics, Eurostat `nrg_bal_peh` / `nrg_inf_epc` / `nrg_cb_gasm`, investing.com prices, ECB rate, L&K 2026. (ENTSO-E, NESO, EPİAŞ keys exist.)
- [ ] HDD check table (`output/tables/checks/hdd_cdd_daily_vs_c3s.csv`) → appendix

### C.4 Data items still open (they block numbers in the text, not the writing)

- [ ] Crisis period K_t (needed for the sample paragraph)
- [ ] MLT: no daily data (highest G and Cap)
- [ ] CYP after Jun 2022
- [ ] CHE G = 0
- [ ] NLD coverage gap after 2021; MKD and AUT gaps to Ember
- [ ] CZE flow vs Eurostat (0.65 vs 0.97)
- [ ] Load and cross-border flows download (demand, net imports)
- [ ] Rebuild `tab_exposure_by_country` / `tab_summary_stats` with Cap_i and daily CI; build the daily summary table

### Proposed structure for the section

1. Sample and panel structure (daily main, monthly comparison)
2. Outcome: daily CI (construction, validation) → monthly Ember → mechanism outcomes → caveats
3. Gas dependence G_i and switching capacity Cap_i
4. Russian dependence E_i: the network solve (details in the appendix)
5. Prices, marginal costs and the gas–coal switch
6. Weather and controls
7. Data quality and limitations
8. Descriptive statistics
