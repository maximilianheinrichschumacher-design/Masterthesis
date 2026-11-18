################################################################################
# style_preview.R: five candidate figure styles for the whole thesis
# Renders the same three charts (Germany) in each style:
#   carbon intensity (time series), generation by fuel with demand (stacked
#   bars), Russian share of gas supply (two series)
# Output: output/figures/style_preview/style_<n>.png
# All fuel palettes pass the adjacent-pair colour-blind and normal-vision
# checks (dataviz validate_palette.js, 18 Nov 2026).
################################################################################

source("code/00_setup.R")
library(ggplot2)
library(patchwork)

panel <- readRDS(file.path(dir_processed, "final_panel.rds"))
eurostat_long <- readRDS(file.path(dir_processed, "gas_origin_eurostat_long.rds"))
out_dir <- file.path(dir_figures, "style_preview")
dir.create(out_dir, showWarnings = FALSE)

iso  <- "DEU"
from <- as.Date("2015-01-01"); to <- as.Date("2024-12-01")
event_date <- as.Date("2022-02-01")
base_from <- as.Date("2017-01-01"); base_to <- as.Date("2019-12-31")
roll12 <- function(x) as.numeric(stats::filter(x, rep(1 / 12, 12), sides = 2))

d <- panel |>
  filter(iso_3_code == iso, date >= from, date <= to) |>
  arrange(date)

mix_raw <- d |>
  group_by(year) |>
  summarise(Coal = sum(generation_t_wh_coal), Gas = sum(generation_t_wh_gas),
            Nuclear = sum(generation_t_wh_nuclear), Hydro = sum(generation_t_wh_hydro),
            `Wind & solar` = sum(generation_t_wh_wind + generation_t_wh_solar),
            total = sum(generation_t_wh_total_generation),
            demand = sum(generation_t_wh_demand), .groups = "drop") |>
  mutate(Other = pmax(total - Coal - Gas - Nuclear - Hydro - `Wind & solar`, 0))

es <- eurostat_long |>
  filter(iso3 == iso, year >= 2015, year <= 2024) |>
  transmute(x0 = make_date(year, 1, 1), x1 = make_date(year, 12, 31),
            share = es_share_supply)


# ---- The five styles ----------------------------------------------------------
styles <- list(

  `1` = list(
    name = "Journal",
    desc = "Serif type (Cambria), axis lines and ticks, no grid, white background. Close to how AER / JEEM print figures.",
    font = "Cambria", bg = "white", panel_bg = "white",
    fuels = c(Coal = "#4d4d4d", Gas = "#c8742c", Nuclear = "#a8487a",
              Hydro = "#3b75af", `Wind & solar` = "#5c9e4a", Other = "#bdbdbd"),
    line = "#1f1f1f", line_light = "#b0b0b0", flows = "#3b75af", eurostat = "#c8742c",
    shade = "#efefef", grid = FALSE, axis_lines = TRUE, frame = FALSE,
    direct_labels = FALSE
  ),

  `2` = list(
    name = "Clean sans",
    desc = "Sans serif (Calibri), light horizontal grid only, no axis lines, Okabe-Ito colours, direct labels instead of legends where possible.",
    font = "Calibri", bg = "white", panel_bg = "white",
    fuels = c(Coal = "#444444", Gas = "#E69F00", Nuclear = "#CC79A7",
              Hydro = "#0072B2", `Wind & solar` = "#009E73", Other = "#BBBBBB"),
    line = "#0072B2", line_light = "#a9cbe8", flows = "#0072B2", eurostat = "#D55E00",
    shade = "#f2f2f2", grid = TRUE, axis_lines = FALSE, frame = FALSE,
    direct_labels = TRUE
  ),

  `3` = list(
    name = "Soft editorial",
    desc = "Humanist sans (Corbel), warm off-white panels with white grid, muted earthy colours, bold titles.",
    font = "Corbel", bg = "white", panel_bg = "#f6f3ee",
    fuels = c(Coal = "#3d405b", Gas = "#e07a5f", Nuclear = "#7d5ba6",
              Hydro = "#5fa8a0", `Wind & solar` = "#e0a526", Other = "#d3cdc1"),
    line = "#3d405b", line_light = "#b9b9c6", flows = "#3d405b", eurostat = "#e07a5f",
    shade = "#ebe5da", grid = TRUE, axis_lines = FALSE, frame = FALSE,
    direct_labels = TRUE, grid_col = "white"
  ),

  `4` = list(
    name = "Technical framed",
    desc = "Condensed sans (Bahnschrift), framed panels, dotted grid, strong contrasting colours. Reads like a report or working paper.",
    font = "Bahnschrift", bg = "white", panel_bg = "white",
    fuels = c(Coal = "#1b263b", Gas = "#d1495b", Nuclear = "#8e7dbe",
              Hydro = "#00798c", `Wind & solar` = "#edae49", Other = "#a5a5a5"),
    line = "#1b263b", line_light = "#aab3c2", flows = "#00798c", eurostat = "#d1495b",
    shade = "#eef1f4", grid = TRUE, axis_lines = FALSE, frame = TRUE,
    direct_labels = FALSE, grid_type = "dotted"
  ),

  `5` = list(
    name = "Grey + accent",
    desc = "Story first (Candara): everything grey except what the argument is about. Coal and gas in colour, all low-carbon sources merged into one grey.",
    font = "Candara", bg = "white", panel_bg = "white",
    fuels = c(Coal = "#2f4b7c", Gas = "#e4572e", `Low-carbon` = "#9a9a9a", Other = "#d6d6d6"),
    line = "#2f4b7c", line_light = "#c9d1de", flows = "#2f4b7c", eurostat = "#e4572e",
    shade = "#f3f3f3", grid = TRUE, axis_lines = FALSE, frame = FALSE,
    direct_labels = TRUE, merge_low_carbon = TRUE
  )
)


# ---- Theme and charts -----------------------------------------------------------
style_theme <- function(s) {
  grid_col <- if (!is.null(s$grid_col)) s$grid_col else "#e3e3e3"
  t <- theme_minimal(base_size = 10, base_family = s$font) +
    theme(
      plot.background  = element_rect(fill = s$bg, colour = NA),
      panel.background = element_rect(fill = s$panel_bg, colour = NA),
      plot.title    = element_text(face = "bold", size = 11, colour = "#111111"),
      plot.subtitle = element_text(size = 8.5, colour = "#555555"),
      plot.title.position = "plot",
      axis.text  = element_text(colour = "#444444", size = 8.5),
      axis.title = element_text(colour = "#444444", size = 8.5),
      legend.text = element_text(size = 8.5),
      legend.title = element_blank(),
      panel.grid.minor = element_blank(),
      panel.grid.major.x = element_blank(),
      panel.grid.major.y = if (s$grid)
        element_line(colour = grid_col, linewidth = 0.35,
                     linetype = if (!is.null(s$grid_type)) s$grid_type else "solid")
      else element_blank()
    )
  if (s$axis_lines)
    t <- t + theme(axis.line = element_line(colour = "#222222", linewidth = 0.35),
                   axis.ticks = element_line(colour = "#222222", linewidth = 0.35),
                   axis.ticks.length = unit(-0.12, "cm") * -1)
  if (s$frame)
    t <- t + theme(panel.border = element_rect(colour = "#9aa3ad", fill = NA, linewidth = 0.5),
                   plot.title = element_text(face = "bold", size = 10.5, colour = "#1b263b"))
  t
}

chart_ci <- function(s) {
  ggplot(d, aes(date)) +
    annotate("rect", xmin = base_from, xmax = base_to, ymin = -Inf, ymax = Inf, fill = s$shade) +
    geom_vline(xintercept = event_date, linetype = "dashed", linewidth = 0.4, colour = "#555555") +
    geom_line(aes(y = ci_gen), colour = s$line_light, linewidth = 0.4) +
    geom_line(aes(y = roll12(ci_gen)), colour = s$line, linewidth = 1, na.rm = TRUE) +
    annotate("text", x = base_from + 40, y = Inf, label = "Base period", hjust = 0, vjust = 1.6,
             size = 2.7, colour = "#555555", family = s$font) +
    annotate("text", x = event_date + 40, y = Inf, label = "Invasion", hjust = 0, vjust = 1.6,
             size = 2.7, colour = "#555555", family = s$font) +
    scale_x_date(date_breaks = "2 years", date_labels = "%Y", expand = expansion(mult = 0.01)) +
    scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.08))) +
    labs(title = "Carbon intensity", subtitle = "gCO2e/kWh, monthly and 12-month mean",
         x = NULL, y = NULL) +
    style_theme(s)
}

chart_mix <- function(s) {
  mix <- mix_raw
  if (isTRUE(s$merge_low_carbon))
    mix <- mix |> mutate(`Low-carbon` = Nuclear + Hydro + `Wind & solar`)
  long <- mix |>
    tidyr::pivot_longer(any_of(names(s$fuels)), names_to = "fuel", values_to = "twh") |>
    mutate(fuel = factor(fuel, levels = names(s$fuels)))
  ggplot(long, aes(factor(year), twh)) +
    geom_col(aes(fill = fuel), width = 0.72, colour = s$panel_bg, linewidth = 0.35) +
    geom_errorbar(data = mix, aes(x = factor(year), ymin = demand, ymax = demand,
                                  linetype = "Demand"),
                  inherit.aes = FALSE, width = 0.9, linewidth = 0.8, colour = "#111111") +
    scale_fill_manual(values = s$fuels) +
    scale_linetype_manual(values = c(Demand = "solid")) +
    scale_x_discrete(breaks = as.character(seq(2015, 2024, 2))) +
    scale_y_continuous(expand = expansion(mult = c(0, 0.05))) +
    labs(title = "Generation by fuel", subtitle = "TWh per year; line = demand incl. net imports",
         x = NULL, y = NULL) +
    style_theme(s) +
    theme(legend.key.size = unit(0.35, "cm"))
}

chart_ru <- function(s) {
  fl <- d |> transmute(date, share = ru_sup_flow_m)
  p <- ggplot() +
    annotate("rect", xmin = base_from, xmax = base_to, ymin = -Inf, ymax = Inf, fill = s$shade) +
    geom_vline(xintercept = event_date, linetype = "dashed", linewidth = 0.4, colour = "#555555") +
    geom_line(data = fl, aes(date, share, colour = "Flows (monthly)"), linewidth = 0.6, na.rm = TRUE) +
    geom_segment(data = es, aes(x = x0, xend = x1, y = share, yend = share,
                                colour = "Eurostat (annual)"),
                 linewidth = 1.4, lineend = "round") +
    scale_colour_manual(values = c(`Flows (monthly)` = s$flows, `Eurostat (annual)` = s$eurostat)) +
    scale_x_date(date_breaks = "2 years", date_labels = "%Y", expand = expansion(mult = c(0.01, 0.01))) +
    scale_y_continuous(labels = scales::percent, limits = c(0, 1), expand = expansion(mult = c(0, 0.02))) +
    labs(title = "Russian share of gas supply", subtitle = "Physical flows and Eurostat formula",
         x = NULL, y = NULL) +
    style_theme(s)
  if (s$direct_labels) {
    p + guides(colour = "none") +
      annotate("text", x = as.Date("2015-03-01"), y = 0.92, label = "Flows (monthly)",
               hjust = 0, size = 2.9, colour = s$flows, family = s$font, fontface = "bold") +
      annotate("text", x = as.Date("2015-03-01"), y = 0.82, label = "Eurostat (annual)",
               hjust = 0, size = 2.9, colour = s$eurostat, family = s$font, fontface = "bold")
  } else {
    p + theme(legend.position = "inside", legend.position.inside = c(0.98, 0.98),
              legend.justification = c(1, 1),
              legend.background = element_rect(fill = s$bg, colour = NA))
  }
}

for (k in names(styles)) {
  s <- styles[[k]]
  page <- (chart_ci(s) | chart_mix(s) | chart_ru(s)) +
    plot_layout(widths = c(1, 1.15, 1)) +
    plot_annotation(
      title = sprintf("Style %s: %s", k, s$name),
      subtitle = s$desc,
      caption = "Germany. Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat.",
      theme = style_theme(s) + theme(plot.title = element_text(size = 15, face = "bold"),
                                     plot.subtitle = element_text(size = 9.5),
                                     plot.caption = element_text(size = 7.5, colour = "#666666", hjust = 0))
    )
  ggsave(file.path(out_dir, paste0("style_", k, ".png")), page, width = 12, height = 4.6,
         dpi = 170, bg = "white", type = "cairo")
}
