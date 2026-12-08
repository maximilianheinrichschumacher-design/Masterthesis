# Master's Thesis Work Plan

Nov 2, 2026 · @Maximilian

## Key dates and assumptions

Full draft by Feb 26, 2027, submission on Mar 12, 2027, three weeks before the AHK internship starts on 1 April. That leaves two weeks to polish and 15–19 March as the only buffer week.

- You leave for Asunción on 1 April and will be exmatriculated during the stay, so the thesis has to be submitted before you go.
- No COP trip, so the data build starts next week.
- 21 Dec – 3 Jan is off.
- The thesis budget is about 400 hours: roughly 24 h a week after lunch breaks, on Monday, Wednesday, Thursday and Saturday morning. That buys a third writing week and some slack, not new research questions.

To settle this week:

- [ ] Official registration date, deadline, length and format (Prof. Rausch / Prüfungsamt)
- [ ] Ask EnBW early whether 1–2 vacation days in 1–12 March are possible, as a reserve

## Restructuring (3 Dec 2026)

Title stays: *The Carbon Cost of Gas Dependence: Evidence from Europe's 2022 Energy Crisis*. Gas dependence now has two dimensions, and the thesis gets two empirical parts.

**Why.** First tests (3 Dec, exploratory, `code/exploration/`, deleted 8 Dec; in git history up to 53c30d6) found no differential effect of Russian dependence (E_i × crisis) on carbon intensity. Exposed countries cut gas generation a little but did not raise coal; the most dependent systems had little coal capacity, and the gap was closed by imports and hydro. The literature effect (gas-to-coal switch, Liebensteiner & Kimani 2026) runs through the common price and coal capacity, which the month fixed effects absorb. The restructuring follows the research question (carbon cost of *gas* dependence), not the search for a significant result; the Russian results stay in the thesis.

**New structure of the empirical part**

1. **Main part: gas dependence × fuel prices.** Dependence on gas as a fuel (G_i, pre-war gas share of generation) and switching capacity (Cap_i, coal capacity share) interacted with the relative cost of gas- vs coal-fired power over time. Shows the fuel switch and its carbon cost; quantify extra Mt CO2e in 2022–23.
2. **Second part: Russian dependence beyond the price.** E_i (network solve) at the same prices. Existing event study, phase and mechanism results (gas share down, no coal, imports) go here.

**Data chapter:** stays as it is, plus (a) a section on prices and the marginal-cost formula, (b) the capacity variable as a central variable (fill GBR and CHE), (c) G_i described as the main treatment, RU_i as the second dimension.

**Decisions still open (each needs a source and my decision before any estimate)**

| Decision | Options | Source to check |
| --- | --- | --- |
| Frequency | A: monthly Ember outcomes with monthly means of daily prices; B: daily ENTSO-E generation + daily prices | Liebensteiner & Kimani 2026 (daily, ENTSO-E) |
| Option C (hybrid) | Part 1 (price effect) daily with ENTSO-E, only for countries with both gas and coal capacity (ex-ante rule as in L&K Section 3.1, maybe 12–15 countries); Part 2 (Russian dependence) monthly, all 35. Reason: the price effect is identified from short-run (daily) variation, and with trend removal only within-year variation is left (12 months vs ~365 days). Extra effort vs A about 25–30 h. Monthly fallback inside A: share of days per month with MC_gas > MC_coal | L&K 2026 Sections 3.1, 4 |
| Option B details | Daily CI = Σ_f gen_f × EF_i,f / Σ_f gen_f, with Ember's fixed lifecycle factors per country and fuel (in `release_generation_monthly_lower.csv`; constant over time up to rounding; hard coal sits in a row flagged as aggregated). Needs: (1) mapping of ~20 ENTSO-E production types to Ember categories (oil shale, peat, coal-derived gas, waste, pumped storage); (2) coverage check, since ENTSO-E misses small units in some countries; (3) validation: aggregate own daily CI to months and compare with Ember `ci_gen`, flag or drop poor matches; (4) smaller sample (TUR likely missing, Balkans patchy); (5) ENTSO-E API token and hourly download 2015–2024. API access not yet checked | Ember methodology PDF (raw folder 01); ENTSO-E Transparency Platform |
| Price series | TTF front month, API2 CIF ARA front month, EUA (investing.com, as in L&K) vs World Bank monthly (no API2, no EUA) | L&K 2026 Section 3.2; Abrell, Kosch & Rausch 2022 Section 2.3 |
| Marginal cost | MC = (p_fuel + η·p_CO2)/ρ, η gas 0.2008, hard coal 0.3382 tCO2/MWh_th | L&K 2026 eq. (1); IPCC 2006, UBA 2022 |
| Efficiencies ρ | L&K Table A2 (country-year, only 6 countries) vs typical values by technology for all countries | L&K Tables A1/A2; UBA 2022; Quaschning 2024 |
| Price variable | binary 1(MC_gas > MC_coal) as in L&K vs continuous spread vs log ratio | L&K 2026 |
| Price endogeneity | instrument TTF/API2 with Asian LNG (JKM) and Newcastle coal | L&K 2026 (2SRI control function) |
| Long-run trends | how to separate short-run dispatch from structural decline of coal (decide before estimating) | L&K FE structure (year, month-of-year); methods literature |
| Outcome | coal share of fossil generation vs CI vs coal TWh | L&K: coal generation |
| Sample | all 35 vs countries with coal and gas capacity (L&K select 6 by an ex-ante fuel-mix rule) | L&K Section 3.1 |

To do, in order: read both papers in full for the points above; decide the table row by row (log in `docs/decisions_log.md`); get price data; only then estimate. Discuss the restructuring with Prof. Rausch at the December check-in.

## Weekly rhythm

Your calendar now gives the thesis about 24 hours a week after lunch breaks, across four blocks. Thursday's ten hours carry the hardest work (new specifications, writing); Mondays at uni suit reading, data cleaning and meetings; Saturday morning fits one contained task.

| Day | Morning | Afternoon | Evening |
| --- | --- | --- | --- |
| Mon | Sport 7–9, then thesis at uni | Thesis at uni until 15:30 | Spanish 16:15–18, discussion group 18–19:30 |
| Tue | EnBW from 8:00 | EnBW | EnBW until 19:00 |
| Wed | Thesis | Thesis until 15:30 | Spanish 16:15–18 |
| Thu | Sport 7–9, then thesis | Thesis | Thesis until 19:00 |
| Fri | EnBW from 7:00 | EnBW until 16:00 | Spinning 16–18 |
| Sat | Thesis 9–13 | Free | Free |
| Sun | Sport 9–10:30 | Free | Free |

Lunch is 11:45–12:30 every day.

Two rules keep this working: no meetings or admin on Thursdays, and the Saturday block ends at 13:00. On Thursdays, keep the last two hours for lighter work (plots, checks, references) rather than starting a new specification.

## Phase plan

The extra hours buy a third writing week: code freeze moves to 5 Feb, and the full draft stays due 26 Feb. Three check-ins with Prof. Rausch (November, December, January) catch design problems while they are still cheap.

&#91;embedded content: thesis timeline · 9 phases, 3 fixed dates\]

Bars are phases, diamonds are fixed dates; the dashed bar is the Christmas break.

### Set-up · 2–8 Nov

- [x] Meet or email Prof. Rausch: registration, deadline, format; tell him full draft end of February, submission 12 March
- [x] Ask him which specification is the main one (see Exposé fixes, first row)
- [ ] R project with Git; folders raw / clean / code / output; a short data log
- [x] Download Ember monthly data and the Eurostat Russian-share indicator
- [ ] Thursday: build exposure index v1, plot its distribution, fix the country list
- [x] Saturday: settle the title; start the literature bullets

### Data build and reading · 9–27 Nov

- [ ] Week of 9 Nov: Ember outcomes incl. hydro and nuclear; Eurostat gas balance, capacities, Russian coal import shares
- [ ] Week of 16 Nov: weather variables by country-month (likely the fiddliest step)
- [ ] Week of 23 Nov: EU ETS and Iberian-cap indicators; merge, consistency checks, codebook (direct combustion emission factors dropped 26 Nov 2026)
- [ ] Monday reading: Liebensteiner & Kimani (2026) in detail; Callaway, Goodman-Bacon & Sant'Anna on continuous-treatment DiD; Rambachan & Roth (2023)
- [ ] Literature section as bullet points, starting from the exposé
- [ ] Check-in by Nov 27, 2026: exposure distribution and final sample with Prof. Rausch

### Descriptives and first estimates · 30 Nov – 18 Dec

- [ ] Exposure map, raw outcome trends by exposure tercile; draft the data section
- [x] First pass of the main event study and the static spec (exploratory, 3 Dec: no effect of E_i on CI; reference Mar 2017 – Feb 2020 chosen)
- [x] First pass of the mechanism outcomes (exploratory, 3 Dec: gas share down, coal unchanged, imports up)
- [ ] Restructuring (see above): read Liebensteiner & Kimani 2026 and Abrell, Kosch & Rausch 2022 for prices, marginal costs, efficiencies, frequency, trends
- [ ] Saturday 5 Dec (9–13): go through the restructuring table with Claude and decide the open points, one by one; log them
- [ ] Get price data (TTF, API2, EUA; instruments JKM, Newcastle coal if chosen)
- [ ] Fill capacity data for GBR and CHE (Cap_i becomes central)
- [ ] Milestone Dec 18, 2026: descriptives, first event study and the restructured design to Prof. Rausch

### Christmas break · 21 Dec – 3 Jan

- [ ] Off.

### Estimation · 4–22 Jan

- [ ] Week of 4 Jan: main part (gas dependence × fuel prices) on the decided specification; clustered SEs plus wild cluster bootstrap
- [ ] Week of 11 Jan: second part (Russian dependence beyond price): event study, phases, mechanism outcomes on the identical sample, adjusted p-values
- [ ] Quantify the carbon cost (extra Mt CO2e 2022–23) from the main part
- [ ] Only if time allows: daily version with ENTSO-E generation (option B)
- [ ] Week of 18 Jan: Russian-coal control, EU-only and no-Iberia samples; pre-trends, placebo dates, parallel-trends sensitivity
- [ ] Mondays: draft the methods section from the exposé
- [ ] Milestone Jan 22, 2027: main tables and figures; meeting with Prof. Rausch

### Robustness and results · 25 Jan – 5 Feb

- [ ] Leave-one-country-out, alternative exposure measures, alternative base years, extended and restricted samples
- [ ] Write the results and mechanism sections as each analysis is done
- [ ] Milestone Feb 5, 2027: code freeze, no new analyses after this

### Full draft · 8–26 Feb

- [ ] Week of 8 Feb: finish results and mechanisms; limitations
- [ ] Week of 15 Feb: introduction and literature review
- [ ] Week of 22 Feb: conclusion, abstract, one full read-through
- [ ] Milestone Feb 26, 2027: full draft done; send it to Prof. Rausch (if he reads drafts) and one fellow student

### Polish and submit · 1–12 Mar

- [ ] Revise from feedback; check every number in the text against the output files
- [ ] References, appendix, formatting, declaration, replication folder
- [ ] Milestone Mar 12, 2027: print, bind if required, submit

### Buffer · 15–19 Mar

- [ ] Only for what slipped; otherwise Spanish and packing

## Exposé fixes

The exposé is good enough to start from. None of these points blocks the data work, and most just add a variable you would build anyway. They are ordered by importance.

| Gap | Fix | When |
| --- | --- | --- |
| Your headline claim ("beyond the common price shock") is only identified in the robustness spec | Addressed by the restructuring (3 Dec): the price channel is the main part, Russian dependence "beyond price" the second part; ask Prof. Rausch | Set-up → December check-in |
| The EU ban on Russian coal (from Aug 2022) hits gas-exposed coal users and works against switching | Russian coal import share × time as a control, not only as an alternative exposure | Data build |
| The gas price is not common everywhere: Iberian price cap for power from mid-2022; non-EU countries outside the EU ETS | Robustness without Spain and Portugal; EU-ETS membership × time or an EU-only sample | Data build, estimation |
| You name hydro and nuclear shortfalls (French outages, 2022 drought) as an alternative explanation but don't estimate them | Add hydro and nuclear generation to the outcome list | Data build |
| The static spec puts 2020 and the 2021 gas run-up into the baseline, which you avoided by choosing 2019 | Compare 2019 (or 2015–19) with the post period; treat Sep 2021 – Feb 2022 as an anticipation window | Estimation |
| No discussion of what β identifies with a continuous treatment and heterogeneous effects | One paragraph on Callaway, Goodman-Bacon & Sant'Anna; name Rambachan & Roth (2023) as the sensitivity method | Data build (reading) |
| Monthly event-time coefficients from 31 countries will be noisy | Quarterly bins in the main text, monthly in the appendix | Estimation |
| A few high-exposure countries may drive the result | Show the exposure distribution, list the sample, run leave-one-country-out | Data build, robustness |
| "The effect fades" can't be tested if the panel stops in 2024 | Extend to 2025 if the weather data covers it | Data build |

## Side tracks

Spanish, Paraguay prep and PhD letters compete for the same evenings, so each gets a fixed slot instead of "when there's time".

- **Spanish (A2/B1 before Asunción):** your Monday and Wednesday classes carry it. Add 10–15 min of review on class days if it fits. From 15 to 31 March, sprint, with speaking practice over grammar.
- **Paraguay prep:** one Saturday afternoon a month. December: visa documents and insurance. January–February: Erasmus+ paperwork and housing. Packing after submission.
- **PhD reference letters:** ask your referees in November, one short email each. Nothing else on applications until after submission.

## Risks and what to cut

There is only one buffer week, so if you fall more than a week behind, cut scope rather than sleep or sport.

| Risk | Early sign | Response |
| --- | --- | --- |
| Weather data takes longer than a week | Not merged by 20 Nov | Run the main spec without weather first; the fixed effects already absorb seasonality, so weather can come in later |
| Data gaps shrink the sample well below 31 countries | Country list in set-up week | Settle the sample with Prof. Rausch in November, not January |
| Results are null or noisy | Late January | A precise null is a result; write it as one instead of adding new questions |
| Political science courses or exams in February | Unknown yet | Move the code freeze earlier or trim robustness |
| Writing takes longer than planned | Results section not started by 1 Feb | Trim robustness using the cut list below; 1–2 EnBW vacation days in early March |
| Restructuring takes longer than planned | Open decisions not settled by 18 Dec | Stay monthly (option A); drop the daily ENTSO-E version and the price instruments first |

If you need to cut, cut in this order:

1. Alternative exposure measures (pipeline dummy, oil, primary energy)
2. Extended and restricted samples beyond leave-one-out
3. Placebo dates (keep pre-trends and the parallel-trends sensitivity)

Already cut (26 Nov 2026): direct combustion intensity and a consumption-based carbon intensity. Both are named as limitations only.
