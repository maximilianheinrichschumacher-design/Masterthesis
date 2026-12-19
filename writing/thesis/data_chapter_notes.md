# Data chapter: writing notes

Rebuilt 10 Dec 2026 for the current design (main part: gas dependence G_i and switching capacity Cap_i in the 2022 crisis; part 2: Russian dependence E_i beyond the price shock; daily data). Sources: `docs/decisions_log.md`, `docs/planning/thesis_outline.md`, the build scripts in `code/2_build/`, the daily panel (`data/processed/daily_panel.rds`, 119,936 × 54) and the monthly panel (`final_panel.rds`, 4,840 × 87). All numbers come from these files as of 10 Dec. Re-check them if a build script is rerun.

The empirical strategy itself goes to `methods_chapter_notes.md` §4. Prices and marginal costs are written up in detail in `methods_chapter_notes.md` §3.4; section 5 below is the short version for this chapter.

Rule of thumb: the main text says *what* and *why*. Every *how exactly* (border points, conversion factors, fill rules, mapping tables) goes to the data appendix with a pointer to the code.

---

## 0. Structure (about 10–14 pages)

| § | Section | Length | Status of the data |
|---|---|---|---|
| 3.1 | Sample and panel structure (daily and monthly) | ½–1 p | ✅ (MLT missing daily, CYP ends Jun 2022) |
| 3.2 | Outcome: carbon intensity of generation, daily and monthly; mechanism outcomes | 2 p | ✅ |
| 3.3 | Gas dependence G_i and switching capacity Cap_i | 1½ p | ✅ (CHE G open) |
| 3.4 | Russian dependence E_i: the gas network solve | 3–4 p | ✅ |
| 3.5 | Prices, marginal costs and the gas–coal switch | 1½ p | ✅ |
| 3.6 | Weather and other controls | 1 p | ✅ |
| 3.7 | Data quality and limitations | 1 p | — |
| 3.8 | Descriptive statistics and figures | 1–2 p + figures | summary table still to build |

Order of the argument: what is observed (3.1–3.2) → what differs between countries before the war (3.3–3.4) → what changes over time for all (3.5) → what is held fixed (3.6).

---

## 3.1 Sample and panel structure

**What to say**
- **Two panels.** The main analysis uses a **country × day** panel, 1 Jan 2015 – 31 Dec 2024. A **country × month** panel (Ember) is kept for the comparison of short and medium run and for robustness.
- **Why daily** (decision 7 Dec): the price shock works through short-run dispatch. Gas becomes dearer than coal on single days or weeks, and plants switch within days. Monthly data average this out and leave 12 observations a year (L&K 2026 use daily data for the same reason). Daily data also allow day fixed effects that absorb the common price shock.
- **Countries:** 36 in the monthly panel (EU-27 + NOR, CHE, GBR, TUR, SRB, BIH, MNE, MKD, XKX). Main sample 35 (XKX out: Ember data start 2022, only 2 pre-war months).
- **Daily panel:** 119,936 country-days, 34 of the 35 main-sample countries plus XKX.
  - **Malta is not in the daily data:** ENTSO-E has no generation data for Malta in any year 2015–2024. ⚠️ Open: alternative source, or Malta in the monthly analysis only. Matters, because MLT has the highest G (0.86) and Cap (0.81).
  - **Unbalanced** (decision 2, 10 Dec: series of different length are no reason to drop a country; the same regressions run on several samples):

| Country | Daily data | Reason |
|---|---|---|
| HRV | from 1 Jan 2019 | ENTSO-E data start |
| BIH | from 27 Feb 2017 | ENTSO-E data start |
| SRB | from 22 Dec 2016 | ENTSO-E data start |
| MKD | from 9 May 2016 | ENTSO-E data start |
| CYP | until 9 Jun 2022 | ENTSO-E reporting stops (alternative source searched) |
| XKX | 22 Aug 2021 – 31 Dec 2022 | not in the main sample |
| LTU, MNE, ROU, SWE | from 4 Jan 2015 | first days missing |
| all others | 1 Jan 2015 – 31 Dec 2024 (3,653 days) | |

- **Days are UTC calendar days** (ENTSO-E time stamps are UTC). Name it in a footnote: for continental Europe the day boundary is 1–2 hours off local midnight.
- **Coverage within days:** 99.7 % of country-days have 24 hours of data (`complete`). 1,036 days have fewer hours, mostly at the start of a series. Flag `hours` in the panel.
- Time-invariant country variables (G_i, Cap_i, E_i, other pre-war shares) are merged onto every day.

---

## 3.2 Outcome: carbon intensity of electricity generation

### 3.2.1 Daily CI (main outcome, decision 7 Dec)

**Definition**

  CI_it = Σ_f EF_{i,m(t),f} · gen_itf / Σ_f gen_itf   (gCO2e/kWh)

- gen_itf: daily net generation of country i by fuel f (TWh), from hourly or quarter-hourly data.
- EF: **Ember's lifecycle emission factors** per country, month and fuel, so that the daily CI is on the same basis as Ember's monthly CI.

**Generation data** (`1_download/14`–`16`, `2_build/26_daily_ci.R`)

| Country | Source | Resolution |
|---|---|---|
| 33 countries | ENTSO-E Transparency Platform, Actual Generation per Production Type (A75) | 15–60 min |
| Türkiye | EPİAŞ transparency platform (licensed + unlicensed), Ember's source for TUR | hourly |
| Great Britain | NESO historic generation mix (ENTSO-E has no GB data after Brexit) | 30 min |

- Energy per time step = MW × step length, summed to UTC days. Pumped storage, batteries and all consumption columns are excluded (Ember: hydro excludes pumped hydro).
- GBR = Great Britain only (no Northern Ireland), about 0.88 of Ember's UK generation.

**Mapping ENTSO-E production types → Ember categories** (decision 1, 10 Dec; appendix table)
- Named types follow Ember's methodology: oil, coal-derived gas, waste, oil shale, peat → other fossil; geothermal, marine, "other renewable" → other renewables; biomass → bioenergy.
- ENTSO-E **"Other"** is generation the operator did not assign to a fuel. In 2017–19 it equals the gap between Ember and ENTSO-E in exactly one fuel in most countries, which shows how Ember allocates it. The daily CI follows Ember:
  - ITA: 55.0 TWh/yr (22 % of generation) = the gas gap → gas (gas-fired combined heat and power, CHP).
  - SWE: 8.5 TWh/yr = the bioenergy gap → bioenergy (biomass CHP).
  - NLD: 35.5 TWh/yr (33 %), Ember uses CBS data: split by the 2017–19 gaps → gas 0.61, hard coal 0.13, bioenergy 0.12, other renewables 0.09, other fossil 0.05.
  - BEL, SVK, LVA, LTU, HUN, SRB and all others → other fossil (equals the gap where "Other" is large enough to check).

**Validation** (`output/tables/checks/daily_ci_vs_ember.csv`, figure `country_daily/daily_ci_check.pdf`): daily CI summed to months against Ember's monthly CI.
- 24 of 35 countries within ±2 g/kWh on average, correlation ≥ 0.99.
- Larger gaps: MKD +74, NLD +71, XKX +50, CYP +31, ITA +17, AUT +15, DEU −13, CHE −37 g/kWh.
  - NLD: ENTSO-E records only 91 % of Dutch generation (small solar and wind missing); the gap grows after 2021 with solar expansion. ⚠️ Matters for the crisis years, NLD has the highest G among large countries.
  - CHE: ENTSO-E reports only part of Swiss generation (correlation −0.10). CHE has G = 0 anyway.
  - MKD, AUT: not caused by "Other" (unchanged by the mapping); cause open.
- What to say: the daily CI reproduces Ember's monthly CI for most countries; for the others the country × month fixed effects absorb level differences, but trends in coverage (NLD) do not drop out → robustness without these countries.

**Properties of the outcome (keep from the old notes, still true)**
- Ember's factors are **lifecycle** factors (upstream methane, supply chain, construction), CO2e over 100 years, and **constant over time** per country and fuel (e.g. gas DEU 459, ESP 524, NLD 428 g/kWh in every year; bioenergy 230, other fossil 700). Checked 18 Nov.
  - Consequence: CI measures the **fuel mix with fixed weights**. It does not pick up efficiency changes, plant-level differences or changes in upstream methane (e.g. more US LNG). Turn this into an advantage: the outcome isolates fuel switching, which is the channel the thesis is about. Name the rest as a limitation.
- Measurement error: average factors per fuel, not plant-level. If the least efficient plants of a fuel run last in the merit order, marginal changes happen at plants dirtier than average, so changes in CI are understated. The direction of the level bias is ambiguous; with fixed factors it enters changes only through the mix and is absorbed by country fixed effects unless the within-fuel composition shifts differently by G or Cap.
- Lifecycle vs. direct: **decided 26 Nov not to build a direct-combustion CI.** Limitation: lifecycle factors make gas relatively dirtier than direct factors, so coal–gas switching shows up slightly smaller.
- Production-based: imports of electricity are not counted. ~~Consumption-based CI decided against (26 Nov)~~ revised 11 Dec (way 2): consumption-based CI as second outcome, built 16 Dec (`2_build/28_daily_load_flows.R` §4b): imports valued at the direct neighbour's daily CI. Descriptives in `3_describe/39` §7 (`tab_ci_gen_vs_cons`, `ci_gen_vs_cons_pre/_change/_series`, `numbers_for_text_ci_cons.csv`): cross-country correlation 0.97 pre-war, mean absolute gap 37 g/kWh; largest gaps SVK +146, CHE +137, AUT +103, LVA +97 / EST −100, MKD −70. ⚠️ Placeholders: imports from outside the panel (UKR, BLR, RUS, ALB, MDA, MLT) not valued (LTU 28 % of supply, LVA 10 %, FIN 8 %, HUN 7 %, EST 6 %, MNE 5 %); neighbour's incomplete days → its monthly CI.
- Other fossil = 700 g/kWh also for oil shale (EST) and peat (FIN, IRL), whose direct emissions are higher. Follows Ember; name it.

### 3.2.2 Monthly CI (Ember, comparison and robustness)
- `ci_gen`, Ember Monthly Electricity Data, "Total generation" row; mostly ENTSO-E and national statistics.
- Ember's CSV uses a decimal comma; read naively, values were off by up to a factor of 1,000 (fixed 11 Nov, Step 3 of the cleaning log).
- Missing fuels set to 0 where total generation exists (flag `gen_zero_filled`).

### 3.2.3 Mechanism outcomes (decided 7 Dec)
- (a) **Exact decomposition** of daily CI into source contributions EF_if · share_ift (coal, gas, oil and other fossil, nuclear, hydro, wind + solar, bioenergy and other); the coefficients add up to the CI effect. Built from `daily_generation.rds`.
- (b) **Volumes** per source group in % of the mean daily pre-war generation (shows whether gas is replaced by coal, by imports or by lower demand).
- (c) **Log coal generation** (comparison with L&K 2026).
- ⏳ Demand and net imports: ENTSO-E actual load and cross-border flows (`1_download/17_entsoe_load_flows.py`), download running.

---

## 3.3 Gas dependence G_i and switching capacity Cap_i

Both are measured before the war (mean 2017–2019) and are fixed per country. Base period: three years smooth weather, hydro and storage years; it stops before COVID (2020) and before the 2021 price rise and Gazprom's low storage filling (anticipation).

### 3.3.1 G_i: gas share of generation
- **Source: Eurostat `nrg_bal_peh`** (gross electricity production by fuel): gas over total, 2017–2019 summed (decision 26 Nov).
- Why not Ember: Ember leaves out fuels or classifies them differently: SRB gas 0.01 vs. 0.67 TWh in Eurostat; GRC counts oil-fired island plants as gas (38.5 % vs. 29.1 %).
- Ember only where Eurostat has no data: **CHE** (flag `gen_share_from_ember`).
- Footnote: Eurostat is gross, Ember net generation; shares are almost unaffected.
- **Distribution (35 countries):** mean 0.18, median 0.12. Highest MLT 0.86, NLD 0.53, IRL 0.51, ITA 0.47, LVA 0.41, GBR 0.40. Near zero: CHE, CYP, MNE, BIH, SWE, EST.
- ⚠️ Open: **CHE G = 0** in Ember (likely missing, not a true zero; Swiss gas power is small, about 1–2 %). Check BFE statistics, or state it and test without CHE.

### 3.3.2 Cap_i: switching capacity (decision 8 Dec, built 10 Dec)
- **Definition:** capacity of all fossil plants dirtier than gas over total net capacity, Eurostat `nrg_inf_epc`, mean 2017–2019:

  Cap_i = (C0000 + P1000 + O4000 + SF_LF + SF_G3000 + SF_LF_G3000) / TOTAL

  = single-fuel coal and manufactured gases + peat + oil + the multi-fuel categories that can burn solid fuels. Oil shale (EST) sits in the multi-fuel categories. Liquid + gas units (LF_G3000) are not included.
- **Why this broad** (and broader than L&K 2026, who count hard coal and lignite only): the outcome is CI, not coal generation; every switch from gas to a dirtier fuel raises it.
- **Why the multi-fuel categories:** several countries report their coal plants there (ITA, CZE, HUN, IRL), so coal-only C0000 is near zero for them. Name: multi-fuel solid/gas units can also burn gas and sit on both sides; kept, since switching inside a plant is also switching.
- **GBR and CHE** have no Eurostat values: filled from ENTSO-E installed capacity per production type 2017–2019 with the same rule (hard coal, lignite, coal-derived gas, oil, oil shale, peat over all types; flag `cap_from_entsoe`). GBR 0.11. CHE 0: ENTSO-E lists only hydro and nuclear, and Switzerland has no coal, oil or peat plants.
- **Check for the text:** ENTSO-E vs. Eurostat for the 31 countries with both: correlation 0.971, mean difference −0.004 (largest gaps HRV +0.13, CZE −0.12, MKD +0.11).
- **Distribution:** mean 0.26, SD 0.24. Highest CYP 0.84 and MLT 0.81 (oil-fired islands), EST 0.75, POL 0.72, CZE 0.60, SRB 0.53, BIH 0.48, MKD 0.45. Zero or near zero: BEL, CHE, NOR, LVA, LUX, LTU.
- **G and Cap are nearly uncorrelated:** cor(G, Cap) = −0.04 (the old solid-fuel measure: −0.39). Countries above the median in both (G > 0.12, Cap > 0.21): GRC, HUN, MKD, MLT, ROU, TUR. That is the cell that identifies β3; say that it is small.
- Old measures kept for comparison: `solid_cap_share_pre` (without peat-only and oil-only), `coal_cap_share_pre` (coal-only).

---

## 3.4 Russian dependence E_i (part 2)

### 3.4.1 Definition and logic

E_i = RU_i × G_i

- RU_i = Russian share of the country's gas **supply** (production + imports − exports, storage-adjusted), averaged over 2017–2019.
- Interpretation: the share of the power system's output that depended on Russian gas before the war.
- **Role in the current design:** G_i × crisis is already in the model (the common price shock hits all gas users). E_i × crisis therefore measures only the Russian part: two countries with the same gas dependence but different Russian shares. Say this here in one sentence; the equation goes to the methods chapter.
- Why the product: EST has RU = 1.00 but G = 0.005 (no gas power to lose); IRL has G = 0.51 but RU = 0.02 (price shock, no supply loss).
- Why the power-sector gas share rather than gas in total energy: the outcome is the electricity mix.
- E_i is an **assigned dose**, not the realised loss (HUN, AUT, SVK kept receiving Russian gas). The monthly realised share (`ru_sup_flow_m`, trailing 3 months `ru_sup_flow_r3`) is in the monthly panel for the descriptives.
- Standardised versions (`exposure_flow_std`, mean 0 / SD 1 on the main sample) for "per SD" coefficients.

### 3.4.2 The problem with Eurostat's indicator (motivation paragraph)
- Gas mixes in pipelines, hubs and storage; molecules cannot be traced. A country buying "German" or "Austrian" gas was largely buying Russian gas one or two steps upstream.
- Eurostat `nrg_ind_idogas` has three problems:
  1. **Declared origins**: imports declared "not specified" count as non-Russian. **Austria declares no origins, so Eurostat shows 0 %**, although Austria was a main entry point (Baumgarten). The flow method gives 82 %. The error spills over to Austria's customers.
  2. **One transit step only**: SVN imports 88 % "from Austria" and gets only its 12 % direct Russian imports. Eurostat supply formula 0.22, flow method 0.89.
  3. **Concept**: the methodology note (29 Sep 2022) describes a share of supply, but the published values replicate as the share of **imports** (mean gap 0.8 pp vs. 7.7 pp for the supply formula, 2017–19). Ends in 2020; no monthly version.

### 3.4.3 The flow-based network solve
Eurostat's own accounting logic, applied to **physical cross-border flows** and solved for the whole network at once (`2_build/21_gas_network.R`).

*Notation (one period; quantities in mcm summed over the period)*

| Symbol | Meaning | Data |
| --- | --- | --- |
| c, j = 1…N | **nodes**: European countries that receive gas | IEA GTF |
| sources | not a node. **Russian**: Russia, Belarus, Russian LNG. **Non-Russian**: Norway, Algeria, Libya, Azerbaijan, Iran, other LNG | IEA GTF, Eurostat (LNG) |
| F_{j→c} | physical flow from j into c | IEA GTF, ENTSOG for gaps |
| M_c = Σ_j F_{j→c} | gross imports | |
| X_c | gross exports | |
| P_c | domestic production | Eurostat nrg_cb_gas / nrg_cb_gasm |
| W_c, J_c | storage withdrawal / injection | Eurostat nrg_cb_gasm (STK_CHG_MG) |
| Φ_c = M_c + W_c | pool of foreign gas | |
| π_c | Russian share of gas withdrawn from storage | earlier solves |
| s_c | Russian share of c's foreign-gas pool (unknown) | |

*Assumptions (state them; each is a modelling choice)*
1. **Proportional mixing**: all foreign gas entering a country mixes into one pool (exception: three corridors, 3.4.5).
2. **Exports come from foreign gas first**: domestic production stays in the country (as in Eurostat's methodology).
3. **Injections have the supply mix**.
4. **Storage memory**: gas withdrawn in month t carries the Russian share of the injections in t−12 … t−1.
5. **Origin = first source outside the network**: Ukraine is a node (its exports were 99.6 % Russian 2017–19).

*Step 1: re-export ratio.* r_c = min(Φ_c, X_c) / X_c (0 if X_c = 0). r_c < 1 for net exporters (e.g. NLD): the excess is domestic gas with Russian share 0.

*Step 2: Russian-content balance per node.*

  **Φ_c · s_c = F_{RU→c} + π_c · W_c + Σ_j F_{j→c} · r_j · s_j**

One linear equation per country, each depending on its neighbours (and back: AUT ↔ DEU, CZE ↔ DEU, SVK ↔ HUN), so solved **simultaneously**.

*Step 3: matrix form.* A_{cj} = F_{j→c} · r_j / Φ_c, b_c = (F_{RU→c} + π_c · W_c) / Φ_c:

  s = A s + b  ⇒  **s = (I − A)⁻¹ b**

- Leontief structure: (I − A)⁻¹ = I + A + A² + … adds the Russian content arriving after 1, 2, 3, … transit steps. **Eurostat stops after the first term.**
- Unique solution because every country consumes part of its pool (column sums of A below one; Hawkins–Simon). Solved with `solve(diag(n) - A, b)`.
- A withdrawal without injection history carries the country's own current mix (W_c/Φ_c added to A_cc).

*Step 4: supply share (what enters E_i).*

  **RU_c = s_c · (Φ_c − X_c) / (Φ_c − X_c + P_c)**  if Φ_c > X_c, else **0** (net exporter).

Without storage this is exactly Eurostat's documented supply formula, with s_c from the full network.

*Step 5: storage over time.* Months are solved one after another from 2008; π_{c,t} = Σ_{τ=t−12}^{t−1} J_{c,τ} · RU_{c,τ} / Σ J_{c,τ}. Without storage, AUT and SVK became net exporters in winter, got RU = 0 and passed their stored Russian gas on as non-Russian. Storage data checked against IC_OBS = IPRD + IMP − EXP − STK_CHG_MG (AUT Jan 2017: 1,572 vs. 1,574 mcm). Missing = no storage (CHE, BIH, UKR outside 2020–22, GBR after Oct 2020).

*Step 6: aggregation.* For any period, flows and production are summed first, then the network is solved once (not an average of monthly shares). **Main exposure:** RU_i = mean of the annual solves 2017, 2018, 2019.

*Toy example for the text* (three countries, no storage):
- Austria-like A: imports 80 from Russia + 20 from Norway, production 10, exports 10 to S and 40 to I.
- Slovenia-like S: imports 10 from A.
- Italy-like I: imports 40 from A + 60 from Algeria, production 5.

| | Flow method | Eurostat, A declares origins | Eurostat, A declares "not specified" (actual case) |
| --- | --- | --- | --- |
| A | s_A = 0.80, RU_A = 0.80 · 50/60 = **0.67** | ≈ 0.67 | **0** |
| S | RU_S = **0.80** | 0.73 | **0** |
| I | s_I = 0.32, RU_I = 0.32 · 100/105 = **0.30** | ≈ 0.28 | **0** |

Points: (1) the declared-origin problem in A spreads to all its customers; (2) Eurostat dilutes the transit country's content with its own production; (3) with longer chains Eurostat's one-step rule drops the Russian content, the inverse keeps it.

*Eurostat's formula* (for the comparison paragraph): num_C = M_{RU,C} + Σ_j M_{j,C} · M_{RU,j} / (P_j + M_j); import share = num_C / M_C (published); supply share = num_C · (M_C − X_C)/M_C / (M_C − X_C + P_C) (methodology).

*Main text vs. appendix:* main text = assumptions 1, 2, 5, the balance equation, s = (I − A)⁻¹ b, the supply share, one sentence on storage, the toy example. Appendix = r_c, storage equations, aggregation, corridors, data fills.

### 3.4.4 Data
- **IEA Gas Trade Flows**: monthly physical flows by border point, mcm, Oct 2008 – Aug 2026 (`Export_GTF_IEA_202608.xlsx`, downloaded 11 Nov 2026).
- **ENTSOG** physical flows fill IEA gaps from 2021 only (API serves the last five years), so they do not touch the 2017–19 exposure. kWh → mcm per point, else median 0.0895 mcm/GWh.
- Remaining gaps: mean of the same calendar month in the two previous years. Imputed share of gas entering the 35 sample countries in 2017–19: **2.2 %** (1.9 imputed + 0.3 Isaccea fill); 2019 5.5 %, 2020 9.8 %. Table `tab_flow_coverage_year/_country.tex` (`3_describe/36_flow_coverage_tables.R`).
- **Eurostat** `nrg_cb_gasm` (monthly production, stock change), `nrg_cb_gas` (annual). All Eurostat tables frozen (`get_eurostat_frozen()`, `data/raw/eurostat/`); footnote.

### 3.4.5 Sources and special cases (one paragraph + appendix table)
- Russia and Belarus = Russian; Ukraine = transit node.
- **LNG** split with Eurostat's annual Russian share of LNG imports (`nrg_ti_gas`, G3200). Fact for the descriptives: BEL, FRA, ESP imported more Russian LNG after 2022 (BEL 28 % of LNG imports in 2019 → 46 % in 2024).
- Three corridors treated route-specifically (gas does not mix with the country's pool): Kaliningrad transit removed from LTU (74 % → 50 %, Eurostat 51 %); TurkStream TUR → BGR counted as Russian from 2020 (monthly series only); Kipi TUR → GRC counted as Azerbaijani (GRC 58 % → 52 %).
- **Isaccea** (UKR → ROU) recorded as 0 instead of missing in five months of 2017–19 while Negru Vodă carried 700–1,500 mcm: filled with Negru Vodă × 1.046. ROU exposure 0.007 → 0.027.
- **Fallbacks to Eurostat** (flag `ru_flow_filled`): LVA, EST (Baltic flow data unreliable), MLT, NOR, BIH. AUT's Eurostat exposure takes the flow value (`ru_eurostat_filled`).
- **Structural zeros**: CYP, MNE (and XKX) have no gas grid and no gas use before 2022: E = 0 (`exp_zero_flag`).
- Net exporters: RU = 0 (DNK in the base period, NOR).

### 3.4.6 Validation against Eurostat
- Exposure correlation flows vs. Eurostat (same supply concept), 34 countries: **0.993**.

| Country | RU flow | RU Eurostat | Reason |
| --- | --- | --- | --- |
| AUT | 0.82 | 0 published → filled | origins not declared |
| SVN | 0.89 | 0.22 | Austrian transit, one-step limit |
| HRV | 0.55 | 0.34 | transit via SVN/HUN |
| DEU | 0.60 | 0.46 | "not specified" imports |
| SWE | 0.18 | 0.03 | via DNK/DEU |
| CZE | 0.65 | 0.97 | ⚠️ to explain |

- Main measure = flows; Eurostat = robustness (flows cover CHE, fix AUT, handle multi-step transit).
- Figure: flow vs. Eurostat scatter with 45° line (`3_describe/34_russian_exposure_figures.R`, `ru_share_flows_vs_eurostat`).

### 3.4.7 Distribution of E_i (35 countries)
- Mean 0.060, SD 0.084. Exact zeros: CHE, CYP, DNK, MNE, NOR; near zero: MLT, SWE, BIH, EST.
- Top: LVA 0.41 (Eurostat fallback, RU = 1, G = 0.41), HUN 0.20, ITA 0.19, GRC 0.16, MKD 0.15, TUR 0.13, AUT 0.12, HRV 0.11, DEU 0.08, SVK 0.08.
- Two sources of variation: high RU but little gas power (FIN, BGR, SVK, CZE, EST) vs. much gas power but little Russian gas (NLD, IRL, GBR, ESP, MLT).
- Correlations: cor(G, E) = 0.29, cor(E, Cap) = −0.26. So part 2 has variation in E beyond G, which is what β4 needs.
- LVA is by far the largest; leave-one-out will show whether it drives results.

---

## 3.5 Prices, marginal costs and the gas–coal switch (short version; details in `methods_chapter_notes.md` §3.4)

- **Prices** (as L&K 2026): daily closes of the ICE Dutch TTF front-month gas future (EUR/MWh), API2 CIF ARA front-month coal (USD/t) and EU emission allowances (EUR/t), investing.com, 2015–2024. API2 converted with the ECB USD/EUR reference rate of the same day. Days without a quote: last close carried forward, flagged (`*_filled`).
- **Marginal cost** per fuel and country: MC_{f,i,t} = (p_{f,t} + η_f · p^{EUA}_t) / ρ_{f,i} (L&K eq. 1). η gas 0.2008, hard coal 0.3382 tCO2/MWh_th; coal 6,000 kcal/kg NAR = 6.978 MWh_th/t. TTF not converted from gross to net calorific value (as L&K; name it). Lignite not in the formula.
- **Efficiencies ρ**: Eurostat electricity-only plants 2017–19 (if ≥ 50 % of the fuel's power and ≥ 1 TWh/yr), else L&K country value, else L&K mean (`2_build/23_efficiency.R`).
- **Switch** gas_dearer_it = 1(MC_gas > MC_coal) (L&K eq. 2); **spread** = MC_gas − MC_coal (EUR/MWh_el).
- **Numbers:** share of country-days with gas dearer than coal: 2015 100 %, 2016 88 %, 2017 75 %, 2018 88 %, **2019 16 %, 2020 3 %**, 2021 58 %, **2022 98 %**, 2023 32 %, 2024 32 %. Spread median +2 EUR/MWh_el, max +582. That 2022 is almost constant is the reason the mechanism design needs the within-year variation and the main design the crisis comparison (methods chapter).

---

## 3.6 Weather and other controls

### 3.6.1 Daily weather (decision 8 Dec, built 10 Dec; `2_build/27_weather_daily.R`)

| Variable | Source | How daily |
|---|---|---|
| Wind (onshore, 6 MW turbine, 135 m hub height), solar PV capacity factors | Copernicus C3S `sis-energy-global-reanalysis`, country level | published daily |
| HDD, CDD | ERA5 daily mean 2 m temperature, 0.25° grid (`derived-era5-single-levels-daily-statistics`) | rebuilt with the C3S definition, then weighted to countries |
| Precipitation (IWP, hydro-capacity weighted) | C3S, monthly only | monthly value on every day of the month |

- **Degree days:** C3S definition (Product User Guide, "Electricity and Energy Demand Models" 2.1, https://confluence.ecmwf.int/x/rGYEJQ): HDD = 18 − T if T < 15 °C, CDD = T − 21 if T ≥ 24 °C, T = daily mean per grid cell. Weight per cell = C3S country mask (area share in the country) × C3S population weight. Why per cell: degree days of an average temperature are not the average of degree days.
- **Check:** daily values summed to months vs. monthly C3S HDD/CDD, 36 countries × 120 months: correlation 1.000, mean difference below 0.1 degree days (`output/tables/checks/hdd_cdd_daily_vs_c3s.csv`). One sentence in the text, table in the appendix.
- **IWP stays monthly:** C3S does not disaggregate it ("disaggregating n-month accumulations to a daily scale would be artificial", https://confluence.ecmwf.int/x/3WYEJQ); hydro depends on rain over past months. 0 for countries without hydro (DNK, EST, HUN, NLD, MLT, CYP, XKX; flag `precip_zero_fill`): by construction, not missing.
- One sentence plus a footnote with dataset names and turbine spec; no API requests in the text.

### 3.6.2 Pre-war country characteristics (robustness, interacted with time)
| Variable | Definition | Source |
| --- | --- | --- |
| `coal_share_gen_pre` | coal share of generation | Eurostat nrg_bal_peh |
| `ren_share_gen_pre` | renewables share | same |
| `coal_share_ru_pre` | Russian share of coal imports (EU coal import ban Aug 2022 is a separate shock) | Eurostat nrg_ti_sff |
| `oil_share_ru_pre` | Russian share of oil imports | Eurostat nrg_ti_oil |

### 3.6.3 Policy indicators (hand-coded; robustness)
- `iberia_cap`: Iberian gas price cap for power, ESP and PRT, Jun 2022 – Dec 2023. Robustness: drop ESP, PRT (and GRC, which also capped prices) as L&K do.
- `ets` (EU ETS coverage; GBR UK ETS from 2021 is coded 0, name it), `eu27`, `pipeline_ru`, `pipeline_ru_ukr`.
- Sources in `docs/sources.md` (exact URLs still TODO).

---

## 3.7 Data quality and limitations (one subsection)

1. CI = fixed lifecycle factors × fuel mix: captures fuel switching only, not efficiency or upstream methane (more LNG after 2022 is *not* captured).
2. Production-based CI; electricity imports not counted.
3. Daily coverage: ENTSO-E misses small plants (NLD 91 % of generation, gap growing with solar), CHE poorly covered, MKD and AUT unexplained gaps to Ember; robustness without these countries.
4. Missing in the daily data: MLT entirely, CYP after Jun 2022, MNE 49 and BIH 2 days with zero reported generation (CI missing).
5. ENTSO-E "Other" allocated following Ember; NLD split by pre-war shares (fixed over time).
6. Flow data: imputation mainly 2019–2020 (2.2 % of base-period volume), Baltic and small countries from Eurostat, full mixing except three corridors; Russian LNG from annual declared origins.
7. E_i is the assigned dose, not the realised loss.
8. Cap_i: multi-fuel units counted as switching capacity although they can also burn gas; GBR and CHE from a different source.
9. Days in UTC, not local time.
10. High net electricity imports in some countries (LUX 79 % of demand, LTU 73 %), so their generation CI says little about consumption.

---

## 3.8 Descriptive statistics and figures

**Numbers to quote (daily panel, 35 countries, 2015–2024; 16 Dec: from `output/tables/descriptives/numbers_for_text_daily.csv`, `3_describe/39_daily_data_chapter.R`, complete days only: 119,527 of 119,936 country-days)**
- Daily CI: mean 348, median 311, SD 241, min 0, max 1,089 g/kWh.
- Generation-weighted CI of all countries by year: 2015 355 · 2016 345 · 2017 351 · 2018 338 · 2019 305 · 2020 282 · 2021 297 · **2022 311** · 2023 264 · 2024 241 g/kWh. So 2022 interrupts the falling trend (+14 on 2021) and the fall resumes in 2023 (figure `ci_by_year`).
- Gas dearer than coal (mean share of days over countries): 2015 100 % · 2016 88 % · 2017 75 % · 2018 88 % · 2019 16 % · 2020 3 % · 2021 59 % · **2022 98 %** · 2023 32 % · 2024 32 % (figure `switch_by_year`).
- G_i and Cap_i: correlation −0.38; medians 11.0 % / 18.8 %; above both medians only IRL, GRC, TUR, HUN, ROU, MKD (figure `g_vs_cap`).
- Country examples, CI 2017–19 → 2022 → 2023: POL 881 → 797 → 714; DEU 445 → 436 → 382; ITA 392 → **406** → 350; BGR 513 → **543** → 401; NLD 515 → 462 → 408; GRC 583 → 395 → 343; ESP 283 → 211 → 158; HUN 313 → 254 → 227; CZE 544 → 501 → 454; AUT 151 → 139 → 96.

**Tables**
- Table 1: data sources (variable, source, frequency, coverage) from `docs/sources.md`.
- Table 2: country characteristics: G_i, Cap_i, RU_i, E_i, daily CI 2017–19 / 2022 / 2023, net imports, share of 2022 days with gas dearer, usable days. ✅ 16 Dec `tab_country_daily.tex` (`3_describe/39_daily_data_chapter.R`). The E_i table `tab_exposure_by_country` (35) stays for part 2.
- Table 3: summary statistics of the daily panel, 2017–19 / 2022 / 2023 (CI, generation, shares, demand, net imports, weather, MC, spread, switch; prices; country variables). ✅ 16 Dec `tab_summary_daily.tex`.

**Figures (exist)**
- `country_daily/daily_ci_all_countries.pdf`: daily CI of all countries, sorted by G (main descriptive figure).
- `country_daily/daily_ci_check.pdf`: validation against Ember (appendix).
- `country_daily/<ISO3>.pdf`: country pages (appendix or online).
- E_i: `exposure_by_country`, `ru_share_vs_gas_share`, `ru_share_flows_vs_eurostat` (`3_describe/34`, `35`); pipeline flow maps (`3_describe/32`) as motivation for the network method.

**Figures (to build, suggestions)**
- ✅ 16 Dec: `g_vs_cap`, `switch_by_year`, `ci_by_year` (`3_describe/39`).

---

## 4. Things to check in your current draft (Overleaf)

- Framing: the treatment of the main part is now G_i and Cap_i; E_i is part 2. The old draft was written for E_i as the treatment.
- Monthly → daily: the outcome is now the daily CI from ENTSO-E × Ember factors; Ember monthly is the comparison.
- Emission factors are constant over time per country and fuel ("varies over time capturing technical developments" is wrong).
- Measurement error: one conclusion (ambiguous in levels), not "overestimates".
- "Blabla et al.": find the plant-level heterogeneity citation.
- s_c formula: replace the one-step version (d_j) with s = (I − A)⁻¹ b and the supply share.
- ENTSOG only from 2021, so it does not affect the 2017–19 exposure.
- Storage is in the network model (since 23 Nov).
- G_i from Eurostat, not Ember.
- Capacity: `solid_cap_share` → Cap_i with peat and oil.
- Weather: daily, degree days rebuilt; no raw CDS request in the text.

## 5. Open items before the chapter is final

- [ ] **MLT** has no daily data: alternative source or monthly only (highest G and Cap)
- [ ] **CYP** after Jun 2022: alternative daily source (you)
- [ ] **MNE** zero-generation days: check whether to treat as missing (they already give CI = NA)
- [ ] **CHE** G = 0 (Ember fallback): BFE data or explicit treatment
- [ ] **NLD** daily coverage gap growing after 2021: robustness without NLD, or note
- [ ] MKD (+74) and AUT (+15) gaps to Ember: cause
- [ ] CZE flow vs. Eurostat gap (0.65 vs. 0.97): explain
- [~] Load and flows: built 16 Dec (`2_build/28_daily_load_flows.R`); Kaliningrad and Luxembourg borders still downloading, then rerun 28, 29, 39
- [x] Table 2 update and Table 3 (daily summary statistics), 16 Dec
- [ ] Policy indicator sources: exact URLs; Ember download date in `docs/sources.md`
