# Data chapter: writing notes

Rebuilt 30 Nov 2026 from the repo (`docs/decisions_log.md`, `docs/codebook.csv`, `docs/sources.md`, `code/2_build/21_gas_network.R`, `code/2_build/22_monthly_panel.R`) and the current panel (`data/processed/final_panel.rds`, 4,840 rows × 176 columns). All numbers below come from that panel. Re-check them if the panel is rebuilt.

---

## 0. Suggested structure (about 8–12 pages)

1. Sample and panel structure (½ page)
2. Outcome: carbon intensity of generation, plus mechanism outcomes (1½–2 pages)
3. Treatment: exposure to Russian gas, E_i = RU_i × G_i (4–5 pages, the core of the chapter)
   1. Why this product, and why the power-sector gas share
   2. G_i: pre-war gas share of generation
   3. RU_i: Russian share of gas supply. Why Eurostat is not enough, the flow-based network method, data, special cases
   4. Base period 2017–2019
   5. Resulting distribution and comparison with Eurostat
4. Controls (1 page)
5. Data quality, imputation and limitations (1 page)
6. Descriptive statistics: table plus 2–3 figures (can go to the descriptives chapter)

Rule of thumb: the main text says *what* and *why*. Every *how exactly* (border points, conversion factors, fill rules) goes in a data appendix and refers to the code.

---

## 1. Sample and panel structure

**What to say**
- Country × month panel. Main estimation period Jan 2015 – Dec 2024 (120 months). The panel file runs Jan 2010 – Sep 2026; the extra months are only for descriptives and robustness.
- 36 European countries: EU-27 + NOR, CHE, GBR, TUR, SRB, BIH, MNE, MKD, XKX.
- **Main sample: 35 countries** = flow-based exposure available AND at least 12 months of Ember data in the base period 2017–2019. That drops only **Kosovo (XKX)**: Ember data start Jan 2022, so it has 2 pre-war months. Its entry in 2022 would lift the mean CI of the zero-exposure group from 302 to 400 g/kWh. That is a composition effect, not a treatment effect.
- Main sample: 3,938 country-months in 2015–2024 (unbalanced).
- Unbalanced because some Ember series start late. Months in the base period 2017–2019: BIH 12, HRV 13, LUX 24, TUR 24, all others 36.
- Alternative samples (flags in the panel):
  - `eurostat_sample`: 34 countries (main sample without CHE, which has no Eurostat origin data). Used when the Eurostat exposure is compared.
  - `balanced_sample`: 31 countries with complete data 2017–2024 (no BIH, HRV, LUX, TUR).
- Time-invariant country variables (exposure, pre-war shares) are merged onto every month.

**Why monthly:** the shock is sharp (Feb/Mar 2022 onward; flows via Nord Stream 1 cut in stages until Sep 2022), and monthly data let you control for weather and country × calendar-month seasonality.

---

## 2. Outcome: carbon intensity of electricity generation

**Variable:** `ci_gen`, gCO2e/kWh, Ember Monthly Electricity Data, "Total generation" row.

**What to say**
- Ember compiles monthly net generation by fuel (mostly ENTSO-E and national statistics, Eurostat for gaps) and converts it to emissions with **lifecycle emission factors** per fuel. These include upstream methane, the supply chain and plant construction. All gases are in CO2e over 100 years (GWP100).
- CI = total emissions / total generation = the generation-weighted average of the fuel-specific factors.
- Checked: emissions / generation × 1,000 reproduces Ember's intensity (check 8.11). Note the data issue that was fixed: Ember's CSV uses a decimal comma. Read naively, values were off by up to a factor of 1,000.
- **Important (and your current draft gets this wrong):** the factors **do not change over time**. They differ by country and fuel but are constant across all years (e.g. gas: DEU 459, ESP 524, NLD 428 g/kWh in every year; bioenergy 230, other fossil 700). Checked 18 Nov 2026. A regression of ci_gen on fuel shares gives R² = 0.998.
  - Consequence: **ci_gen measures the fuel mix with fixed weights.** It does not pick up efficiency changes, plant-level heterogeneity or changes in upstream methane (e.g. switching from Russian pipeline gas to US LNG).
  - Turn this into an advantage: the outcome isolates the fuel-switching channel, which is what the thesis is about. Name the rest as a limitation.
- Measurement-error discussion (keep it short; your draft has two contradicting conclusions):
  - Ember uses average factors per fuel and country, not plant-level data.
  - If the merit order (reinforced by the EU ETS) dispatches the least efficient plants of a fuel last, then marginal changes happen at plants dirtier than average, so a change in the mix is **understated**. Put differently: the true change in emissions is larger than ci_gen shows.
  - Conclude that the direction of the bias in levels is ambiguous. With fixed factors, the bias enters the *changes* only through the mix, so it is absorbed by country fixed effects as long as the within-fuel composition does not shift differentially with exposure. Say this rather than "overestimates".
  - Drop the sentence about "1990s coal plants vs. modern" and "gas fixed for 2017": both are not how the data work.
- Lifecycle vs. direct emissions: **decided 26 Nov 2026 not to build a direct-combustion intensity.** Mention it as a limitation: lifecycle factors are higher for gas than direct factors, which makes gas look relatively dirtier, so coal–gas switching shows up slightly smaller than with direct factors (one sentence, with an approximate factor comparison if you have one from Ember's methodology).
- Production-based, not consumption-based: CI is that of generation within the country. Imports of electricity are not counted. A consumption-based CI (flow tracing) was **decided against on 26 Nov**. It is named as a limitation, and the net import share is used as a leakage check in the estimation.

**Mechanism outcomes (same Ember file):** generation and shares by fuel (coal, hard coal, lignite, gas, oil/other fossil, nuclear, hydro, wind, solar, bioenergy), fossil share, coal share of fossil generation (`coal_share_fossil`), total generation, demand, net imports.
- Ember leaves out fuels a country does not use. Missing fuel values are set to 0 where total generation exists (flag `gen_zero_filled`); the sum of sources then equals total generation (check 8.10).
- Hard coal and lignite are split for 29 countries; elsewhere the split is NA, not 0.

**Descriptives to quote:** main sample 2015–2024: CI mean 346, median 313, min 17, max 1,061 g/kWh. Pre-war (2017–19) vs 2023, e.g. POL 879 → 713, DEU 461 → 380, NLD 476 → 268, ITA 375 → 333, HUN 310 → 217.

---

## 3. Treatment: exposure to Russian gas

### 3.1 Definition and logic

E_i = RU_i × G_i

- RU_i = Russian share of the country's gas **supply** (production + imports − exports, storage-adjusted), averaged over 2017–2019.
- G_i = gas share of electricity generation, 2017–2019.
- Interpretation: the share of the power system's output that depended on Russian gas before the war. It is the expected "dose" of the supply shock in the power sector.
- Why the product: a country with 100 % Russian gas but no gas in power (e.g. EST: RU = 1.00, G = 0.005, E = 0.005) cannot switch fuels in power. A country with a lot of gas power but no Russian gas (IRL: G = 0.51, RU = 0.02) faces the price shock but not the supply loss.
- Why the power-sector gas share rather than gas in total energy: the outcome is the electricity mix, and the heating sector's gas use should not enter the dose. (Your draft says this. Keep it but make it one clean sentence.)
- Make clear that E_i is an **assigned (pre-determined) dose**, not the realised loss. Realised cuts differed: HUN, AUT and SVK kept receiving Russian gas. That is why the monthly realised Russian share (`ru_sup_flow_r3`, trailing 3 months) exists in the panel for the 2SLS/first stage. Mention it here as a variable and explain it in the methods chapter.
- Standardised versions (`exposure_flow_std`, mean 0 / SD 1 on the main sample) are used in regressions so coefficients read as "per 1 SD of exposure".

### 3.2 G_i: pre-war gas share of generation

- **Source: Eurostat `nrg_bal_peh`** (gross electricity production by fuel), sum of gas over 2017–2019 / sum of total. Decision 26 Nov 2026 (Step 15).
- Why not Ember (which was used before): Ember leaves out fuels or assigns them differently:
  - SRB: Ember gas 0.01 TWh vs. Eurostat 0.67 TWh (Ember zero-fills SRB gas before 2022, which made E_SRB = 0).
  - GRC: Ember counts oil-fired island plants as gas: 38.5 % vs. 29.1 %.
- Ember is only the fallback where Eurostat has no data: **CHE** (flag `gen_share_from_ember`). The old Ember-based exposure is kept as robustness (`exposure_flow_embergas`); correlation old/new 0.979.
- Effects: LVA 0.343 → 0.412, GRC 0.206 → 0.156, ITA 0.214 → 0.194, SRB 0 → 0.013.
- Note in a footnote: Eurostat is gross production, Ember net generation. Shares are almost unaffected.
- **Open issue to resolve before writing the final version:** CHE has G = 0 in Ember (likely missing, not true zero), so E_CHE = 0 although RU_CHE = 0.50. Check Swiss BFE statistics, or say CHE is treated as near-zero (Swiss gas-fired generation is very small, around 1–2 %) and test excluding it.

### 3.3 RU_i: Russian share of gas supply

**3.3.1 The problem (motivation paragraph)**
- Gas mixes in pipelines, hubs and storage. Molecules cannot be traced. A country buying "German" or "Austrian" gas was in fact largely buying Russian gas one or two steps upstream. Direct border crossings from Russia understate dependence.
- Eurostat's indicator `nrg_ind_idogas` tries to solve this but has three problems:
  1. **Declared origins**: it relies on what importers report as the origin. Imports declared "not specified" count as non-Russian. **Austria declares no origins, so Eurostat shows 0 %** although Austria was a main entry point for Russian gas (Baumgarten). The flow method gives 82 %.
  2. **Only one transit step**: it looks through one transit country. SVN imports 88 % "from Austria" and therefore gets only its 12 % direct Russian imports. Eurostat supply-formula value 0.22, flow value 0.89.
  3. **Concept**: the methodology note (29 Sep 2022) describes a share of supply (net imports + production). The published values, however, replicate as the share of **imports** (mean gap 0.8 pp for the import version vs. 7.7 pp for the supply formula, 2017–2019). Ends in 2020 and has no monthly version (the monthly partner data `nrg_ti_gasm` are incomplete, e.g. SVK and HUN 0 % Russian).
- Your draft's point that the Austria error spills over to its neighbours is good. Keep it.

**3.3.2 The method (flow-based network solve)**
Use Eurostat's own accounting logic, but apply it to **physical cross-border flows** and solve the whole network at once instead of stopping after one transit step.

Write it like this (matrix form is enough in the text; the storage detail can be in the appendix):

- Gross imports of country c: I_c = Σ_j F_{j→c}. Imports mix within the country. Exports leave from the import mix first. Domestic production stays in the country (as in Eurostat's formula); if exports exceed imports, the rest is domestic gas.
- Russian share of imports:
  s_c = ( F_{RU→c} + Σ_j F_{j→c} · r_j · s_j ) / I_c,  with r_j = min(I_j, X_j) / X_j (the part of j's exports that is re-exported import gas).
  In matrix form: **s = (I − A)⁻¹ b** (Leontief-type inverse, so arbitrarily long transit chains and loops are handled).
- Russian share of supply (what enters E_i):
  **RU_c = s_c · (I_c − X_c) / (I_c − X_c + P_c)**, and 0 if I_c ≤ X_c (net exporters).
- **Storage** (added 23 Nov 2026): withdrawals join imports in a pool of foreign gas (F_c = I_c + W_c), exports come from that pool, injections take the mix of the gas left in the country. Withdrawn gas carries the Russian share of the country's injections over the previous 12 months, so months are solved one after another. Data: Eurostat `nrg_cb_gasm`, stock change (positive = injection). Without this, AUT and SVK became net exporters in winter months, got a Russian share of 0, and passed their stored Russian gas on to neighbours as non-Russian. (Your draft says the method ignores storage. **That is outdated, delete it.**)
- For any period (year, base period, rolling window), flows and production are first summed over the period, then the network is solved once.
- The same solver gives annual, monthly and trailing-3-month shares.

**3.3.2a The network solve in full detail** (from `code/2_build/21_gas_network.R`, sections 2b, 4, 5)

*Notation (one period: a month, a year or a window; all quantities in mcm summed over the period)*

| Symbol | Meaning | Data |
| --- | --- | --- |
| c, j = 1…N | **nodes**: European countries that receive gas in the IEA data | IEA GTF |
| sources | everything that is not a node. **Russian sources**: Russia, Belarus, Russian LNG. **Non-Russian sources**: Norway, Algeria, Libya, Azerbaijan, Iran, other LNG, … | IEA GTF, Eurostat (LNG) |
| F_{j→c} | physical flow from j into c (sum over all border points of that pair) | IEA GTF, ENTSOG for gaps |
| F_{RU→c} | flows into c from Russian sources | |
| M_c = Σ_j F_{j→c} | gross imports of c (incl. transit gas and imports from sources) | |
| X_c = Σ_k F_{c→k} | gross exports of c (to any destination) | |
| P_c | domestic production | Eurostat nrg_cb_gas / nrg_cb_gasm (IPRD) |
| W_c, J_c | storage withdrawal / injection (net stock change in the period) | Eurostat nrg_cb_gasm (STK_CHG_MG) |
| Φ_c = M_c + W_c | **pool of foreign gas** (imports + withdrawals) | |
| π_c | Russian share of the gas withdrawn from storage | from earlier solves |
| s_c | **Russian share of c's foreign-gas pool** (the unknown) | |

*Assumptions (state them explicitly in the text; each is a modelling choice)*
1. **Proportional mixing**: all foreign gas entering a country mixes into one pool. Every unit leaving the pool has the same Russian share s_c. (Exception: three corridors, see 3.3.4.)
2. **Exports come from foreign gas first** (transit logic): domestic production stays in the country and is consumed there. Only if exports exceed the foreign pool is the rest domestic gas. This is the same assumption as in Eurostat's methodology.
3. **Injections have the supply mix**: gas injected into storage is a cross-section of what stays in the country after exports (foreign rest + production).
4. **Storage memory**: gas withdrawn in month t carries the Russian share of the country's injections in months t−12 … t−1 (injection-weighted).
5. **Origin = first source outside the network**: gas from Russia/Belarus is Russian. Ukraine is a node (its exports were 99.6 % Russian 2017–19, but its own production is treated correctly). Norway, North Africa, Azerbaijan, LNG (except the Russian part) are non-Russian.

*Step 1: re-export ratio.* What part of c's exports is foreign gas?

  r_c = min(Φ_c, X_c) / X_c   (r_c = 0 if X_c = 0)

r_c = 1 for a typical transit country. r_c < 1 for a net exporter whose exports exceed its foreign pool (e.g. NLD, and DNK or ROU in some years; Norway is not a node but a source): the excess is domestic gas with Russian share 0.

*Step 2: Russian-content balance for every node.* Russian gas in c's pool = direct Russian inflows + Russian gas withdrawn from storage + Russian content of gas re-exported by neighbours:

  **Φ_c · s_c = F_{RU→c} + π_c · W_c + Σ_j F_{j→c} · r_j · s_j**

This is one linear equation per country. Each country's share depends on its neighbours' shares, and theirs on their neighbours' (including back on c: AUT ↔ DEU, CZE ↔ DEU, SVK ↔ HUN carry gas both ways). So the equations must be solved **simultaneously**.

*Step 3: matrix form.* Divide by Φ_c and stack the N equations:

  A_{cj} = F_{j→c} · r_j / Φ_c   (share of c's pool that is re-exported gas from j)
  b_c = (F_{RU→c} + π_c · W_c) / Φ_c   (share of c's pool that is Russian at first entry)

  s = A s + b  ⇒  **s = (I − A)⁻¹ b**

- Same structure as a Leontief input–output model: (I − A)⁻¹ = I + A + A² + A³ + … adds up the Russian content arriving after 1, 2, 3, … transit steps. **Eurostat stops after the first term** (one transit step); the inverse takes all steps and loops into account.
- A unique solution exists because the column sums of the flow-weighted A are below one: every country consumes part of its pool, so not all gas is passed on (Hawkins–Simon condition). In practice solved with `solve(diag(n) - A, b)` in R.
- If a withdrawal has no injection history (π_c undefined), the withdrawn gas carries the country's own current mix: W_c/Φ_c is added to the diagonal A_cc instead of entering b.

*Step 4: from the pool share to the supply share (what enters E_i).* The gas that stays in country c is the rest of the foreign pool after exports plus domestic production:

  **RU_c = s_c · (Φ_c − X_c) / (Φ_c − X_c + P_c)**   if Φ_c > X_c
  **RU_c = 0**   if Φ_c ≤ X_c (net exporter: all foreign gas leaves again)

Without storage (W = J = 0, Φ_c = M_c) this is exactly Eurostat's documented supply formula, just with s_c from the full network.

*Step 5 (descriptive): Russian share of imports only.* Remove the Russian gas from storage from the pool:

  s^M_c = (s_c · Φ_c − π_c · W_c) / M_c

*Step 6: storage over time (monthly solves, sequential).* Months are solved one after another from 2008 onward:
- Russian gas injected in month τ: J_{c,τ} · RU_{c,τ} (injections take the supply mix, assumption 3).
- Russian share of withdrawals in month t:
  π_{c,t} = Σ_{τ=t−12}^{t−1} J_{c,τ} · RU_{c,τ} / Σ_{τ=t−12}^{t−1} J_{c,τ}
- So winter withdrawals carry the mix of the preceding summer. This matters for AUT and SVK. Without storage they became net exporters in winter (Φ < X), got RU = 0, and passed their stored Russian gas to neighbours as non-Russian.
- Storage data: Eurostat STK_CHG_MG (positive = injection), checked against IC_OBS = IPRD + IMP − EXP − STK_CHG_MG (AUT Jan 2017: 1,572 vs. 1,574 mcm). Missing = no storage (CHE, BIH, UKR outside 2020–22, GBR after Oct 2020).

*Step 7: aggregation to the exposure period.*
- For any period, **flows and production are summed first, then the network is solved once** (not an average of monthly shares, which would overweight low-volume months). Storage enters as the net stock change of the period: W = max(−ΣΔstock, 0), J = max(ΣΔstock, 0), with π = the withdrawal-weighted average of the monthly π.
- **Main exposure:** RU_i = mean of the three annual solves 2017, 2018, 2019 (annual production from nrg_cb_gas). Check: a single pooled 36-month solve (`_w1719m`) gives nearly the same values.
- **Monthly series** `ru_sup_flow_m` (descriptive) and **trailing 3-month** `ru_sup_flow_r3` (months t−2…t solved jointly; smooths storage and net-export months). This is the basis of the realised loss for the 2SLS.

*Toy example for the text (shows why the network matters).* Three countries, no storage:
- Austria-like A: imports 80 from Russia + 20 from Norway (M = 100), production 10, exports 10 to S and 40 to I (X = 50).
- Slovenia-like S: imports 10 from A, no production, no exports.
- Italy-like I: imports 40 from A + 60 from Algeria (M = 100), production 5, no exports.

| | Flow method | Eurostat, A declares origins | Eurostat, A declares "not specified" (actual case) |
| --- | --- | --- | --- |
| A | r_A = 1, s_A = 0.80, RU_A = 0.80 · 50/60 = **0.67** | 80/110 content; supply ≈ 0.67 | **0** |
| S | s_S = 10 · 0.8/10, RU_S = **0.80** | 10 · 80/110 / 10 = 0.73 | **0** |
| I | s_I = 40 · 0.8/100 = 0.32, RU_I = 0.32 · 100/105 = **0.30** | ≈ 0.28 | **0** |

Points the example makes: (1) the declared-origin problem in A spreads to all its customers; (2) Eurostat dilutes the transit country's content with its own production (denominator P_j + M_j instead of the gas actually re-exported); (3) with longer chains (A → S → HRV) Eurostat's one-step rule drops the Russian content completely, the inverse keeps it.

*Eurostat's formula, for the comparison paragraph* (methodology note 29 Sep 2022; recomputed from Eurostat data in section 6 of the script):

  num_C = M_{RU,C} + Σ_j M_{j,C} · M_{RU,j} / (P_j + M_j)
  import share = num_C / M_C (this is what Eurostat publishes)
  supply share = num_C · (M_C − X_C)/M_C / (M_C − X_C + P_C) (what the methodology describes)

Differences to the flow method: declared commercial origins vs. physical flows; "not specified" = non-Russian; transit country's content = its *direct* Russian imports only (one step); no storage.

*What goes in the main text vs. the appendix:* main text = assumptions 1–2 and 5, the balance equation (Step 2), s = (I − A)⁻¹ b, the supply share formula (Step 4), one sentence on storage, the toy example or the AUT/SVN example. Appendix = r_c details, storage equations (Step 6), period aggregation, route-specific corridors, data fills.

**3.3.3 Data**
- **IEA Gas Trade Flows** (monthly physical flows by border entry point, mcm, Oct 2008 – Aug 2026; file `Export_GTF_IEA_202608.xlsx`, downloaded 11 Nov 2026).
- **ENTSOG Transparency Platform** physical flows (daily, kWh/d, aggregated to months) fill IEA gaps from 2021 (API serves only the last five years). Conversion kWh → mcm calibrated per point, else median 0.0895 mcm/GWh. 20 point directions mapped (`1_download/11_entsog_flows.R`).
- Remaining gaps: mean of the same calendar month in the two previous years (mainly 2019–2020: NLD, HUN, Russia → Ukraine). Flags per country and period: `flow_entsog_share_*`, `flow_imputed_share_*`, `flow_gaps_*`. **TODO: report the imputed share for the 2017–2019 base period in the appendix table.** ENTSOG is 0 in the base period by construction (data start 2021).
- **Eurostat** `nrg_cb_gasm` (monthly production; stock change) and `nrg_cb_gas` (annual balance). Missing monthly production: non-producers 0; producers filled with the same calendar month of the last year with data (POL from Oct 2023, GBR from Nov 2020).
- All Eurostat tables frozen on 18 Nov 2026 (`get_eurostat_frozen()`, `data/raw/eurostat/`), for reproducibility. Mention in a footnote.

**3.3.4 Classification of sources and special cases (one paragraph + appendix table)**
- Gas entering from **Russia or Belarus** = Russian. **Ukraine** is modelled as a normal transit node (its exports were 99.6 % Russian in 2017–2019, so the result is near-identical, but Ukraine's own production is handled correctly).
- **LNG**: each country's LNG inflow is split with Eurostat's annual Russian share of LNG imports (`nrg_ti_gas`, G3200). GBR 2020–22 = 2019 value, 0 from 2023. Note: BEL, FRA, ESP imported *more* Russian LNG after 2022 (BEL 28 % of LNG imports in 2019 → 46 % in 2024). That is a nice fact for the descriptives.
- Norway, North Africa, Azerbaijan, Iran and other LNG = non-Russian.
- **Full mixing within countries** is the default (decision 12 Nov). Three corridors are treated **route-specifically** because the gas physically does not mix with the country's pool (19 Nov, switch `route_adjust`):
  1. Kaliningrad transit BLR → LTU → RUS removed from LTU (LTU 74 % → 50 %, Eurostat 51 %).
  2. TurkStream from Jan 2020: TUR → BGR counted as Russia → BGR (affects BGR, SRB, HUN after 2020, i.e. the monthly series, not the 2017–19 exposure).
  3. Kipi TUR → GRC counted as Azerbaijan → GRC (GRC 58 % → 52 %).
- Other transit pipelines (OPAL, Yamal, TAG) are not treated separately: the exposure measures the gas mix of the integrated market. Justify that in one sentence.
- **Isaccea** (UKR → ROU) is recorded as 0 instead of N/A in five months of 2017–2019 while Negru Voda (same Trans-Balkan line) carried 700–1,500 mcm. Filled with Negru Voda × 1.046 (median ratio). ROU exposure 0.007 → 0.027 (Russian share 4 % → 16 %; Eurostat 14 %). You already have the citation about the Isaccea shutdown in Jan 2020 in your draft. Use it here.
- **Fallbacks to Eurostat** (flag `ru_flow_filled`): LVA and EST (flow data unreliable for the Baltic system), MLT, NOR, BIH (no usable flow data). AUT's *Eurostat* exposure takes the flow value (flag `ru_eurostat_filled`).
- **Structural zeros**: CYP, MNE (and XKX) have no gas grid and no gas use before 2022 (Eurostat imports, production and inland consumption = 0): exposure 0, flag `exp_zero_flag`.
- Net exporters (I ≤ X): RU = 0. In the base period this is DNK (net importer only from 2020) and NOR.

**3.3.5 Validation against Eurostat**
- Compare with Eurostat's supply formula recomputed from Eurostat data (same concept). Exposure correlation flows vs. Eurostat on 34 countries: **0.993**.
- Main differences, all explained by the two problems above:

| Country | RU flow | RU Eurostat | Reason |
| --- | --- | --- | --- |
| AUT | 0.82 | 0 published → filled | origins not declared |
| SVN | 0.89 | 0.22 | Austrian transit, one-step limit |
| HRV | 0.55 | 0.34 | transit via SVN/HUN |
| DEU | 0.60 | 0.46 | "not specified" imports |
| SWE | 0.18 | 0.03 | via DNK/DEU |
| CZE | 0.65 | 0.97 | flows: part of supply via DEU/NOR mix; check and explain |

- Include a scatter of flow vs. Eurostat exposure with the 45° line (you have comparison maps in `3_describe/31_maps.R`).
- Main measure = flows; Eurostat = robustness. Reasons: covers CHE, fixes AUT, handles multi-step transit, consistent monthly series for the realised loss.

### 3.4 Base period 2017–2019

- Three years to smooth weather, hydro and storage years.
- Stops before 2020 (COVID demand collapse) and 2021 (prices already rising, Gazprom held back storage filling in autumn 2021: anticipation).
- Alternative windows as robustness (`exposure_flow_<w>`): 2019–21, 2021, Feb 2021 – Jan 2022.

### 3.5 Distribution of E_i (main sample, 35 countries)

- Mean 0.060, SD 0.084, 5 exact zeros (CHE, CYP, DNK, MNE, NOR), several near zero (MLT, SWE, BIH, EST).
- Top: LVA 0.41 (Eurostat fallback; RU = 1, G = 0.41), HUN 0.20, ITA 0.19, GRC 0.16, MKD 0.15, TUR 0.13, AUT 0.12, HRV 0.11, DEU 0.08, SVK 0.08.
- Point out the **two sources of variation**: high Russian share but little gas power (FIN, BGR, SVK, CZE, EST) vs. a lot of gas power but little Russian gas (NLD, IRL, GBR, ESP, MLT). E_i is high only where both are high (HUN, ITA, GRC, LVA).
- LVA has by far the largest value. Mention that leave-one-out will show whether it drives results.
- Show: a bar chart or map of E_i, and a scatter of RU_i vs. G_i with E_i iso-curves (strong figure).

---

## 4. Controls

All pre-war controls are 2017–2019 averages and enter interacted with time (they are absorbed by country fixed effects otherwise):

| Variable | Definition | Source | Why |
| --- | --- | --- | --- |
| `coal_share_gen_pre` | coal share of generation | Eurostat nrg_bal_peh (Ember fallback) | coal-heavy systems decarbonise differently (convergence) |
| `ren_share_gen_pre` | renewables share | same | renewables trend |
| `solid_cap_share_pre` | (coal + multi-fuel solid/liquid/gas units) / total net capacity | Eurostat nrg_inf_epc | capacity to switch to coal. C0000 alone misses plants reported as multi-fuel (IT, CZ, HU, IE). Coal-only share as robustness. Includes oil shale (EST) and peat in multi-fuel categories |
| `coal_share_ru_pre` | Russian share of coal imports | Eurostat nrg_ti_sff | EU coal import ban (agreed Apr 2022, effective Aug 2022) is a separate shock. 0 for countries without coal imports |
| `oil_share_ru_pre` | Russian share of oil imports | Eurostat nrg_ti_oil | robustness / placebo |
| gas share × time | G_i alone × time | | separates the Russian component of E_i from the general gas-price shock (all gas users faced the price spike). **Important for identification; mention here, explain in methods** |

Weather (monthly, ERA5 energy indicators, Copernicus C3S `sis-energy-global-reanalysis`, country level, version 1_00, Jan 2010 – Oct 2026):
- HDD, CDD (demand)
- Onshore wind capacity factor (reference turbine 6 MW, 135 m hub height; chosen for the longer time span. The older 2.5 MW / 100 m series correlates at 0.975)
- Solar PV capacity factor
- Installed-capacity-weighted precipitation (IWP, proxy for hydro). It is 0 for countries without hydro capacity (DNK, EST, HUN, NLD, MLT, CYP; flag `precip_zero_fill`). That is by construction, not missing.
- EDD not used (collinear with HDD + CDD).
- **Delete the raw CDS API request from your draft.** One sentence plus a footnote with the dataset name and turbine spec is enough. The request goes in the appendix at most.

Hand-coded policy indicators (sources in `docs/sources.md`; TODO: exact URLs):
- `ets`: power sector under the EU ETS (EU-27 + NOR; GBR until Dec 2020, UK ETS afterwards; CHE from Jan 2020 through the linking agreement).
- `iberia_cap`: Iberian exception, ESP and PRT, Jun 2022 – Dec 2023: gas price cap for power, which makes gas power cheaper. Robustness: drop ESP/PRT or control.
- `eu27`, `pipeline_ru` (direct pipeline link to RUS/BLR: DEU, POL, LTU, LVA, EST, FIN, TUR), `pipeline_ru_ukr` (+ SVK, HUN, ROU) as a simple alternative exposure.

---

## 5. Data quality and limitations (collect in one subsection)

1. ci_gen = fixed lifecycle factors × fuel mix. It captures fuel switching only, not efficiency or upstream methane (e.g. more LNG, which has higher upstream emissions: your LNG point goes **here**, as something the outcome does *not* capture).
2. Production-based CI. Electricity imports are not counted (leakage check with the net import share).
3. Ember zero-fills and estimates. SRB gas, SWE "other fossil" 0, and GBR coal capacity to check.
4. Flow data: imputation in 2019–2020, Baltic and small countries from Eurostat. Full mixing assumption (except three corridors).
5. Russian LNG from annual declared origins.
6. E_i measures the assigned dose, not the realised loss (HUN, AUT, SVK kept Russian gas). This motivates reduced form + 2SLS.
7. Pre-trends differ by exposure group (convergence of high-CI countries). Not a data problem, but the descriptives should show it, and the methods chapter addresses it.
8. GBR `ets` = 0 from 2021 although the UK ETS exists, and 4 of the 8 near-zero countries are outside the EU ETS. Mention when discussing the control group.
9. Some countries have high net electricity imports (LUX 79 % of demand, LTU 73 %), so their generation CI says little about consumption.

---

## 6. Tables and figures for the chapter

- **Table 1: Data sources** (from `docs/sources.md`): variable, source, frequency, coverage.
- **Table 2: Exposure by country**: RU_i (flow, Eurostat), G_i, E_i, CI pre-war and 2023, flags (fallback, short pre-period). The numbers are in the panel; one call to `country_vars.rds`.
- **Table 3: Summary statistics** (main sample, 2015–2024, pre/post split).
- Fig: map or bar chart of E_i; scatter RU_i vs. G_i; flow vs. Eurostat scatter; pipeline flow map (`3_describe/32_pipeline_maps.R`) as a motivation figure for the network method; CI over time by exposure group (fig 4–8 in `3_describe/34_russian_exposure_figures.R`).

---

## 7. Things to fix in the current draft (`writing/thesis/data.md`)

- "intensity varies over time capturing technical developments" and "gas emissions fixed for 2017": wrong. Factors are constant per country and fuel across all years.
- "my fixed intensity per source likely overestimates": contradicts your own earlier sentence ("ambiguous"). Pick the version in section 2 above.
- "Blabla et al.": find the plant-level heterogeneity citation.
- The s_c formula with d_j = "j's direct Russian imports / j's imports" is the old one-step version. Replace it with the network version (s = (I − A)⁻¹ b) and the supply-share formula.
- "since the IEA has many missing values, I reconstruct from ENTSOG": ENTSOG only from 2021, so it does not touch the 2017–2019 exposure. Say that.
- "This partly ignores storage": no longer true; storage is in the model since 23 Nov.
- "multiplied by the overall net import dependency": correct, but write it as the formula RU = s · (I − X)/(I − X + P).
- G_i now comes from Eurostat, not Ember. Update.
- The paragraph about third-country origins (Russia, Algeria, Qatar, US, Nigeria counted as origin): fine, keep it short.
- Remove the bold ChatGPT-style sentence in the gas part and the raw CDS request.
- Sections "Gas Variable", "Gas Consumption", "Caps", "Solar/Wind Capacities" are empty. Gas consumption / capacities are not in the panel as controls. Either drop the headings or decide whether you need them.

## 8. Open items before the chapter is final

- [ ] CHE gas share (G = 0 in Ember): BFE data or explicit treatment
- [ ] CZE flow vs. Eurostat gap (0.65 vs. 0.97): explain
- [ ] Imputed share of flows in 2017–2019 per country (appendix table)
- [ ] Policy indicator sources: exact URLs and dates
- [ ] Ember download date in `docs/sources.md` (still TODO)
- [ ] Data Cleaning Log Claude Doc: Step 15 not yet added
