# Table notes

One section per table: file, placement, suggested label, caption and notes, and the LaTeX block to paste into Overleaf (paths as in the Overleaf project, which sync_overleaf.ps1 fills with output/). Preamble: \usepackage{booktabs, amssymb}. Written by the scripts in code/; do not edit by hand.

## tab_exposure_by_country.tex

- **file:** `tab_exposure_by_country.tex`
- **placement:** Appendix (35 rows); refer to it where the text discusses the distribution of $E_i$
- **label:** `tab:exposure`
- **caption:** Exposure to Russian gas by country, 2017--2019
- **notes:** Main sample (35 countries), sorted by exposure. $E_i = \mathit{RU}_i \times G_i$, base period 2017--2019. $\mathit{RU}_i$: Russian share of gas supply; Flows: network solved on physical flows (main measure); Eurostat: Eurostat's formula on declared origins (none for Austria, which reports no origins). $G_i$: gas share of gross electricity generation. Imputed: share of the gas entering the country in 2017--2019 that is imputed (Table~\ref{tab:flow_coverage}). CI: mean carbon intensity of generation (life-cycle, gCO$_2$e/kWh). Sample: included in the Eurostat-based and the balanced sample (Table~\ref{tab:samples}). $^{\mathrm{a}}$~$\mathit{RU}_i$ from Eurostat's formula (no reliable monthly flow data). $^{\mathrm{b}}$~$G_i$ from Ember (no Eurostat value). $^{\mathrm{c}}$~No gas network; $E_i = 0$ by construction. $^{\mathrm{d}}$~Fewer than 36 months in 2017--2019. Sources: IEA Gas Trade Flows, ENTSOG, Eurostat (nrg\_ti\_gas, nrg\_te\_gas, nrg\_cb\_gas, nrg\_cb\_gasm), Eurostat nrg\_bal\_peh, Ember.

```latex
\begin{table}[htbp]
  \centering
  \caption{Exposure to Russian gas by country, 2017--2019}
  \label{tab:exposure}
  \small
  \input{output/tables/descriptives/tab_exposure_by_country}
  \par\medskip
  \begin{minipage}{\linewidth}\footnotesize \textit{Notes:} Main sample (35 countries), sorted by exposure. $E_i = \mathit{RU}_i \times G_i$, base period 2017--2019. $\mathit{RU}_i$: Russian share of gas supply; Flows: network solved on physical flows (main measure); Eurostat: Eurostat's formula on declared origins (none for Austria, which reports no origins). $G_i$: gas share of gross electricity generation. Imputed: share of the gas entering the country in 2017--2019 that is imputed (Table~\ref{tab:flow_coverage}). CI: mean carbon intensity of generation (life-cycle, gCO$_2$e/kWh). Sample: included in the Eurostat-based and the balanced sample (Table~\ref{tab:samples}). $^{\mathrm{a}}$~$\mathit{RU}_i$ from Eurostat's formula (no reliable monthly flow data). $^{\mathrm{b}}$~$G_i$ from Ember (no Eurostat value). $^{\mathrm{c}}$~No gas network; $E_i = 0$ by construction. $^{\mathrm{d}}$~Fewer than 36 months in 2017--2019. Sources: IEA Gas Trade Flows, ENTSOG, Eurostat (nrg\_ti\_gas, nrg\_te\_gas, nrg\_cb\_gas, nrg\_cb\_gasm), Eurostat nrg\_bal\_peh, Ember.\end{minipage}
\end{table}
```

## tab_flow_coverage_country.tex

- **file:** `tab_flow_coverage_country.tex`
- **placement:** Optional appendix table; one sentence in the text may be enough
- **label:** `tab:flow_coverage_country`
- **caption:** Imputed gas flows by country, 2017--2019
- **notes:** Countries with at least 0.01 bcm per year of imputed gas in 2017--2019; in all other main-sample countries the imputed volume is smaller or zero. bcm/year: gas entering the country (gross, mean 2017--2019). Imputed: share of that volume that is imputed (same calendar month of the two preceding years, or the Isaccea fill for Romania). Point-months: border point $\times$ direction $\times$ month cells imputed. Sources: IEA Gas Trade Flows, ENTSOG Transparency Platform.

```latex
\begin{table}[htbp]
  \centering
  \caption{Imputed gas flows by country, 2017--2019}
  \label{tab:flow_coverage_country}
  \small
  \input{output/tables/descriptives/tab_flow_coverage_country}
  \par\medskip
  \begin{minipage}{\linewidth}\footnotesize \textit{Notes:} Countries with at least 0.01 bcm per year of imputed gas in 2017--2019; in all other main-sample countries the imputed volume is smaller or zero. bcm/year: gas entering the country (gross, mean 2017--2019). Imputed: share of that volume that is imputed (same calendar month of the two preceding years, or the Isaccea fill for Romania). Point-months: border point $\times$ direction $\times$ month cells imputed. Sources: IEA Gas Trade Flows, ENTSOG Transparency Platform.\end{minipage}
\end{table}
```

## tab_flow_coverage_year.tex

- **file:** `tab_flow_coverage_year.tex`
- **placement:** Appendix (data); cite the 2017--2019 row in the text
- **label:** `tab:flow_coverage`
- **caption:** Coverage of the gas flow data
- **notes:** Gas entering the 35 main-sample countries through border points and LNG terminals, summed over all points and months (gross, so transit gas is counted at every border it crosses). IEA: values reported in the IEA Gas Trade Flows. ENTSOG: missing IEA months filled with ENTSOG physical flows (available from January 2021), converted from GWh with a factor calibrated per point on the months both sources report. Imputed: mean of the same calendar month in the two preceding years at that point. Isaccea: five months in 2017--2019 that the IEA records as zero, set to the Negru Vod\u{a} flow times 1.046 (median ratio of the two ends of the Trans-Balkan line). Point-months: border point $\times$ direction $\times$ month cells filled by each method; gaps: cells with no value from any source at points that carried gas before, set to zero. The 2017--2019 row gives bcm per year and shares over the three years. Sources: IEA Gas Trade Flows, ENTSOG Transparency Platform.

```latex
\begin{table}[htbp]
  \centering
  \caption{Coverage of the gas flow data}
  \label{tab:flow_coverage}
  \input{output/tables/descriptives/tab_flow_coverage_year}
  \par\medskip
  \begin{minipage}{\linewidth}\footnotesize \textit{Notes:} Gas entering the 35 main-sample countries through border points and LNG terminals, summed over all points and months (gross, so transit gas is counted at every border it crosses). IEA: values reported in the IEA Gas Trade Flows. ENTSOG: missing IEA months filled with ENTSOG physical flows (available from January 2021), converted from GWh with a factor calibrated per point on the months both sources report. Imputed: mean of the same calendar month in the two preceding years at that point. Isaccea: five months in 2017--2019 that the IEA records as zero, set to the Negru Vod\u{a} flow times 1.046 (median ratio of the two ends of the Trans-Balkan line). Point-months: border point $\times$ direction $\times$ month cells filled by each method; gaps: cells with no value from any source at points that carried gas before, set to zero. The 2017--2019 row gives bcm per year and shares over the three years. Sources: IEA Gas Trade Flows, ENTSOG Transparency Platform.\end{minipage}
\end{table}
```

## tab_samples.tex

- **file:** `tab_samples.tex`
- **placement:** Main text, sample section (or a footnote-sized table in the appendix)
- **label:** `tab:samples`
- **caption:** Estimation samples
- **notes:** The panel covers 36 European countries; Russia, Ukraine and Belarus are not included. Main: flow-based exposure available and at least 12 months of electricity data in 2017--2019 (Kosovo: Ember data start in January 2022). Eurostat exposure: the Eurostat-based Russian share is also available. Balanced: carbon intensity observed in every month from January 2017 to December 2024.

```latex
\begin{table}[htbp]
  \centering
  \caption{Estimation samples}
  \label{tab:samples}
  \input{output/tables/descriptives/tab_samples}
  \par\medskip
  \begin{minipage}{\linewidth}\footnotesize \textit{Notes:} The panel covers 36 European countries; Russia, Ukraine and Belarus are not included. Main: flow-based exposure available and at least 12 months of electricity data in 2017--2019 (Kosovo: Ember data start in January 2022). Eurostat exposure: the Eurostat-based Russian share is also available. Balanced: carbon intensity observed in every month from January 2017 to December 2024.\end{minipage}
\end{table}
```

## tab_summary_stats.tex

- **file:** `tab_summary_stats.tex`
- **placement:** Main text, descriptive statistics
- **label:** `tab:summary`
- **caption:** Summary statistics
- **notes:** Main sample, 35 countries. Panel A: country-month observations, January 2015 to December 2024 (N = 3,938 over both periods). Pre: January 2015 -- February 2022; post: March 2022 -- December 2024. Difference: post mean minus pre mean. Generation shares and carbon intensity (life-cycle) from Ember; net imports relative to demand. Russian share: monthly flow-based share of gas supply. Weather: ERA5-based energy indicators (Copernicus C3S), country level; degree days per month, capacity factors between 0 and 1, precipitation weighted by installed hydro capacity. Panel B: one observation per country, base period 2017--2019; the Eurostat-based share is missing for Austria (no declared origins) and Switzerland. Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat (nrg\_ti\_gas, nrg\_te\_gas, nrg\_cb\_gas, nrg\_cb\_gasm), Eurostat nrg\_bal\_peh, Copernicus C3S.

```latex
\begin{table}[htbp]
  \centering
  \caption{Summary statistics}
  \label{tab:summary}
  \small
  \input{output/tables/descriptives/tab_summary_stats}
  \par\medskip
  \begin{minipage}{\linewidth}\footnotesize \textit{Notes:} Main sample, 35 countries. Panel A: country-month observations, January 2015 to December 2024 (N = 3,938 over both periods). Pre: January 2015 -- February 2022; post: March 2022 -- December 2024. Difference: post mean minus pre mean. Generation shares and carbon intensity (life-cycle) from Ember; net imports relative to demand. Russian share: monthly flow-based share of gas supply. Weather: ERA5-based energy indicators (Copernicus C3S), country level; degree days per month, capacity factors between 0 and 1, precipitation weighted by installed hydro capacity. Panel B: one observation per country, base period 2017--2019; the Eurostat-based share is missing for Austria (no declared origins) and Switzerland. Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat (nrg\_ti\_gas, nrg\_te\_gas, nrg\_cb\_gas, nrg\_cb\_gasm), Eurostat nrg\_bal\_peh, Copernicus C3S.\end{minipage}
\end{table}
```

