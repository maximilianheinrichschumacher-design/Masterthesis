################################################################################
# style_cream_preview.R: the reference-figure style applied to four charts
# Output: output/figures/style_preview/style_cream.png
################################################################################

source("code/00_setup.R")
source("code/theme_thesis.R")
library(patchwork)

panel <- readRDS(file.path(dir_processed, "final_panel.rds"))
eurostat_long <- readRDS(file.path(dir_processed, "gas_origin_eurostat_long.rds"))
out_dir <- file.path(dir_figures, "style_preview")

iso <- "DEU"
from <- as.Date("2015-01-01"); to <- as.Date("2024-12-01")
event_date <- as.Date("2022-02-01")
base_from <- as.Date("2017-01-01"); base_to <- as.Date("2019-12-31")
roll12 <- function(x) as.numeric(stats::filter(x, rep(1 / 12, 12), sides = 2))
d <- panel |> filter(iso_3_code == iso, date >= from, date <= to) |> arrange(date)

# ---- A: exposure by country (ranked bars, focal country highlighted) --------
# Exposure split into its two parts, as the reference splits bilateral / EU:
# bar length = exposure (flows); label = value
ex <- panel |>
  filter(main_sample) |>
  distinct(geo, iso_3_code, exposure_flow) |>
  filter(exposure_flow > 0) |>
  arrange(exposure_flow) |>
  mutate(geo = factor(geo, levels = geo), focal = iso_3_code == iso)

pA <- ggplot(ex, aes(exposure_flow, geo)) +
  geom_tile(data = filter(ex, focal), aes(x = max(ex$exposure_flow) * 0.6, y = geo),
            width = Inf, height = 1, fill = th_col$highlight, inherit.aes = FALSE) +
  geom_col(width = 0.68, fill = th_col$blue) +
  geom_text(aes(label = formatC(exposure_flow, format = "f", digits = 3)),
            hjust = -0.15, size = 3, colour = th_col$ink2, family = th_font) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.15))) +
  scale_y_discrete(limits = levels(ex$geo)) +
  labs(title = "Panel A: Exposure to Russian gas",
       subtitle = "Russian share of gas supply × gas share of generation, 2017–2019",
       x = NULL, y = NULL) +
  theme_thesis(grid = "x") +
  theme(axis.text.y = element_text(
    face = ifelse(levels(ex$geo) == as.character(ex$geo[ex$focal]), "bold", "plain"),
    colour = th_col$ink, size = 9.5))

# ---- B: carbon intensity -----------------------------------------------------
pB <- ggplot(d, aes(date)) +
  annotate("rect", xmin = base_from, xmax = base_to, ymin = -Inf, ymax = Inf,
           fill = th_col$shade) +
  geom_vline(xintercept = event_date, colour = th_col$ink3, linewidth = 0.4,
             linetype = "dashed") +
  geom_line(aes(y = ci_gen), colour = th_col$blue_light, linewidth = 0.45) +
  geom_line(aes(y = roll12(ci_gen)), colour = th_col$blue, linewidth = 1.1, na.rm = TRUE) +
  annotate("text", x = base_from + 60, y = 30, label = "Base period", hjust = 0,
           size = 3, colour = th_col$ink3, family = th_font) +
  annotate("text", x = event_date + 60, y = 30, label = "Invasion", hjust = 0,
           size = 3, colour = th_col$ink3, family = th_font) +
  scale_x_date(date_breaks = "2 years", date_labels = "%Y", expand = expansion(mult = 0.01)) +
  scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.05))) +
  labs(title = "Panel B: Carbon intensity, Germany",
       subtitle = "gCO2e/kWh, monthly and 12-month mean", x = NULL, y = NULL) +
  theme_thesis()

# ---- C: generation by fuel with demand ----------------------------------------
mix <- d |>
  group_by(year) |>
  summarise(Coal = sum(generation_t_wh_coal), Gas = sum(generation_t_wh_gas),
            Nuclear = sum(generation_t_wh_nuclear), Hydro = sum(generation_t_wh_hydro),
            `Wind & solar` = sum(generation_t_wh_wind + generation_t_wh_solar),
            total = sum(generation_t_wh_total_generation),
            demand = sum(generation_t_wh_demand), .groups = "drop") |>
  mutate(Other = pmax(total - Coal - Gas - Nuclear - Hydro - `Wind & solar`, 0))
long <- mix |>
  tidyr::pivot_longer(all_of(names(fuel_cols)), names_to = "fuel", values_to = "twh") |>
  mutate(fuel = factor(fuel, levels = names(fuel_cols)))

pC <- ggplot(long, aes(factor(year), twh)) +
  geom_col(aes(fill = fuel), width = 0.7, colour = th_col$bg, linewidth = 0.4) +
  geom_errorbar(data = mix, aes(x = factor(year), ymin = demand, ymax = demand,
                                linetype = "Demand"),
                inherit.aes = FALSE, width = 0.85, linewidth = 0.7, colour = th_col$ink) +
  scale_fill_manual(values = fuel_cols) +
  scale_linetype_manual(values = c(Demand = "solid")) +
  scale_x_discrete(breaks = as.character(seq(2015, 2024, 2))) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.04))) +
  labs(title = "Panel C: Generation by fuel, Germany",
       subtitle = "TWh per year; line = demand incl. net imports", x = NULL, y = NULL) +
  theme_thesis() +
  theme(legend.key.size = unit(0.32, "cm"))

# ---- D: Russian share, flows vs Eurostat ---------------------------------------
es <- eurostat_long |>
  filter(iso3 == iso, year >= 2015, year <= 2024) |>
  transmute(x0 = make_date(year, 1, 1), x1 = make_date(year, 12, 31), share = es_share_supply)
pD <- ggplot() +
  annotate("rect", xmin = base_from, xmax = base_to, ymin = -Inf, ymax = Inf,
           fill = th_col$shade) +
  geom_vline(xintercept = event_date, colour = th_col$ink3, linewidth = 0.4,
             linetype = "dashed") +
  geom_line(data = d, aes(date, ru_sup_flow_m, colour = "Flows (monthly)"),
            linewidth = 0.7, na.rm = TRUE) +
  geom_segment(data = es, aes(x = x0, xend = x1, y = share, yend = share,
                              colour = "Eurostat (annual)"),
               linewidth = 1.6, lineend = "round") +
  scale_colour_manual(values = c(`Flows (monthly)` = th_col$blue,
                                 `Eurostat (annual)` = th_col$accent),
                      breaks = c("Flows (monthly)", "Eurostat (annual)")) +
  scale_x_date(date_breaks = "2 years", date_labels = "%Y", expand = expansion(mult = 0.01)) +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1),
                     expand = expansion(mult = c(0, 0.02))) +
  labs(title = "Panel D: Russian share of gas supply, Germany",
       subtitle = "Physical flows and Eurostat formula", x = NULL, y = NULL) +
  theme_thesis() +
  legend_inside(0.98, 0.72)

page <- (pA | (pB / pC / pD)) +
  plot_layout(widths = c(1, 1.15)) +
  plot_annotation(
    caption = "Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat. Base period 2017–2019 shaded; dashed line: Russian invasion of Ukraine.",
    theme = theme_thesis()
  )

save_thesis(page, "style_cream", width = 12, height = 11, dir = out_dir)
