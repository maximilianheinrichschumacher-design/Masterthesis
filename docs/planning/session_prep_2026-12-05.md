# Session prep: Saturday 5 Dec 2026 (9–13)

Note written at the end of 3 Dec 2026 so that the next session can start directly. Read this together with `docs/planning/work_plan.md` (section "Restructuring (3 Dec 2026)").

## 1. Where we stand

- Title and question unchanged: *The Carbon Cost of Gas Dependence: Evidence from Europe's 2022 Energy Crisis*.
- **Restructuring (agreed 3 Dec):** main part = gas dependence (G_i, gas share of generation 2017–19) and switching capacity (Cap_i) × fuel prices (gas vs coal marginal cost). Second part = Russian dependence (E_i from the network solve) "beyond the price". The data chapter stays and gets a price section.
- **First tests (exploratory, not for the thesis, not committed):**
  - `code/exploration/event_study_test.R`: E_i × event quarter / phases, reference Mar 2017 – Feb 2020 (the user's choice). No effect on CI (acute phase −9 g/kWh per SD, SE 6.6); pre-trend p = 0.31.
  - `code/exploration/triple_interaction_test.R`: E × capacity × phase, no support; high-E countries mostly have little coal capacity.
  - `code/exploration/mechanism_outcomes_test.R`: gas share −2.3 pp per SD in the acute phase (p < .05), coal unchanged, imports +4 % (p < .1).
  - `code/exploration/price_design_test.R`: **rejected by the user as unsourced** (efficiencies 50 %/38 %, South African coal, no EUA, trend handling chosen after seeing results). Do not build on it. Shows only that the long-run decline of coal in gas-dependent countries must be handled before estimating (pooled 2015–24 gives the wrong sign).
- Known data gaps: GBR and CHE have no `solid_cap_share_pre` (capacity), so they drop from every spec with Cap. `coal_cap_share_pre` (coal only) is 0 for ITA, CZE, DNK, EST and is not usable.

## 2. Working rule (from the user, 3 Dec)

One step at a time. For every step: name the assumptions, give sources, wait for the user's decision, then implement. No chains of unsourced choices. Log every decision in `docs/decisions_log.md`.

## 3. Agenda for Saturday

**A. Decide the open points** (table in work_plan.md), in this order:

1. **Frequency:** A monthly / B daily all countries / **C hybrid** (daily for switch-capable countries in part 1, monthly for part 2). The user argued on 3 Dec that the price effect comes from short-run variation (as in Liebensteiner & Kimani), so B or C is likely.
2. **Sample rule for the daily part** (if B/C): ex-ante fuel-mix rule like L&K Section 3.1 (both coal and gas with a meaningful share in 2019).
3. **Price series:** TTF front month, API2 CIF ARA front month, EUA, daily closing prices (L&K use investing.com). Instruments JKM and Newcastle coal if chosen.
4. **Marginal cost:** MC = (p_fuel + η·p_CO2) / ρ, η gas 0.2008, hard coal 0.3382 tCO2/MWh_th (L&K eq. 1; IPCC 2006, UBA 2022). Lignite has no market price: decide how to treat it.
5. **Efficiencies ρ:** L&K Table A2 (country-year, 6 countries only) vs technology values (UBA 2022, Quaschning 2024) for the rest.
6. **Price variable:** binary 1(MC_gas > MC_coal) as in L&K vs continuous spread.
7. **Trend handling:** decide BEFORE estimating (L&K: country, year, month-of-year, day-of-week FE).
8. **Outcome:** daily CI built with Ember factors; coal generation; coal share of fossil.

**B. Then start the data build** for the finer data (if B/C chosen):

- ENTSO-E Transparency Platform: actual generation per production type (A75), hourly, 2015–2024, aggregated to days.
- Daily CI = Σ_f gen_f × EF_i,f / Σ_f gen_f with Ember's fixed lifecycle factors per country and fuel from `release_generation_monthly_lower.csv` (raw folder 01; semicolon-separated, decimal comma; hard coal is in a row flagged `Is aggregated source = TRUE`; factors constant over time up to rounding, e.g. DEU gas 459, DEU lignite 1052, POL hard coal 1018, ITA gas 515).
- Mapping ENTSO-E production types → Ember categories (oil shale, peat, coal-derived gas, waste, pumped storage): follow Ember's methodology PDF in raw folder 01.
- Validation: aggregate own daily CI to months, compare with Ember `ci_gen` per country; flag or drop poor matches.
- Code location proposal (to confirm): new pipeline step, e.g. `code/1_download/14_entsoe_generation.py` (Python like the ERA5 step) and processing in R; raw data in `C:/Masterarbeit_Daten/08. ENTSO-E` (new folder).

## 4. What the user needs to do before Saturday

- [ ] **Request ENTSO-E API access** (takes a few days, so do it now): register at transparency.entsoe.eu, then ask for "Restful API access" by email to the ENTSO-E transparency team. Check the current procedure on the ENTSO-E site; this is from memory.
- [ ] **Daily prices:** investing.com needs a login for the historical CSV download (TTF, API2 Rotterdam coal futures, EUA; JKM and Newcastle if instruments are used). Alternatively decide on another source on Saturday.
- [ ] Read Liebensteiner & Kimani (2026), Sections 3.1–3.2, Section 4 and Appendix A (about 1 hour).
- [ ] Clarify the official submission date (plan says 12 Mar 2027, older notes say 10 Mar) and the open formal points in the plan.

## 5. Time budget

About 240 h until the full draft (26 Feb). Estimated need: A ≈ 195 h, C ≈ 225 h, B ≈ 245 h. Writing (~120 h) is the largest block; write methods on Mondays in January. Dec 18 milestone: show Prof. Rausch the restructured design, the decisions and first results.
