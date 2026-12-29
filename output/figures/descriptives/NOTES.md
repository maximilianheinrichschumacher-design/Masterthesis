# Figure notes

Title, subtitle and caption removed from each PDF (draft text for the LaTeX caption and notes), plus a suggested label. Written by save_thesis(); do not edit by hand.

## ci_by_year.pdf

- **label:** `fig:ci_by_year`
- **title:** Carbon intensity of generation by year
- **subtitle:** gCO2e/kWh, generation-weighted (sum of emissions / sum of generation); groups: median of G_i
- **caption:** Complete days only. Sources: ENTSO-E, NESO, EPİAŞ, NED.nl; Ember life-cycle emission factors.

## ci_change_vs_exposure.pdf

- **label:** `fig:ci_change_vs_exposure`
- **title:** Change in carbon intensity against exposure
- **subtitle:** gCO2e/kWh, mean 2022 minus mean 2017–2019; dashed: linear fit (slope -107 per unit of exposure, correlation -0.17, n = 35)
- **caption:** Countries with at least 12 months in 2017–2019. Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat.

## ci_deviation_groups.pdf

- **label:** `fig:ci_deviation_groups`
- **title:** Carbon intensity relative to the base period
- **subtitle:** gCO2e/kWh, deviation from each country's 2017–2019 mean of the same calendar month; quarterly means
- **caption:** Groups: thirds of the 35 main-sample countries by exposure (flows), 2017–2019; lines are unweighted means over the 31 countries observed in every quarter (AUT, BEL, BGR, CHE, CYP, CZE, DEU, DNK, ESP, EST, FIN, FRA, GBR, GRC, HUN, IRL, ITA, LTU, LVA, MKD, MLT, MNE, NLD, NOR, POL, PRT, ROU, SRB, SVK, SVN, SWE). Shaded: base period; dashed line: invasion. Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat.

## ci_gen_vs_cons_change.pdf

- **label:** `fig:ci_gen_vs_cons_change`
- **title:** Change in carbon intensity, 2022 vs 2017–2019
- **subtitle:** gCO2e/kWh; sorted by the production-based change
- **caption:** Complete days only. Sources: ENTSO-E, Ember.

## ci_gen_vs_cons_pre.pdf

- **label:** `fig:ci_gen_vs_cons_pre`
- **title:** Production- vs consumption-based carbon intensity, 2017–2019
- **subtitle:** gCO2e/kWh; dashed: 45-degree line; above: imports dirtier than own generation; bold: gap above 40
- **caption:** Consumption-based: imports valued at the exporting neighbour's daily CI (no transit tracing). Imports from outside the panel (UKR, BLR, RUS, ALB, MDA, MLT) not valued. Sources: ENTSO-E, Ember.

## ci_gen_vs_cons_series.pdf

- **label:** `fig:ci_gen_vs_cons_series`
- **title:** Production- and consumption-based carbon intensity, daily data
- **subtitle:** gCO2e/kWh, 30-day centred means; panels sorted by the import share of supply 2017–2019 (highest first)
- **caption:** Consumption-based: imports valued at the exporting neighbour's daily CI. Sources: ENTSO-E, Ember.

## cutoff_vs_kept.pdf

- **label:** `fig:cutoff_vs_kept`
- **caption:** Countries with above-median exposure (flows, 2017–2019). Cut off: Russian share at least 30% in 2017–2019 and below 10% in 2023–2024; kept supply: at least 10% in 2023–2024. LTU excluded (flow series counts Kaliningrad transit), LVA has no monthly flows. Panel B uses the balanced sample of Fig 5 (no countries with a short pre-period): Cut off: DEU, FIN, ITA, LVA, POL; Kept supply: AUT, BGR, CZE, GRC, HUN, MKD, SVK; Low exposure: CHE, CYP, DNK, EST, GBR, IRL, MLT, MNE, NOR, PRT, SWE. Shaded: base period; dashed line: invasion. Sources: Ember, IEA Gas Trade Flows, ENTSOG.

## exposure_by_country.pdf

- **label:** `fig:exposure_by_country`
- **title:** Exposure to Russian gas in power generation, by country
- **subtitle:** E_i = Russian share of gas supply × gas share of generation, 2017–2019 (flow-based); colours: thirds of the main sample
- **caption:** Main sample, 35 countries. Sources: IEA Gas Trade Flows, ENTSOG, Eurostat, Ember.

## g_vs_cap.pdf

- **label:** `fig:g_vs_cap`
- **title:** Gas dependence and switching capacity
- **subtitle:** Gas share of generation G_i against dirtier-than-gas capacity share Cap_i, 2017–2019; dashed: medians; ochre: above both medians (n = 6); correlation -0.38
- **caption:** Daily sample, 35 countries. Sources: Eurostat nrg_bal_peh, nrg_inf_epc, ENTSO-E (GBR, CHE capacity), Ember.

## hub_minus_ttf.pdf

- **label:** `fig:hub_minus_ttf`
- **title:** Gas hub prices relative to TTF
- **subtitle:** Front-month price minus TTF front month, EUR/MWh, 7-day mean; below 0: cheaper than TTF
- **caption:** Sources: Databento (ICE settlement prices: THE, PSV, CEGH, PEG, NBP), MIBGAS (PVB month-ahead, last price), investing.com (TTF). NBP converted from pence/therm with the ECB GBP/EUR rate. Gaps: no quote (PEG before June 2022 and Feb-June 2023; CEGH before Aug 2019).

## mc_gas_diff_2022.pdf

- **label:** `fig:mc_gas_diff_2022`
- **title:** Marginal cost of gas power with hub prices instead of TTF, 2022
- **subtitle:** Mean difference MC gas (hub) minus MC gas (TTF), EUR/MWh_el; countries with a non-TTF hub
- **caption:** Same efficiencies and carbon prices in both versions. FRA: days with a PEG quote only (from 20 June 2022). All other countries are assigned to TTF (difference 0).

## ru_share_flows_vs_eurostat.pdf

- **label:** `fig:ru_share_flows_vs_eurostat`
- **title:** Russian share of gas supply: physical flows vs Eurostat
- **subtitle:** 2017–2019; dashed: 45-degree line; bold: difference above 10 pp; correlation 0.90, n = 26
- **caption:** Excluded: AUT (Eurostat reports no origins), countries without a gas network (CYP, MNE) and countries whose flow value is the Eurostat value (BIH, EST, LVA, MLT, NOR). Sources: IEA Gas Trade Flows, ENTSOG, Eurostat.

## ru_share_vs_gas_share.pdf

- **label:** `fig:ru_share_vs_gas_share`
- **title:** The two ingredients of exposure
- **subtitle:** Russian share of gas supply (flows) against gas share of generation, 2017–2019; dashed: equal exposure; correlation -0.33
- **caption:** Main sample, 35 countries. Colours: thirds of exposure. Sources: IEA Gas Trade Flows, ENTSOG, Eurostat, Ember.

## russian_share_groups.pdf

- **label:** `fig:russian_share_groups`
- **title:** Russian share of gas supply by exposure group
- **subtitle:** Quarterly mean of monthly shares (physical flows); groups = thirds of exposure 2017–2019
- **caption:** Groups: thirds of the 35 main-sample countries by exposure (flows), 2017–2019; lines are unweighted means over the 31 countries observed in every quarter (AUT, BEL, BGR, CHE, CYP, CZE, DEU, DNK, ESP, EST, FIN, FRA, GBR, GRC, HUN, IRL, ITA, LTU, LVA, MKD, MLT, MNE, NLD, NOR, POL, PRT, ROU, SRB, SVK, SVN, SWE). Shaded: base period; dashed line: invasion. Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat.

## switch_by_year.pdf

- **label:** `fig:switch_by_year`
- **title:** When gas was dearer than coal
- **caption:** Marginal costs as Liebensteiner & Kimani (2026): fuel price / efficiency + EUA × emission factor / efficiency. Sources: investing.com (TTF, API2, EUA), ECB, Eurostat.

