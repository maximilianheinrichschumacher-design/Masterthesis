# Figures: style and how to make new ones

All thesis figures use one style, **"Journal"**, defined once in `code/theme_thesis.R`. Never set fonts, colours or theme elements inside a figure script; change them in `theme_thesis.R` so every figure stays consistent. The reference output is `output/figures/country/DEU.pdf` (built by `code/3_describe/33_country_pages.R`).

**Since 3 Dec 2026:** figures are saved as **PDF only**, and the PDF carries **no title, subtitle or caption**. Those go into the LaTeX `\caption{}` and notes in Overleaf. Scripts still set them in `labs()`, and `save_thesis()` copies them into `NOTES.md` in the figure's folder before it removes them, as a draft for the LaTeX caption. Panel labels (`"A  Flows"`), facet strips and legends stay in the figure.

## The style in one list

- **Look:** white background, no grid, black axis lines (L shape) with short outward ticks. Close to how AER or JEEM print figures.
- **Type:** Cambria (serif). Titles are bold and left-aligned, starting with a panel letter: `"A  Carbon intensity of generation"` (two spaces after the letter). Subtitles in grey give the unit and what is shown: `"gCO2e/kWh; monthly (grey) and 12-month centred mean (black)"`.
- **Units go in the axis title** (the subtitle is removed when saving). Time axes need no title.
- **Time axes:** a tick every two years, labelled `%Y`. The base period 2017–2019 is shaded (`layer_base_period()`), and the invasion (Feb 2022) is a dashed line (`layer_invasion()`). Draw the shading and the line *before* the data, so they sit behind it.
- **Smoothing:** raw monthly values as a thin grey line (`th_col$line_raw`), the 12-month centred mean as a thicker black line (`th_col$line`).
- **Stacked bars:** fuels always in the order and colours of `fuel_cols`, with thin white gaps between segments (`colour = "white", linewidth = 0.3`). Demand or a reference value is shown as a black horizontal mark on each bar (`geom_errorbar` with `ymin = ymax`).
- **Legends:** no legend title. One series needs no legend (the title names it). With 2 series, put the legend inside the panel (`legend_inside()`) or label the lines directly at their end. Multi-panel pages collect shared fuel legends with `plot_layout(guides = "collect")`.
- **Captions:** sources and notes go in `labs(caption = ...)` or `plot_annotation(caption = ...)`. They end up in `NOTES.md`, not in the PDF.

## Fixed colours (`th_col`, `fuel_cols`)

| What | Colour | Object |
| --- | --- | --- |
| Coal | dark grey `#4d4d4d` | `fuel_cols["Coal"]` |
| Gas | ochre `#c8742c` | `fuel_cols["Gas"]` |
| Nuclear | raspberry `#a8487a` | `fuel_cols["Nuclear"]` |
| Hydro | blue `#3b75af` | `fuel_cols["Hydro"]` |
| Wind | green `#5c9e4a` | `fuel_cols["Wind"]` |
| Solar | yellow `#e8c13a` | `fuel_cols["Solar"]` |
| Other (bioenergy, other fossil, other renewables) | grey `#a9a9a9` | `fuel_cols["Other"]` |
| Russian share from flows | blue `#3b75af` | `th_col$flows` |
| Russian share from Eurostat | ochre `#c8742c` | `th_col$eurostat` |
| Highlighted year (e.g. 2022) | blue `#3b75af` | `th_col$current` |
| Base-period reference | black | `th_col$base` |
| Main single series | near black | `th_col$line` |
| Raw / unsmoothed series | grey | `th_col$line_raw` |

Maps use `th_seq_blue` (exposure), `th_seq_ochre` (levels such as carbon intensity) and `th_div` (changes: blue = falls, ochre = rises, grey = about zero). Use `theme_thesis_map()` for maps.

The fuel colours and the flows/Eurostat pair passed the colour-blind and normal-vision checks of the dataviz validator (18 Nov 2026). **If you change or add a colour, check it again:**

```
node <dataviz skill>/scripts/validate_palette.js "#4d4d4d,#c8742c,#a8487a,#3b75af,#5c9e4a,#e8c13a,#a9a9a9" --mode light
```

Coal and Other are greys on purpose, so they "fail" the lightness and chroma checks. What must pass are **CVD separation** and **Normal-vision floor**. Seven fuel colours is the ceiling (wind and solar were split on 18 Nov 2026). Never add an eighth: merge it into "Other".

## Template for a new panel chart

```r
source("code/00_setup.R")
source("code/theme_thesis.R")
library(patchwork)

panel <- readRDS(file.path(dir_processed, "final_panel.rds"))
d <- panel |> filter(iso_3_code == "DEU", main_period)

p <- ggplot(d, aes(date, ci_gen)) +
  layer_base_period() + layer_invasion() +            # behind the data
  geom_line(colour = th_col$line, linewidth = 0.8) +
  scale_x_date(date_breaks = "2 years", date_labels = "%Y",
               expand = expansion(mult = 0.01)) +
  scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.08))) +
  labs(title = "A  Carbon intensity of generation",
       subtitle = "gCO2e/kWh, monthly", x = NULL, y = NULL) +
  theme_thesis()                                       # grid = "y" if values must be read

save_thesis(p, "ci_deu", width = 6.5, height = 4, dir = fig_dir("descriptives"))  # PDF without title/caption
```

Several panels on one page: `(pA | pB) / (pC | pD) + plot_annotation(title = ..., caption = ...)`.
Several pages in one PDF: `save_thesis_pages(list(page1, page2), "name", width, height)`. It keeps the page title (e.g. the country name) and drops subtitle and caption.

## Sizes and files

- Full text width in the thesis: **6.5 in wide** (one panel) or a full page of **11 × 10.5 in** for the country pages (scaled down in LaTeX).
- Always save with `save_thesis()` / `save_thesis_pages()`. They embed the font via cairo, so the PDF looks the same in LaTeX. No PNGs.
- Folders (`fig_dir()`): `maps/`, `descriptives/`, `pipelines/`, `country/`. Tables: `output/tables/descriptives/` (LaTeX, bare `tabular`) and `output/tables/checks/` (CSV checks).
- File names: lower case with underscores (`map_exposure_flow`). Country pages are `country/<ISO3>.pdf`.
- Every figure is produced by a script in `code/`, never by hand, so it can be rebuilt after a data change.

## Checklist before a figure goes into the thesis

1. Panel letter for multi-panel figures; units on the axes or in the legend title.
2. Title, subtitle and sources set in `labs()` (they go to `NOTES.md` for the LaTeX caption).
3. Colours only from `th_col` / `fuel_cols` / the map scales.
4. Look at the PDF: overlapping labels, clipped text, an empty legend key, the legend on top of data.
5. Base period and invasion marked on every time axis.
