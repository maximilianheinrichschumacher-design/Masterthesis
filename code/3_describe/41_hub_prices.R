################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 3_describe/41_hub_prices.R
# Purpose: Descriptives for version 2 of the gas price (hub front month):
#          how far the hub prices and the resulting marginal costs of gas
#          power differ from the TTF version, by hub and by country.
#
# Figures (output/figures/descriptives/):
#   hub_minus_ttf      daily hub price minus TTF (7-day mean), one panel per hub
#   mc_gas_diff_2022   mean difference MC_gas(hub) - MC_gas(TTF) in 2022, by country
# Tables (output/tables/descriptives/):
#   tab_hub_mc_diff    per country with a non-TTF hub: mean MC difference by
#                      year and share of days gas dearer in 2022 (TTF vs hub)
# Checks (output/tables/checks/hub_mc_diff_country_year.csv): all numbers.
#
# Differences are computed on days with a hub price only (hub_ttf_fallback =
# FALSE); a year with no hub price is "--", a year with only part of the days
# is marked. Countries assigned to TTF have no difference by construction.
#
# Input:  data/processed/hub_prices_daily.rds, data/processed/mc_daily.rds,
#         data/processed/hub_assignment.rds
################################################################################

source("code/00_setup.R")
source("code/theme_thesis.R")

dir_desc <- fig_dir("descriptives")
dir_tab  <- file.path(dir_tables, "descriptives")
years    <- 2019:2025
hubs_ord <- c("THE", "PSV", "CEGH", "PEG", "NBP", "PVB")

hub_prices <- readRDS(file.path(dir_processed, "hub_prices_daily.rds"))
mc  <- readRDS(file.path(dir_processed, "mc_daily.rds"))
asg <- readRDS(file.path(dir_processed, "hub_assignment.rds"))

roll7 <- function(x) as.numeric(stats::filter(x, rep(1 / 7, 7), sides = 2))

################################################################################
# 1. Hub price minus TTF
################################################################################
ttf <- hub_prices |> filter(hub == "TTF") |> select(date, ttf = eur_mwh)
sp <- hub_prices |>
  filter(hub %in% hubs_ord, year(date) %in% years) |>
  left_join(ttf, by = "date") |>
  mutate(diff = eur_mwh - ttf, hub = factor(hub, hubs_ord)) |>
  arrange(hub, date) |> group_by(hub) |> mutate(diff7 = roll7(diff)) |> ungroup()

hub_label <- c(THE = "THE (Germany)", PSV = "PSV (Italy)", CEGH = "CEGH (Austria)",
               PEG = "PEG (France)", NBP = "NBP (Great Britain)", PVB = "PVB (Spain)")
p_sp <- ggplot(sp, aes(date, diff7)) +
  geom_hline(yintercept = 0, colour = th_col$ink3, linewidth = 0.35) +
  geom_line(colour = th_col$line, linewidth = 0.45, na.rm = TRUE) +
  layer_invasion() +
  facet_wrap(~ hub, ncol = 2, labeller = as_labeller(hub_label)) +
  scale_x_date(date_breaks = "2 years", date_labels = "%Y", expand = expansion(mult = 0.01)) +
  labs(title = "Gas hub prices relative to TTF",
       subtitle = "Front-month price minus TTF front month, EUR/MWh, 7-day mean; below 0: cheaper than TTF",
       caption = paste("Sources: Databento (ICE settlement prices: THE, PSV, CEGH, PEG, NBP), MIBGAS (PVB month-ahead, last price),",
                       "investing.com (TTF). NBP converted from pence/therm with the ECB GBP/EUR rate. Gaps: no quote (PEG before June 2022 and Feb-June 2023; CEGH before Aug 2019)."),
       x = NULL, y = NULL) +
  theme_thesis(grid = "y")
save_thesis(p_sp, "hub_minus_ttf", width = 6.5, height = 6.5, dir = dir_desc)

cat("Hub minus TTF, annual mean (EUR/MWh, days with a quote):\n")
sp |> group_by(hub, year = year(date)) |>
  summarise(d = round(mean(diff, na.rm = TRUE), 1), .groups = "drop") |>
  pivot_wider(names_from = hub, values_from = d) |> print(n = 20)

################################################################################
# 2. Marginal cost of gas power: hub vs TTF, by country
################################################################################
cy <- mc |>
  filter(hub != "TTF", year(date) %in% years) |>
  group_by(iso_3_code, hub, year = year(date)) |>
  summarise(days = n(), hub_days = sum(!hub_ttf_fallback),
            mc_ttf = mean(mc_gas[!hub_ttf_fallback]), mc_hub = mean(mc_gas_hub[!hub_ttf_fallback]),
            d_mc = mc_hub - mc_ttf,
            gas_dearer = mean(gas_dearer[!hub_ttf_fallback]),
            gas_dearer_hub = mean(gas_dearer_hub[!hub_ttf_fallback]),
            .groups = "drop") |>
  mutate(across(c(mc_ttf, mc_hub, d_mc, gas_dearer, gas_dearer_hub), \(x) if_else(hub_days == 0, NA_real_, x)),
         partial = hub_days > 0 & hub_days < days)
write_csv(cy, file.path(dir_tables, "checks", "hub_mc_diff_country_year.csv"))

# Figure: 2022 difference by country
d22 <- cy |> filter(year == 2022) |>
  mutate(label = paste0(iso_3_code, " (", hub, ")"),
         label = reorder(label, d_mc))
p_d <- ggplot(d22, aes(d_mc, label)) +
  geom_vline(xintercept = 0, colour = th_col$ink3, linewidth = 0.35) +
  geom_segment(aes(x = 0, xend = d_mc, yend = label), colour = th_col$flows, linewidth = 0.9) +
  geom_point(colour = th_col$flows, size = 2.2) +
  geom_text(aes(label = if_else(abs(d_mc) < 0.5, "0", sprintf("%+.0f", d_mc)), hjust = if_else(d_mc < 0, 1.4, -0.4)),
            family = th_font, size = 2.9, colour = th_col$ink2) +
  scale_x_continuous(expand = expansion(mult = 0.15)) +
  labs(title = "Marginal cost of gas power with hub prices instead of TTF, 2022",
       subtitle = "Mean difference MC gas (hub) minus MC gas (TTF), EUR/MWh_el; countries with a non-TTF hub",
       caption = paste("Same efficiencies and carbon prices in both versions. FRA: days with a PEG quote only (from 20 June 2022).",
                       "All other countries are assigned to TTF (difference 0)."),
       x = NULL, y = NULL) +
  theme_thesis(grid = "x")
save_thesis(p_d, "mc_gas_diff_2022", width = 6, height = 4.2, dir = dir_desc)

################################################################################
# 3. Table: MC difference by year, switch 2022
################################################################################
fmt_d <- function(x, part) case_when(is.na(x) ~ "--",
                                     part ~ sprintf("$%+.1f^{\\mathrm{a}}$", x),
                                     TRUE ~ sprintf("$%+.1f$", x))
tab <- cy |>
  mutate(cell = fmt_d(d_mc, partial)) |>
  select(iso_3_code, hub, year, cell) |>
  pivot_wider(names_from = year, values_from = cell) |>
  left_join(cy |> filter(year == 2022) |>
              transmute(iso_3_code, sw = sprintf("%.0f / %.0f", 100 * gas_dearer, 100 * gas_dearer_hub),
                        d22 = d_mc),
            by = "iso_3_code") |>
  mutate(hub = factor(hub, hubs_ord)) |>
  arrange(hub, iso_3_code)

rows <- apply(tab |> transmute(iso_3_code, as.character(hub), across(all_of(as.character(years))), sw),
              1, paste, collapse = " & ")
writeLines(enc2utf8(c(
  paste0("\\begin{tabular}{ll ", strrep("r", length(years)), " c}"),
  "\\toprule",
  paste0(" & & \\multicolumn{", length(years), "}{c}{MC gas: hub minus TTF (EUR/MWh$_\\mathrm{el}$)} & Gas dearer 2022 (\\%) \\\\"),
  paste0("\\cmidrule(lr){3-", 2 + length(years), "} \\cmidrule(lr){", 3 + length(years), "-", 3 + length(years), "}"),
  paste0("Country & Hub & ", paste(years, collapse = " & "), " & TTF / hub \\\\"),
  "\\midrule",
  paste0(rows, " \\\\"),
  "\\bottomrule",
  "\\end{tabular}")), file.path(dir_tab, "tab_hub_mc_diff.tex"), useBytes = TRUE)
message("Written: ", file.path(dir_tab, "tab_hub_mc_diff.tex"))

write_table_notes(
  "tab_hub_mc_diff", dir_tab, label = "tab:hub_mc_diff",
  placement = "Data chapter, prices (or appendix)", size = "small",
  caption = "Marginal cost of gas power with regional hub prices",
  notes = paste0(
    "Countries whose assigned hub is not TTF (", nrow(tab), " of ", nrow(asg), "); all others use TTF in both versions. ",
    "Hub assignment along the gas network (largest European pipeline source in 2021, followed to a hub; LNG = TTF). ",
    "MC gas $= (p_\\mathrm{gas} + 0.2008\\, p_{\\mathrm{CO}_2})/\\rho_\\mathrm{gas}$, same efficiency and carbon price in both versions; ",
    "yearly mean of the daily difference on days with a hub quote. ",
    "-- : no hub quote in that year. $^{\\mathrm{a}}$~Hub quotes on part of the year only (start of the series or gaps). ",
    "Gas dearer: share of days in 2022 on which MC gas exceeds MC hard coal, with TTF and with the hub price. ",
    "Sources: Databento (ICE settlements), MIBGAS, investing.com, ECB."))

cat("\nMC gas difference hub - TTF by country and year (EUR/MWh_el):\n")
print(tab |> select(-d22), n = 50, width = Inf)
