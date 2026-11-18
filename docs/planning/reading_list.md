# Reading list

18 Nov 2026 · grouped by the thesis section it feeds

Ticked = in `Literature/` (counted as read). Priority: **M** must, **S** should, **O** optional.
File names in `Literature/` follow `Authors_Year_ShortTitle.pdf`.
Before citing anything not yet in the folder, check the exact reference (journal, year, pages).

## 1. Closest work: the gas crisis and gas-to-coal switching (introduction, literature review, discussion)

- [x] **M** Liebensteiner & Kimani (2026), *Environmental and health costs of Europe's shift from gas to coal amidst the energy crisis*, JEBO 241. → `LiebensteinerKimani_2026_...` Closest paper: coal output +23 % on days when coal was cheaper than gas, six EU countries. Read the identification and sample closely: your contribution is the cross-country exposure variation.
- [x] **M** Moll, Schularick & Zachmann (2023), *The Power of Substitution: The Great German Gas Debate in Retrospect*, BPEA Fall 2023. → `MollSchularickZachmann_2023_...`
- [x] **M** Ruhnau, Stiewe, Muessel & Hirth (2022), *Gas demand in times of crisis*, working paper (Dec 2022). → `RuhnauEtAl_2022_..._WP`
- [ ] **M** Get the **published version** of Ruhnau et al. (Nature Energy, 2023). The exposé cites `ruhnau2023`, but only the working paper is in the folder.
- [x] **S** Bento, Koch & Marmarelis (2026), *EU-ETS emergency reserve price curbs coal use and shields consumers during natural gas price shocks*, Nature Communications. → `BentoKochMarmarelis_2026_...` Relevant to the ETS channel and to `ets`.
- [x] **S** Fabra (2023), *Reforming European electricity markets: Lessons from the energy crisis*, Energy Economics 126. → `Fabra_2023_...` Background on the Iberian exception (`iberia_cap`).
- [ ] **M** IEA (2022), *World Energy Outlook 2022* (cited as `iea2022`). The introduction and chapter 1 are enough.
- [ ] **S** Ember, *European Electricity Review 2023* (descriptive coal and gas numbers for 2022, a good sanity check for your descriptives).

## 2. Fuel switching, relative prices and carbon pricing (literature review, mechanisms)

- [x] **M** Abrell, Kosch & Rausch (2022), *How effective is carbon pricing? A machine learning approach to policy evaluation*, JEEM 112. → `AbrellKoschRausch_2022_...` **Your supervisor's paper**: know it well.
- [ ] **M** Cullen & Mansur (2017), shale gas and the carbon abatement cost in US power (AEJ: Economic Policy; cited as `cullen2017`).
- [ ] **M** Fell & Kaffine (2018), *The fall of coal: Joint impacts of fuel prices and renewables on generation and emissions*, AEJ: Economic Policy (cited as `fell2018`).
- [ ] **S** Gugler, Haxhimusa & Liebensteiner (2021), carbon pricing vs. renewable subsidies, JEEM. Same author as the closest paper; European power sector.
- [ ] **S** Leroutier (2022), *Carbon pricing and power sector decarbonization: Evidence from the UK*, JEEM. Comparison with Abrell et al.
- [x] **O** Sensfuß, Ragwitz & Genoese (2008), *The merit-order effect*, Energy Policy 36. → `SensfussRagwitzGenoese_2008_...` Background on the merit order.

## 3. Gas markets, supply security and measuring exposure (data section: definition of E)

- [x] **M** Eurostat (2022), methodology `nrg_ind_idogas`. → `docs/references/eurostat_nrg_ind_idogas_methodology.pdf` (the copy in `Literature/_Duplikate/` can be deleted).
- [x] **S** Le Coq & Paltseva (2009), *Measuring the security of external energy supply in the EU*, Energy Policy 37. → `LeCoqPaltseva_2009_...` Precedent for supply-risk indices; cite it when defining E.
- [x] **S** ACER (2026), *Report on Russian gas import contracts and diversification*. → `ACER_2026_...` Russian LNG by country (FR, ES, BE), phase-out timeline; important for the LNG question.
- [x] **O** Hulshof, van der Maat & Mulder (2016), *Market fundamentals, competition and natural-gas prices*, Energy Policy. → `HulshofMaatMulder_2016_...`
- [ ] **O** Cohen, Joutz & Loungani (2011), diversification of oil and gas supplies, Energy Policy. Alternative indices (HHI) for robustness.

## 4. Econometrics: exposure design, continuous DiD, event study (methods section)

- [x] **M** Callaway, Goodman-Bacon & Sant'Anna (2024), *Difference-in-differences with a continuous treatment*, NBER WP 32117. → `CallawayGoodmanBaconSantAnna_2024_...` For the paragraph on what β identifies (ACRT vs. ATT, "strong parallel trends").
- [x] **M** Rambachan & Roth (2023), *A More Credible Approach to Parallel Trends*, REStud. → `RambachanRoth_2023_...` Sensitivity analysis (R package `HonestDiD`).
- [x] **M** Roth, Sant'Anna, Bilinski & Poe (2023), *What's trending in difference-in-differences?*, J. Econometrics 235. → `RothSantAnnaBilinskiPoe_2023_...`
- [x] **M** Goldsmith-Pinkham, Sorkin & Swift (2020), *Bartik Instruments*, AER 110(8). → `GoldsmithPinkhamSorkinSwift_2020_...` Exposure design based on shares.
- [ ] **M** Borusyak, Hull & Jaravel (2022), *Quasi-experimental shift-share research designs*, REStud. The counterpart to GPSS: identification from the shocks instead of the shares. Explain which of the two views applies to you (one common shock, so the shares view).
- [ ] **S** Freyaldenhoven, Hansen & Shapiro (2019), *Pre-event trends in the panel event-study design*, AER.
- [ ] **S** Roth (2022), *Pretest with caution: Event-study estimates after testing for parallel trends*, AER: Insights.
- [ ] **S** de Chaisemartin & D'Haultfœuille (2020), *Two-way fixed effects estimators with heterogeneous treatment effects*, AER. Problems with TWFE; only the core argument.
- [ ] **O** Adão, Kolesár & Morales (2019), *Shift-share designs: Theory and inference*, QJE. Inference when units have similar shares.

## 5. Inference with few clusters and multiple outcomes (estimation, January)

- [ ] **M** MacKinnon, Nielsen & Webb (2023), *Cluster-robust inference: A guide to empirical practice*, J. Econometrics. With about 35 countries, the wild cluster bootstrap is a must.
- [ ] **S** Cameron, Gelbach & Miller (2008), *Bootstrap-based improvements for inference with clustered errors*, REStat.
- [ ] **S** Roodman, MacKinnon, Nielsen & Webb (2019), *Fast and wild: Bootstrap inference in Stata using boottest*, Stata Journal. In R: `fwildclusterboot` or `fixest` + `boottest` port.
- [ ] **S** Romano & Wolf (2005), *Stepwise multiple testing as formalized data snooping*, Econometrica, **or** Anderson (2008), JASA (sharpened q-values). For the adjusted p-values across the mechanism outcomes.

## 6. Data documentation (data appendix)

- [ ] **M** Ember, *Electricity data methodology*. Important: the implied emission factors in the monthly data are **constant over time** for each country and fuel (gas: DEU 459, ESP 524, NLD 428 gCO2e/kWh in every year), so `ci_gen` measures the fuel mix only. Find out where the country-specific factors come from.
- [ ] **M** IPCC AR5 WGIII, Annex III (Table A.III.2: direct vs. lifecycle emission factors). Basis for `ci_direct`.
- [ ] **S** IEA, Gas Trade Flows documentation (border points, LNG as a source with unknown origin).
- [x] **S** ENTSOG Transparency Platform API manual. → `docs/references/ENTSOG_TP_API_UserManual_v3.0.pdf`
- [ ] **S** Copernicus C3S, documentation of the ERA5 energy indicators (weighting of HDD/CDD, wind and solar potential, IWP).

## Order of work

1. This week and next Monday: groups 4 (M) and 1 (closest paper in detail). They decide how you write the specification.
2. December, alongside the descriptives: groups 3 and 6 (data section).
3. January, alongside the estimation: group 5.
4. February, when writing the introduction and literature review: group 2 and the rest of group 1.
