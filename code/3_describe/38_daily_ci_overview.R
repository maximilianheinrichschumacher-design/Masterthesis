################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 3_describe/38_daily_ci_overview.R
# Purpose: Carbon intensity of all countries on one page (small multiples),
#          from the daily data (2_build/26_daily_ci.R).
#          Daily CI (grey), 30-day centred mean (black), Ember monthly CI
#          (ochre dots, check). Panels sorted by the pre-war gas share of
#          generation G_i (highest first); y axis per country, from 0.
#
# PROVISIONAL (8 Dec 2026): draft ENTSO-E -> Ember mapping ("Other" ->
# Other fossil), see 26_daily_ci.R.
#
# Input:  data/processed/daily_ci.rds, daily_ci_check_monthly.rds,
#         final_panel.rds (G_i, country names)
# Output: output/figures/country_daily/daily_ci_all_countries.pdf
################################################################################

source("code/00_setup.R")
source("code/theme_thesis.R")
library(ggplot2)

dir_cd <- fig_dir("country_daily")
from <- as.Date("2015-01-01"); to <- as.Date("2024-12-31")
roll <- function(x, k) as.numeric(stats::filter(x, rep(1 / k, k), sides = 2))

daily_ci <- readRDS(file.path(dir_processed, "daily_ci.rds"))
check    <- readRDS(file.path(dir_processed, "daily_ci_check_monthly.rds"))
info <- readRDS(file.path(dir_processed, "final_panel.rds")) |>
  distinct(iso_3_code, geo, gas_share_gen_pre)

# Panel label: country, ISO-3 and G_i; order by G_i (missing last)
lab <- info |>
  filter(iso_3_code %in% daily_ci$iso_3_code) |>
  arrange(desc(gas_share_gen_pre)) |>
  mutate(label = sprintf("%s (%s)  ·  G = %s", geo, iso_3_code,
                         ifelse(is.na(gas_share_gen_pre), "n/a",
                                sprintf("%.0f%%", 100 * gas_share_gen_pre))))
lab <- bind_rows(lab, tibble(iso_3_code = setdiff(unique(daily_ci$iso_3_code), lab$iso_3_code)) |>
                   mutate(label = iso_3_code))

d <- daily_ci |>
  filter(date >= from, date <= to) |>
  group_by(iso_3_code) |>
  tidyr::complete(date = seq(from, to, by = "day")) |>
  arrange(date) |>
  mutate(ci_30 = roll(ci, 30)) |>
  ungroup() |>
  left_join(lab |> select(iso_3_code, label), by = "iso_3_code") |>
  mutate(label = factor(label, levels = lab$label))
em <- check |>
  filter(date >= from, date <= to) |>
  mutate(date = date + 14) |>
  left_join(lab |> select(iso_3_code, label), by = "iso_3_code") |>
  mutate(label = factor(label, levels = lab$label))

p <- ggplot(d, aes(date)) +
  annotate("rect", xmin = base_from, xmax = base_to, ymin = -Inf, ymax = Inf,
           fill = th_col$shade) +
  geom_vline(xintercept = event_date, colour = th_col$ink3, linewidth = 0.3,
             linetype = "dashed") +
  geom_line(aes(y = ci), colour = th_col$line_raw, linewidth = 0.1, na.rm = TRUE) +
  geom_line(aes(y = ci_30), colour = th_col$line, linewidth = 0.45, na.rm = TRUE) +
  geom_point(data = em, aes(y = ci_ember), colour = th_focal, size = 0.25) +
  facet_wrap(~ label, ncol = 5, scales = "free_y") +
  scale_x_date(breaks = as.Date(c("2016-01-01", "2020-01-01", "2024-01-01")),
               date_labels = "%Y", expand = expansion(mult = 0.01)) +
  scale_y_continuous(limits = c(0, NA), expand = expansion(mult = c(0, 0.06))) +
  labs(title = "Carbon intensity of electricity generation, daily, 2015–2024",
       subtitle = paste("gCO2e/kWh. Grey: daily; black: 30-day centred mean; ochre dots: Ember monthly.",
                        "Countries sorted by gas share of generation 2017–2019 (G). Own y axis per country."),
       caption = paste("PROVISIONAL: ENTSO-E 'Other' counted as Other fossil (draft mapping; too high for NLD, ITA, MKD, SWE, AUT).",
                       "Shaded: 2017–2019. Dashed: invasion (Feb 2022). Days in UTC.",
                       "Sources: ENTSO-E (TUR: EPİAŞ; GBR: NESO), Ember emission factors."),
       x = NULL, y = NULL) +
  theme_thesis(base_size = 8) +
  theme(strip.text = element_text(size = 6.5, hjust = 0),
        axis.text = element_text(size = 5.5),
        panel.spacing = unit(0.5, "lines"))

save_thesis(p, "daily_ci_all_countries", width = 11, height = 15, dir = dir_cd,
            strip_text = FALSE)
cat("Written: output/figures/country_daily/daily_ci_all_countries.pdf\n")
