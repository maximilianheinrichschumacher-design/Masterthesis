################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 3_describe/34_russian_exposure_figures.R
#         (was sections 3 and 4 of 03_descriptives.R)
# Purpose: Descriptive figures by Russian exposure group (Part 2 of the
#          thesis; style: code/theme_thesis.R)
#
# Input:  data/processed/final_panel.rds (2_build/22_monthly_panel.R)
# Output: output/figures/descriptives/russian_share_groups.pdf   (was fig4)
#         output/figures/descriptives/ci_deviation_groups.pdf    (was fig5)
#         output/figures/descriptives/ci_change_vs_exposure.pdf  (was fig6)
#         output/figures/descriptives/cutoff_vs_kept.pdf         (was fig8)
# All PDFs without title, subtitle and caption (save_thesis); the text for
# the LaTeX caption and notes is in the labs() calls below.
################################################################################

source("code/00_setup.R")
source("code/theme_thesis.R")
library(patchwork)

panel <- readRDS(file.path(dir_processed, "final_panel.rds"))
dir_desc <- fig_dir("descriptives")


################################################################################
# 3. Cross-country descriptives by exposure group (focal country highlighted)
################################################################################
# Exposure groups: thirds of the main sample by exposure_flow (2017-2019).
# Group lines are unweighted means over countries (each country counts once).
# Quarterly values, as planned for the main event study.
#   Fig 4  Russian share of gas supply by group (did the shock hit as expected?)
#   Fig 5  carbon intensity, deviation from each country's 2017-2019 mean of
#          the same calendar month (removes seasons and country levels)
#   Fig 6  change in carbon intensity (2022 vs 2017-2019) against exposure

library(ggrepel)

grp <- panel |>
  filter(main_sample) |>
  distinct(iso_3_code, geo, exposure_flow) |>
  mutate(group = cut(exposure_flow,
                     breaks = quantile(exposure_flow, c(0, 1/3, 2/3, 1)),
                     labels = names(th_group_cols), include.lowest = TRUE))
grp_ranges <- grp |> group_by(group) |>
  summarise(n = n(), lo = min(exposure_flow), hi = max(exposure_flow), .groups = "drop")
grp_label <- with(grp_ranges, setNames(
  sprintf("%s (n = %d, %.3f–%.3f)", group, n, lo, hi), group))

# Group lines use a balanced sample, so countries entering or leaving do not
# move the averages: from 2017 (start of the base period), without the
# short-pre-period countries (BIH, HRV, LUX, TUR, XKX). Fig 4 additionally
# needs a flow value in every quarter (drops e.g. EST, LVA, NOR, MLT, whose
# monthly flows are missing or unreliable, and countries with flow gaps).
fig_from <- as.Date("2017-01-01"); fig_to <- as.Date("2024-12-01")

dq <- panel |>
  filter(main_sample, !short_pre, date >= fig_from, date <= fig_to) |>
  inner_join(grp |> select(iso_3_code, group), by = "iso_3_code") |>
  group_by(iso_3_code, month) |>
  mutate(ci_dev = ci_gen - mean(ci_gen[year %in% base_periods$main$years], na.rm = TRUE)) |>
  ungroup() |>
  mutate(quarter = floor_date(date, "quarter"))
n_quarters <- n_distinct(dq$quarter)

# Quarterly country values; keep countries observed in every quarter
country_quarters <- function(var) {
  dq |>
    group_by(iso_3_code, group, quarter) |>
    summarise(v = mean(.data[[var]], na.rm = TRUE), .groups = "drop") |>
    filter(is.finite(v)) |>
    group_by(iso_3_code) |>
    filter(n() == n_quarters) |>
    ungroup()
}

# Quarterly group means plus the focal country as its own series
group_series <- function(var, focal) {
  cq <- country_quarters(var)
  by_group <- cq |>
    group_by(group, quarter) |>
    summarise(v = mean(v), n = n_distinct(iso_3_code), .groups = "drop") |>
    mutate(series = as.character(group))
  foc <- dq |>
    filter(iso_3_code == focal) |>
    group_by(quarter) |>
    summarise(v = mean(.data[[var]], na.rm = TRUE), .groups = "drop") |>
    mutate(series = focal, n = 1L)
  out <- bind_rows(by_group, foc) |> filter(is.finite(v))
  attr(out, "countries") <- sort(unique(cq$iso_3_code))
  out
}

group_plot <- function(s, focal, title, subtitle, y_scale, y_title = NULL) {
  cols <- c(th_group_cols, setNames(th_focal, focal))
  ends <- s |> group_by(series) |> slice_max(quarter, n = 1) |> ungroup() |>
    mutate(lab = ifelse(series == focal, grp$geo[grp$iso_3_code == focal],
                        sprintf("%s (n = %d)", series, n)))
  ggplot(s, aes(quarter, v, colour = series)) +
    layer_base_period() + layer_invasion() +
    geom_hline(yintercept = 0, colour = th_col$ink3, linewidth = 0.3) +
    geom_line(data = filter(s, series != focal), linewidth = 0.9) +
    geom_line(data = filter(s, series == focal), linewidth = 1.1) +
    geom_point(data = filter(s, series == focal), size = 1.3) +
    geom_text_repel(data = ends, aes(label = lab), direction = "y", hjust = 0,
                    nudge_x = 60, segment.colour = NA, size = 3.2, family = th_font,
                    show.legend = FALSE) +
    scale_colour_manual(values = cols, guide = "none") +
    scale_x_date(breaks = seq(fig_from, fig_to, by = "1 year"), date_labels = "%Y",
                 expand = expansion(mult = c(0.01, 0.16))) +
    y_scale +
    coord_cartesian(clip = "off") +
    labs(title = title, subtitle = subtitle, x = NULL, y = y_title) +
    theme_thesis()
}

group_figures <- function(focal = "DEU") {
  # Fig 4
  p4 <- group_plot(group_series("ru_sup_flow_m", focal), focal,
    title = "Russian share of gas supply by exposure group",
    subtitle = "Quarterly mean of monthly shares (physical flows); groups = thirds of exposure 2017–2019",
    y_scale = scale_y_continuous(labels = scales::percent, limits = c(0, 1),
                                 expand = expansion(mult = c(0, 0.02))),
    y_title = "Russian share of gas supply")

  # Fig 5
  p5 <- group_plot(group_series("ci_dev", focal), focal,
    title = "Carbon intensity relative to the base period",
    subtitle = "gCO2e/kWh, deviation from each country's 2017–2019 mean of the same calendar month; quarterly means",
    y_scale = scale_y_continuous(expand = expansion(mult = 0.05)),
    y_title = "Deviation from 2017–2019 (gCO2e/kWh)")

  # Fig 6
  chg <- panel |>
    filter(main_sample) |>
    group_by(iso_3_code, geo) |>
    summarise(exposure = first(exposure_flow),
              ci_base = mean(ci_gen[year %in% base_periods$main$years], na.rm = TRUE),
              ci_2022 = mean(ci_gen[year == 2022], na.rm = TRUE),
              n_base  = sum(year %in% base_periods$main$years & !is.na(ci_gen)),
              .groups = "drop") |>
    filter(n_base >= 12) |>
    mutate(change = ci_2022 - ci_base, focal = iso_3_code == focal) |>
    left_join(grp |> select(iso_3_code, group), by = "iso_3_code")
  fit <- lm(change ~ exposure, data = chg)
  r   <- cor(chg$exposure, chg$change)
  p6 <- ggplot(chg, aes(exposure, change)) +
    geom_hline(yintercept = 0, colour = th_col$ink3, linewidth = 0.3) +
    geom_smooth(method = "lm", formula = y ~ x, se = TRUE, colour = th_col$ink3,
                fill = th_col$shade, linewidth = 0.6, linetype = "dashed") +
    geom_point(data = filter(chg, !focal), aes(colour = group), size = 2.3) +
    geom_point(data = filter(chg, focal), colour = th_focal, size = 3.2) +
    geom_text_repel(aes(label = iso_3_code, fontface = ifelse(focal, "bold", "plain")),
                    size = 2.9, family = th_font, colour = th_col$ink2,
                    min.segment.length = 0.2, segment.colour = "#bbbbbb",
                    max.overlaps = 30, seed = 1) +
    scale_colour_manual(values = th_group_cols, labels = grp_label) +
    scale_x_continuous(expand = expansion(mult = c(0.02, 0.05))) +
    labs(title = "Change in carbon intensity against exposure",
         subtitle = sprintf(paste0("gCO2e/kWh, mean 2022 minus mean 2017–2019; dashed: linear fit ",
                                   "(slope %.0f per unit of exposure, correlation %.2f, n = %d)"),
                            coef(fit)[2], r, nrow(chg)),
         x = "Exposure 2017–2019 (flows)", y = "Change in carbon intensity (gCO2e/kWh)") +
    theme_thesis() + legend_inside(0.99, 0.99)

  list(p4 = p4, p5 = p5, p6 = p6)
}

gf <- group_figures("DEU")
cap_groups <- function(countries) str_wrap(paste0(
  "Groups: thirds of the 35 main-sample countries by exposure (flows), 2017–2019; lines are unweighted means over the ",
  length(countries), " countries observed in every quarter (", paste(countries, collapse = ", "),
  "). Shaded: base period; dashed line: invasion. Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat."), 170)
save_thesis(gf$p4 + labs(caption = cap_groups(attr(gf$p4$data, "countries"))),
            "russian_share_groups", width = 8.5, height = 4.9, dir = dir_desc)
save_thesis(gf$p5 + labs(caption = cap_groups(attr(gf$p5$data, "countries"))),
            "ci_deviation_groups", width = 8.5, height = 4.9, dir = dir_desc)
save_thesis(gf$p6 + labs(caption = "Countries with at least 12 months in 2017–2019. Sources: Ember, IEA Gas Trade Flows, ENTSOG, Eurostat."),
            "ci_change_vs_exposure", width = 8, height = 5.6, dir = dir_desc)


################################################################################
# 4. Cut off vs. kept supply among exposed countries (Fig 8)
################################################################################
# Exposure (E_i) is the assigned dose; how much Russian gas a country actually
# lost differs a lot. Among countries with above-median exposure, split by
# what happened after the invasion:
#   Cut off      Russian share >= 30% in 2017-2019 and < 10% in 2023-2024 (flows)
#   Kept supply  Russian share still >= 10% in 2023-2024 (CZE: near 0 in 2023,
#                back to ~26% in 2024, so it counts as kept)
# Excluded: LTU (flow series attributes Kaliningrad transit to Lithuania and
# ends in April 2023; Lithuania stopped Russian imports in April 2022), and
# countries without monthly flows (LVA). Rule-based, descriptive only:
# the split is an outcome of the war, not a treatment assignment.
#   Panel A  Russian share of gas supply per country, by status
#   Panel B  carbon intensity deviation: cut off vs. kept vs. lowest exposure third

status_tab <- panel |>
  filter(main_sample) |>
  group_by(iso_3_code, geo) |>
  summarise(exposure = first(exposure_flow),
            ru_base  = mean(ru_sup_flow_m[year %in% base_periods$main$years], na.rm = TRUE),
            ru_post  = mean(ru_sup_flow_m[year %in% 2023:2024], na.rm = TRUE),
            .groups = "drop") |>
  filter(exposure > median(exposure), iso_3_code != "LTU", is.finite(ru_post)) |>
  mutate(status = case_when(ru_base >= 0.30 & ru_post < 0.10 ~ "Cut off",
                            ru_post >= 0.10                  ~ "Kept supply")) |>
  filter(!is.na(status)) |>
  arrange(status, desc(exposure))
print(status_tab, n = Inf)

status_cols <- c("Cut off" = th_focal, "Kept supply" = th_group_cols[["High"]],
                 "Low exposure" = th_group_cols[["Low"]])

# Panel A: quarterly Russian share per country (2017-2024, all available quarters)
sa <- panel |>
  filter(date >= fig_from, date <= fig_to) |>
  inner_join(status_tab |> select(iso_3_code, status), by = "iso_3_code") |>
  mutate(quarter = floor_date(date, "quarter")) |>
  group_by(iso_3_code, status, quarter) |>
  summarise(v = mean(ru_sup_flow_m, na.rm = TRUE), .groups = "drop") |>
  mutate(v = ifelse(is.finite(v), v, NA_real_)) |>
  # explicit NA for missing quarters, so lines break at gaps
  tidyr::complete(tidyr::nesting(iso_3_code, status), quarter)
sa_ends <- sa |> filter(!is.na(v)) |> group_by(iso_3_code) |>
  slice_max(quarter, n = 1) |> ungroup()

p8a <- ggplot(sa, aes(quarter, v, group = iso_3_code, colour = status)) +
  layer_base_period() + layer_invasion() +
  geom_line(linewidth = 0.6, alpha = 0.85) +
  geom_line(data = filter(sa, iso_3_code == "DEU"), linewidth = 1.2) +
  geom_text_repel(data = sa_ends, aes(label = iso_3_code), direction = "y", hjust = 0,
                  nudge_x = 120, segment.colour = "#bbbbbb", segment.size = 0.25,
                  box.padding = 0.15, min.segment.length = 0, max.overlaps = Inf,
                  xlim = c(as.Date("2025-01-01"), NA),
                  size = 2.8, family = th_font, show.legend = FALSE, seed = 1) +
  facet_wrap(~status) +
  scale_colour_manual(values = status_cols, guide = "none") +
  scale_x_date(breaks = seq(fig_from, fig_to, by = "2 years"), date_labels = "%Y",
               expand = expansion(mult = c(0.01, 0.16))) +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1),
                     expand = expansion(mult = c(0, 0.02))) +
  coord_cartesian(clip = "off") +
  # Notes for LaTeX: quarterly mean of monthly shares (physical flows);
  # bold: Germany; gaps = missing flow data
  labs(title = "A  Russian share of gas supply", x = NULL, y = NULL) +
  theme_thesis()

# Panel B: carbon intensity deviation, balanced sample as in Fig 5
cq <- country_quarters("ci_dev")
sb <- cq |>
  left_join(status_tab |> select(iso_3_code, status), by = "iso_3_code") |>
  mutate(series = case_when(!is.na(status) ~ status,
                            group == "Low" ~ "Low exposure")) |>
  filter(!is.na(series)) |>
  group_by(series, quarter) |>
  summarise(v = mean(v), n = n_distinct(iso_3_code),
            members = paste(sort(unique(iso_3_code)), collapse = ", "), .groups = "drop")
sb_members <- sb |> distinct(series, members)
sb_ends <- sb |> group_by(series) |> slice_max(quarter, n = 1) |> ungroup() |>
  mutate(lab = sprintf("%s (n = %d)", series, n))

p8b <- ggplot(sb, aes(quarter, v, colour = series)) +
  layer_base_period() + layer_invasion() +
  geom_hline(yintercept = 0, colour = th_col$ink3, linewidth = 0.3) +
  geom_line(linewidth = 1) +
  geom_text_repel(data = sb_ends, aes(label = lab), direction = "y", hjust = 0,
                  nudge_x = 60, segment.colour = NA, size = 3.1, family = th_font,
                  show.legend = FALSE) +
  scale_colour_manual(values = status_cols, guide = "none") +
  scale_x_date(breaks = seq(fig_from, fig_to, by = "1 year"), date_labels = "%Y",
               expand = expansion(mult = c(0.01, 0.17))) +
  scale_y_continuous(expand = expansion(mult = 0.05)) +
  coord_cartesian(clip = "off") +
  # Notes for LaTeX: deviation from each country's 2017-2019 mean of the same
  # calendar month; quarterly, unweighted means
  labs(title = "B  Carbon intensity relative to the base period",
       x = NULL, y = "gCO2e/kWh") +
  theme_thesis()

cap8 <- str_wrap(paste0(
  "Countries with above-median exposure (flows, 2017–2019). Cut off: Russian share at least 30% in 2017–2019 and below 10% in 2023–2024; ",
  "kept supply: at least 10% in 2023–2024. LTU excluded (flow series counts Kaliningrad transit), LVA has no monthly flows. ",
  "Panel B uses the balanced sample of Fig 5 (no countries with a short pre-period): ",
  paste(sprintf("%s: %s", sb_members$series, sb_members$members), collapse = "; "),
  ". Shaded: base period; dashed line: invasion. Sources: Ember, IEA Gas Trade Flows, ENTSOG."), 190)

save_thesis((p8a / p8b) + plot_layout(heights = c(1, 1.1)) +
              plot_annotation(caption = cap8, theme = theme_thesis()),
            "cutoff_vs_kept", width = 9, height = 9, dir = dir_desc)
