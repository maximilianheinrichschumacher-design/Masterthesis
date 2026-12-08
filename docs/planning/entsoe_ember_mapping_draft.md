# Draft: ENTSO-E production types → Ember categories (decision 1)

Prepared 8 Dec 2026. Source for the rules: Ember, *Electricity Data Methodology* (local copy:
`C:/Masterarbeit_Daten/01. European Electricity Generation and Emissions 2015–2026/ember_electricity_data_methodology.pdf`),
section "Fuel Types" and "Emissions from Electricity Generation". Shares below: ENTSO-E A75 files, 2017–2019,
in % of each country's generation (pumped storage excluded).

## What Ember states

- Nine categories: Bioenergy, Coal (Europe: Hard coal, Lignite), Gas, Hydro, Nuclear, Other fossil, Other renewables, Solar, Wind (Europe: onshore/offshore).
- "Where possible, Hydro generation excludes any contribution from pumped hydro generation."
- "Other Renewables generation includes geothermal, tidal and wave generation."
- "Other Fossil generation includes generation from oil and petroleum products, as well as manufactured gases and waste."
- "ENTSO-E reports net generation, excluding auxiliary power." Ember's factors are for net generation.
- Lifecycle factors (IPCC AR5 midpoints): Bioenergy 230, Hydro 24, Solar 48, Other renewables 38, Other fossil 700 gCO2e/kWh. Coal, gas, nuclear and wind: country (region) specific, coal per country and year.

## Mapping

| ENTSO-E type | → Ember | Basis | Status |
|---|---|---|---|
| Fossil Hard coal | Hard coal | name | ✅ clear |
| Fossil Brown coal/Lignite | Lignite | name | ✅ clear |
| Fossil Gas | Gas | name | ✅ clear |
| Nuclear | Nuclear | name | ✅ clear |
| Solar | Solar | name | ✅ clear |
| Wind Onshore, Wind Offshore | Wind | name | ✅ clear |
| Biomass | Bioenergy | name | ✅ clear |
| Hydro Run-of-river and pondage, Hydro Water Reservoir | Hydro | name | ✅ clear |
| Fossil Oil | Other fossil | Ember: "oil and petroleum products" | ✅ stated |
| Fossil Coal-derived gas | Other fossil | Ember: "manufactured gases" | ✅ stated (EST 5 %, CZE 2 %, ITA 1 %) |
| Waste | Other fossil | Ember: "waste" | ✅ stated (LUX 12 %, LTU 5 %, DNK 4 %) |
| Geothermal, Marine | Other renewables | Ember: "geothermal, tidal and wave" | ✅ stated |
| Hydro Pumped Storage (generation) | **excluded** | Ember: hydro excludes pumped hydro | ✅ stated (CHE 20 %, LTU 20 %, AUT 9 %, PRT 6 %) |
| Energy storage (batteries) | **excluded** | same logic as pumped storage | ✅ by analogy |
| all "Actual Consumption" columns | **excluded** | not generation (pumping, own use) | ✅ (NLD: 8 % non-pumped consumption — check) |
| Fossil Oil shale | Other fossil | not stated; Ember data: EST coal = 0, other fossil 23 TWh 2017–19 | ⚠️ inferred (EST 78 %) |
| Fossil Peat | Other fossil | not stated; Ember data: FIN, IRL peat sits in other fossil | ⚠️ inferred (FIN 6 %) |
| **Other renewable** | Other renewables (38) or Bioenergy (230)? | not stated | ❓ open (LTU 19 %, PRT 4 %, CZE/DEU 2 %) |
| **Other** | ? | not stated; ENTSO-E "Other" = unclassified, often gas CHP | ❓ **open, large** (NLD 33 %, ITA 22 %, LVA 11 %, SVK 9 %, BEL 7 %, LTU 7 %, SWE 6 %) |

Note on factors: Other fossil = 700 g/kWh for oil shale and peat is low (their direct combustion emissions are higher). Following Ember keeps the daily CI consistent with Ember's monthly CI; name as a limitation.

## Open decision: ENTSO-E "Other"

Large in NLD, ITA, LVA, SVK. Ember itself does not use ENTSO-E for NLD (CBS/NED) and DEU (Energy-Charts/Agora) monthly data, and takes several fuels for FIN from Eurostat (ENTSO-E undercounts bioenergy).

- **(a) Other → Other fossil (700).** Simple, conservative. Overstates CI where "Other" is mostly gas CHP (ITA, NLD, LVA); the level is absorbed by country × month FE, but daily swings of "Other" get the wrong weight.
- **(b) Country-specific: allocate "Other" by the gap to Ember.** Per country and year, compare ENTSO-E with Ember by fuel and assign "Other" to the fuels where ENTSO-E falls short (e.g. gas). Uses Ember as the benchmark; own method, needs documentation.
- **(c) Leave countries with a large "Other" share out of the daily sample** (sample rule, decision 2), e.g. > 10 %: NLD, ITA, LVA. Loses ITA and NLD, two high-G countries.
- In every case: the monthly validation (daily CI summed to months vs Ember `ci_gen`) shows how good each country is.

## Other points to check in the validation

- LTU and PRT: ENTSO-E above Ember (1.1–1.2): pumped storage and "Other renewable" are the likely reason; excluding pumped storage may close the gap.
- CHE: about 65 % of Ember; Ember uses BfE for Swiss monthly data.
- TUR: Ember uses EPİAŞ ("Licensed and unlicensed generation data are combined").
- GBR: Ember uses National Grid ESO (Great Britain) plus Green Collective (Northern Ireland).
