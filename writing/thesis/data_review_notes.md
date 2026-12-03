# Data Section: Review Notes

*Review of `\section{Data}` (draft), 2 December 2026*

How to use this file:
- **Part A** is the corrected LaTeX. Paste it over the current section.
- **Part B** lists what was changed.
- **Part C** is the to-do list for the extensions.

Outside facts in Part C (policies, events, papers) are from the reviewer's own knowledge. Check them before citing.

---

## Part A: Revised text (drop-in replacement)

The content is unchanged; only language and LaTeX are fixed. Placeholders (`xyz`, `[balbla]`, `Platzhalter-UNNFCC`, `(PLACEHOLDER)`) are kept on purpose.

```latex
\section{Data}

My empirical analysis is based on a country-by-month panel covering 36 European countries: the EU-27 plus non-EU neighbours such as Norway, Switzerland, the United Kingdom, the Western Balkans and Turkey. The estimation period runs from 2015 to 2024; later periods are excluded because of missing data. Russia, Ukraine and Belarus are excluded because they are directly affected by the war itself: they can serve neither as clean controls nor as comparable treated units. The treatment begins with Russia's full-scale invasion of Ukraine on 24 February 2022. To construct pre-war exposure, I mainly use the years 2017–2019 in order to avoid the years distorted by the pandemic. Depending on data source and availability, I construct three samples of different sizes: the main sample comprises 35 countries, the Eurostat-based panel 34 countries and the balanced panel 31 countries (see Appendix Table 1).

My main outcome variable is the carbon intensity of electricity generation, measured in $\mathrm{gCO_2e/kWh}$ and taken from \textcite{MonthlyElectricityData}. Emissions are calculated by applying fixed emission factors to each fuel type used for generation. The indicator therefore primarily reflects changes in the fuel mix rather than changes in emissions within a given fuel type. The emission factors in \textcite{MonthlyElectricityData} cover not only scope 1 but also scope 2 and 3 emissions of the respective fuel, i.e.\ its life-cycle emissions. These include emissions from the supply chain and from the production of the capital stock itself, which means that renewable energy sources also carry an emission factor. They further include upstream methane and other emissions from manufacturing or equivalent steps, all converted to $\mathrm{CO_2}$ equivalents over a 100-year time horizon. For a more detailed explanation of each fuel type, see \textcite{MonthlyElectricityData}.

It is important to note that these life-cycle emissions are generation-based rather than consumption-based. Countries with a high import share, such as Luxembourg (average import share xyz), are therefore heavily affected by a small residual. Nevertheless, generation-based accounting is the standard basis \parencite{Platzhalter-UNNFCC}, and it captures the mechanism behind the shock: if generators of a given fuel type are dispatched in response to the shock, the indicator reflects precisely this mechanism.

There are, however, caveats. First, the fixed emission factor for gas keeps the scope 2 and 3 emissions of gas-fired generation constant, even though a switch away from Russian pipeline gas towards more LNG has been shown to increase these emissions by [balbla]. Second, this approach neglects differences in emissions at plant level, which also vary. Nevertheless, the carbon intensity indicator should still provide a good estimate. This is because, as \textcite{MonthlyElectricityData} reports, some of the factors taken from 2017 are likely outdated today, since technological progress is not taken into account. Furthermore, the least efficient and dirtiest plants are dispatched first, since their marginal prices within a carbon pricing system are highest.

As the main exposure measure, I multiply the Russian share of gas supply by the gas share of the respective country's electricity generation:
\begin{equation}
  E_i = \mathit{RU}_i \times G_i,
\end{equation}
where $E_i$ is the exposure of country $i$, $\mathit{RU}_i$ the share of Russian gas in total gas supply and $G_i$ the gas share of generation. The intuition is that this dose captures the part of the supply shock that reaches the power sector. Two cases motivate the product: a country with 100\% Russian gas but no gas in power generation (e.g.\ Estonia) cannot switch fuels in the power sector, whereas a country with a large share of gas power but no Russian gas (e.g.\ Ireland) faces the price shock but not the supply loss. The measure itself is time-invariant and strictly fixed to the pre-war period 2017–2019 (with alternative time horizons as robustness checks), since the exposure itself is strongly shaped by the war.

The European gas market is highly interconnected, and individual Russian gas molecules cannot be traced: gas mixes in pipelines, hubs and storage facilities. A country buying ``German'' or ``Austrian'' gas was in fact largely buying Russian gas one or two steps upstream. Direct border crossings from Russia therefore understate dependence. For this reason, I compute the Russian share $\mathit{RU}_i$ in a similar way to \textcite{PowerSubstitutionGreat} and \textcite{Eurostat}. Eurostat's indicator nrg\_ind\_id\_gas \parencite{eurostat} attempts to address this problem. However, since it relies solely on declared origins and takes only one transit step into account, important information is missing. I therefore compute the share using a flow-based network: I adopt Eurostat's accounting logic but apply it to physical cross-border flows, and I solve the entire network at once instead of stopping after one transit step.

I assume that gas mixes proportionally within each country and trace the Russian share through the network. I use monthly physical gas trade flows by border point from \textcite{GasTradeFlows}. Gas flows from Ukraine and Belarus are counted as Russian gas. Gaps after 2021 are filled with data from \textcite{ENTSOG}. Since this source only covers the last five years, missing data for 2019–2020 are imputed using a seasonal carry-forward: a missing month is assigned the mean of the same calendar month in the two preceding years. For example, a missing value for March 2019 at Emden is replaced by the mean of March 2017 and March 2018. In total, 4.3\% of import volume is imputed.

Furthermore, missing data for the Isaccea pipeline (Ukraine–Romania) are imputed, since Negru Vodă, the exit point from Romania towards Turkey, continues to report flows. As these are the entry and exit points of the same transit line, it is reasonable to assume that gas flowed through Isaccea in the respective months. I calculate the median ratio of Isaccea to Negru Vodă flows over the pre-2020 months and set the missing Isaccea flows equal to the Negru Vodă flows multiplied by this ratio. This raises the Russian share of Romanian gas from 4\% to 15\%. Without this fill, the shares of Bulgaria, Greece and North Macedonia would also drop substantially.

Since \textcite{GasTradeFlows} reports LNG arrivals per terminal but not the country of origin, I account for Russian LNG separately. To do so, I use data from \textcite{eurostatNaturalGasImports2026} and calculate the Russian LNG flows as $F_{\text{RU-LNG} \rightarrow c,t} = p_{c,y} \cdot \text{LNG}_{c,t}$, where $p_{c,y}$ is the share of Russian LNG in total LNG imports of country $c$ in year $y$, and $\text{LNG}_{c,t}$ is the LNG inflow reported in the gas trade flow data.

For every country, I add up what enters and what leaves. Imports and storage withdrawals form one pool of foreign gas, $\Phi_c = M_c + W_c$, while domestic production is kept separate and treated as non-Russian. Exports are assumed to come out of the foreign pool first, reflecting the transit role of some countries, consistent with the supply formula in \textcite{eurostatNaturalGasImport2026}. Only when a country exports more than its foreign pool is the excess taken as domestic gas. The Russian share of the gas that remains in country $c$ is thus

\begin{equation}
  \mathit{RU}_c =
  \begin{cases}
    \bigl[(\mathbf{I}-\mathbf{A})^{-1}\mathbf{b}\bigr]_c \,
    \dfrac{\Phi_c - X_c}{\Phi_c - X_c + P_c} & \text{if } \Phi_c > X_c,\\[6pt]
    0 & \text{otherwise,}
  \end{cases}
\end{equation}
where
\begin{equation}
  A_{cj} = \frac{F_{j \to c}\, r_j}{\Phi_c}, \qquad
  b_c = \frac{F_{\mathrm{RU} \to c} + \pi_c W_c}{\Phi_c}, \qquad
  r_j = \frac{\min(\Phi_j,\, X_j)}{X_j} \;\; (r_j = 0 \text{ if } X_j = 0).
\end{equation}

Here $M_c$ denotes imports (pipeline and LNG), $W_c$ gas withdrawn from storage, $X_c$ exports and $P_c$ domestic production. $F_{j \to c}$ is the physical gas flow from country $j$ to country $c$, and $F_{\mathrm{RU} \to c}$ the flow entering $c$ directly from a Russian source (Russia, Belarus or Russian LNG). $r_j$ is the re-export ratio of country $j$, i.e.\ the part of its exports that is foreign gas, and $\pi_c$ is the Russian share of gas withdrawn from storage, based on injections over the previous twelve months. The term $\bigl[(\mathbf{I}-\mathbf{A})^{-1}\mathbf{b}\bigr]_c$ is the Russian share of country $c$'s foreign-gas pool: $\mathbf{b}$ captures gas that is Russian when it enters the network, and $\mathbf{A}$ the gas passed on between countries. Because each country's share depends on those of its suppliers, all countries are solved simultaneously. The second factor scales this share to the gas that stays in the country after exports, including domestic production. The resulting exposure for the main period is illustrated in (PLACEHOLDER).

The gas share of electricity generation is taken from \textcite{eurostatProductionElectricityDerived2022}. For countries for which Eurostat does not report data, \textcite{MonthlyElectricityData} is used as a fallback.

The control variables capture the pre-war structure of each country, such as the coal share, the renewable share and the solid-fuel capacity share, taken from \textcite{eurostat}. Weather and capacity variables are taken from \textcite{copernicusc3sGlobalClimateEnergy2026} at the country-month level, namely installed-capacity-weighted total precipitation, the solar photovoltaic capacity factor, the onshore wind power capacity factor, energy degree days, cooling degree days and heating degree days.

\subsection{Descriptive statistics}

% =====================================================================
% REFERENCES & APPENDIX (Excluded from page limit)
% =====================================================================
\newpage
```

---

## Part B: Change log

- **Clarity:** "They are not treated as units, so there are no clean controls …" → "they can serve neither as clean controls nor as comparable treated units". This is an interpretation, so check that it's what you meant.
- **Grammar:** Exposure paragraph rewritten ("i take", "the the", "countrie", "russian", "suplpy", "horizonts"). The formula is now a displayed equation. "The product is taken for two points" → "Two cases motivate the product". The fragment "Since the exposure itself is highly shaped by the war." is attached to the previous sentence.
- **Grammar:** The fragment "Because the European gas market is highly interconnected, … cannot be traced:" is now a full sentence.
- **Grammar:** Controls paragraph rewritten (it had no main verb). "capability variabels" is read as "capacity variables"; "wheigted" → "weighted".
- **LaTeX:** `\text{LNG}{c,t}` → `\text{LNG}_{c,t}` and `p{c,y}` → `p_{c,y}`. Units are upright (`\mathrm{gCO_2e/kWh}`), `RU` is set as `\mathit{RU}`, quotes are ``` ``…'' ``` and `i.e.\`/`e.g.\` have correct spacing.
- **Citation:** `nrgindiodigas \textcite{eurostat}` → `nrg\_ind\_id\_gas \parencite{eurostat}`. ⚠️ Check the dataset code; it was reconstructed from the run-together string.
- **Tone:** "it is valid to assume" → "it is reasonable to assume". "illustraiting a transit logic of some countries" → "reflecting the transit role of some countries".
- **Grammar:** "remain imputed" → "are imputed". "However, there are caveats" → "There are, however, caveats".

---

## Part C: To-do list for the extensions

### Priority overview

| Priority | Issue | Where |
|---|---|---|
| 🔴 Must fix | The merit-order sentence is backwards ("dirtiest plants dispatched first") | Caveats |
| 🔴 Must fix | The caveats paragraph argues against itself ("good estimate … because factors are outdated") | Caveats |
| 🔴 Must fix | Notation changes between $i$ and $c$; $\mathit{RU}_i$ and $\mathit{RU}_c$ aren't linked | Exposure / network |
| 🔴 Must fix | Citation keys: `eurostatNaturalGasImports2026` vs `eurostatNaturalGasImport2026`, and `Eurostat` vs `eurostat` | Network |
| 🟠 Should add | How monthly network shares become the 2017–2019 exposure | Network |
| 🟠 Should add | Validation against Eurostat's declared-origin indicator | Network |
| 🟠 Should add | What happens to storage injections in the balance | Network |
| 🟠 Should add | 2022 confounders (French nuclear, drought, Iberian price cap, coal reserve plants) | Controls |
| 🟡 Nice to have | Which way the measurement error in the outcome biases the estimates | Caveats |
| 🟡 Nice to have | A methodological reference for the continuous-exposure design | Exposure |

### Placeholders to fill

- [ ] `xyz`: Luxembourg's average import share
- [ ] `[balbla]`: sourced number for the increase in LNG upstream emissions
- [ ] `Platzhalter-UNNFCC`: real citation for generation-based accounting as the standard
- [ ] `(PLACEHOLDER)`: figure reference for the exposure map (`\ref{fig:...}`)
- [ ] "Appendix Table 1" → `\ref{tab:...}`

### 1. Sample and period

**Expand**
- [ ] Name the countries. "Such as" leaves readers guessing. Give the full list in the appendix table and the count by group in the text (EU-27 + X).
- [ ] Explain 36 → 35 → 34 → 31: which countries drop out of each sample and why. Readers will ask whether attrition is related to exposure, for example if high-exposure Western Balkan countries are the ones missing from the balanced panel.
- [ ] Why the panel starts in 2015: data availability, or a long enough pre-period for pre-trends?
- [ ] "Later periods excluded because of missing data": say which variable is missing after 2024. ERA5 runs to October 2026, so it must be the outcome or the gas flows.

**Mention**
- [ ] **Anticipation.** Gas prices were already rising sharply in the second half of 2021, and Gazprom kept its EU storage low before the invasion. Address whether February 2022 is the right cut-off and point to the event-study pre-period coefficients.
- [ ] **Monthly coding.** Is February 2022 treated, or does treatment start in March 2022?
- [ ] **Why 2021 is excluded from the exposure window.** The pandemic explains 2020. The stronger reason for 2021 is that Russian supply behaviour then is arguably already part of the treatment.
- [ ] **Isolated systems.** Cyprus has no gas grid and Malta is LNG-only, so their exposure is close to zero by construction. Say whether they're in the sample and how they enter the network.

### 2. Outcome variable

**Expand**
- [ ] **Why intensity rather than total emissions.** This is the most important missing justification. Intensity separates the **fuel-switching channel** (what $E_i$ targets) from the **demand-reduction channel**: demand fell in 2022, which lowers total emissions mechanically, but intensity is not affected by that scale effect.
- [ ] **Ember's underlying sources** (ENTSO-E, Eurostat, national statistics). Some monthly values for non-EU countries may be estimated, so measurement error isn't uniform. Check which countries are affected.
- [ ] **Factor table.** Give the life-cycle factors for gas, hard coal, lignite, oil, biomass and the renewables, so the size of gas-to-coal switching is concrete.

**Mention**
- [ ] Alternative outcomes for robustness checks: fuel shares (gas, coal, lignite), a scope 1 intensity, and annual EU ETS verified emissions as an external check.

### 3. Generation-based vs consumption-based accounting

**Expand**
- [ ] Spell out the Luxembourg problem. With small domestic generation, a few plants switching on or off move intensity a lot, and that intensity isn't representative of the electricity actually consumed.
- [ ] Say how it's handled: weighting by generation, dropping high-import countries as a robustness check, or winsorising.

**Mention**
- [ ] A consumption-based, flow-traced intensity would follow the same logic as the gas network. Even without building it, say the generation-based choice is deliberate, because dispatch happens where the plant is.
- [ ] **Cross-border leakage.** If an exposed country cuts gas generation and imports electricity instead, emissions move abroad. Discuss what that means for interpreting the coefficient (a SUTVA or spillover issue).

### 4. Caveats (restructure)

**Fix: rebuild the paragraph around which way the bias goes**
- [ ] *Fixed gas factor and the LNG switch.* LNG has higher upstream emissions (liquefaction, shipping, regasification). With a fixed factor, the indicator **understates** the life-cycle increase after 2022. Note that Russian pipeline gas also has high upstream emissions (long-distance transport, methane leakage), so check in the literature that the net effect is positive.
- [ ] *Fixed plant-level factors.* If the coal plants reactivated in 2022 were old, inefficient units (Germany reactivated reserve coal capacity, for example), their true emissions are *above* the average factor. That is again an **understatement**.
- [ ] *Conclusion.* If both biases go the same way, the estimates are a **conservative lower bound**. That is stronger than "should still provide a good estimate".
- [ ] **Merit order.** Plants are dispatched in order of *rising* marginal cost; under carbon pricing, high-emission plants run *later*. Intended point: the marginal (dirtiest) plants are the ones whose dispatch responds to the shock, and they emit more than the average factor assumes.

**Mention**
- [ ] **Carbon pricing differs across the sample.** EU members are in the EU ETS, the UK has the UK ETS, Switzerland's system is linked to the EU ETS, and the Western Balkans and Turkey have no comparable carbon price. The merit-order argument applies unevenly, which could also be a heterogeneity analysis.

### 5. Exposure measure

**Expand**
- [ ] **Why a product.** It's an interaction. As a robustness check, enter $\mathit{RU}_i$ and $G_i$ separately to show that the effect comes from their combination.
- [ ] **The price channel is common.** Following from the Ireland example, the price shock hit all integrated markets and is absorbed by time fixed effects. $E_i$ therefore identifies the **differential effect of the physical supply loss**. This is the core of the identification, so make it explicit.
- [ ] **Role in estimation.** Say whether $E_i$ is the treatment intensity (DiD/event study) or the instrument (2SLS), and point forward to the methods section.
- [ ] **Aggregation.** Is it the mean of monthly products, the product of period means, or volume-weighted? These differ when $\mathit{RU}$ and $G$ co-vary seasonally.
- [ ] **Distribution.** Give the range, mean, median and the top and bottom countries, plus the correlation between $\mathit{RU}_i$ and $G_i$. Show where the identifying variation comes from.

**Mention**
- [ ] **Methodological reference.** Continuous-treatment DiD (Callaway, Goodman-Bacon & Sant'Anna, "Difference-in-differences with a continuous treatment"). If the design is shift-share-like, also exogenous shares (Goldsmith-Pinkham, Sorkin & Swift 2020). Check both.
- [ ] **Exogeneity.** Pre-war dependence came from historical pipeline infrastructure and long-term contracts, not from 2022 decisions about the power sector. Argue why it's plausibly unrelated to *future trends* in carbon intensity.

### 6. Why a network approach

**Expand**
- [ ] **Validation against Eurostat.** Show a scatter or table comparing the network-based $\mathit{RU}_i$ with Eurostat's declared-origin indicator, and name the countries with the largest differences (likely candidates: Austria/Baumgarten, Czechia, Slovakia, Germany as a re-exporter, the Balkans downstream of Romania). This is the main methodological contribution of the section, so make it visible.
- [ ] **Physical vs declared flows.** Physical flows ignore contracts, swaps and virtual reverse flows. A country can contractually buy Norwegian gas while physically receiving a Russian-dominated mix. That is intended, so say so.

**Mention**
- [ ] **Russian entry points.** List the routes counted as Russian: Nord Stream, Yamal via Belarus, transit via Ukraine, TurkStream (from 2020: Turkey → Bulgaria/Serbia/Hungary), Blue Stream (Turkey) and Russian LNG. Ideally as a border-point table.
- [ ] **Citation sentence.** Eurostat is cited twice in a row. Say what comes from which source: the method from `PowerSubstitutionGreat`, the accounting logic from Eurostat.

### 7–8. Sources and imputation

**Expand**
- [ ] **ENTSOG coverage.** Replace "the last five years" with an actual start date.
- [ ] **Concentration of the imputed volume.** 4.3% is small overall, but if it's concentrated at one key point (Emden? Isaccea?) for one country, that country's share could move a lot. Add an appendix table by country, or a robustness check without imputed months.
- [ ] **Isaccea.** Report the median ratio and the number of filled months. 4% → 15% for Romania is a large jump, so show the ratio is stable. Explain the Romanian offtake between Isaccea and Negru Vodă, which is why the ratio isn't 1.

**Mention**
- [ ] **Why Ukrainian flows count as Russian.** Since late 2015 Ukraine hasn't imported gas directly from Russia, so flows *from* Ukraine into the EU are transit of Russian gas. Say this, so readers don't think Ukrainian domestic production is counted as Russian.

### 9. Russian LNG

- [ ] $p_{c,y}$ is annual but applied to monthly flows. That assumes cargoes are spread evenly within the year; the error should largely cancel out over the 2017–2019 average.
- [ ] Name the main source (Yamal LNG, from late 2017) and the countries that matter (France, Spain, Belgium, the Netherlands). The 2017 values are close to zero; say so.

### 10–11. Network formula

- [ ] **Storage injections.** The balance has $W_c$ but no injections. Are they netted against imports, ignored, or part of the pool? This affects $\Phi_c$ in summer.
- [ ] **Define $\pi_c$** precisely, e.g. the Russian share of the pool in injection months, weighted by injection volume over the previous 12 months. A short formula or footnote.
- [ ] **Solvability.** $(\mathbf{I}-\mathbf{A})^{-1}$ exists because row sums of $\mathbf{A}$ are at most 1, with strict inequality where Russian or domestic sources enter. A footnote is enough.
- [ ] **Time dimension.** The formula has no $t$. Say it's solved month by month, then averaged over 2017–2019, and how the average is weighted.
- [ ] **Notation.** Use one index ($c$ or $i$) throughout, or define $\mathit{RU}_i \equiv \overline{\mathit{RU}}_{c}$ for 2017–2019.
- [ ] **Page limit.** Keep the intuition and the main equation in the text; move the definitions, the Isaccea fill and the LNG adjustment to the appendix (possibly based on `gas_tracing_formulas.tex`).

### 12. Gas share of generation

- [ ] **Definition.** Gross or net generation? How is CHP handled?
- [ ] **Fallback countries.** List the countries that use Ember instead of Eurostat and summarise the Ember vs Eurostat check (correlation or mean difference in the overlapping countries) in one sentence.
- [ ] **Citation vintage.** `eurostatProductionElectricityDerived2022` is a 2022 key while the others are 2026. Make sure it's the version you actually downloaded.

### 13. Controls

**Expand**
- [ ] **Time-invariant controls** (coal, renewable and solid-fuel capacity shares) are absorbed by country fixed effects unless interacted with time or the post-period. Say how they enter the model.
- [ ] **Why each weather variable.** Precipitation stands for hydro, the PV and wind capacity factors for renewable output, and degree days for heating and cooling demand (heating competes with power for gas). One clause each.
- [ ] **Check the name "energy degree days"** against the C3S variable name.

**Mention: 2022 confounders.** Say which the controls absorb and which are handled with robustness checks:
- [ ] French nuclear outages (corrosion inspections) pushed up gas and coal generation in interconnected markets.
- [ ] The 2022 drought cut hydro (Iberia, Italy, the Alps, southern Norway); the precipitation control partly covers this.
- [ ] The Iberian exception, a gas price cap for power generation in Spain and Portugal from mid-2022. Consider a robustness check excluding ES/PT.
- [ ] The EU gas demand reduction regulation (voluntary 15% target from August 2022) and national measures such as reactivating coal reserve plants.

### 14. Descriptive statistics (still empty)

- [ ] **Summary table** (mean, SD, min, max) of the outcome, $E_i$, $\mathit{RU}_i$, $G_i$ and the controls, split pre/post.
- [ ] **Map of $E_i$** (exposure maps already exist in `output/figures`).
- [ ] **Time-series plot** of carbon intensity for high- vs low-exposure countries (median split) with a vertical line at February 2022. This previews the result and the pre-trends.
- [ ] **Scatter of $\mathit{RU}_i$ against $G_i$**, showing where the identifying variation comes from.
- [ ] Optionally, the **network vs Eurostat comparison**, if it doesn't go in section 6.

### Proposed structure for the whole section

1. Sample and period
2. Outcome: carbon intensity (definition → why intensity → caveats and direction of bias)
3. Exposure: intuition and formula for $E_i$ → network method for $\mathit{RU}_i$ (details in the appendix) → $G_i$
4. Controls and confounders
5. Descriptive statistics
