################################################################################
# price_design_test.R: TEST of the price-based design (not final)
#
# "The Carbon Cost of Gas Dependence": gas dependence (G_i) x common fuel-price
# shock (Spread_t), with switching capacity (Cap_i) and Russian dependence (E_i)
#
#   y_it = a_{i,calmonth} + l_t + b1 G_i*S_t + b2 Cap_i*S_t + b3 G_i*Cap_i*S_t
#          + b4 E_i*S_t + weather + e_it
#
# S_t  = fuel spread, $/MWh_el: gas cost - coal cost of one MWh of electricity
#        (World Bank Pink Sheet monthly; gas = "Natural gas, Europe" (TTF),
#        $/mmbtu x 3.412 / 0.50; coal = "Coal, South African" $/t / 6.978 MWh/t
#        / 0.38). Positive = gas dearer than coal. In units of 10 $/MWh.
#        NO CO2 price yet (EUA to be added): the common EUA path is absorbed by
#        l_t, but not its interaction with G and Cap.
# G_i, Cap_i: pre-war gas share of generation, solid-fuel capacity share
#        (2017-19), standardised across the countries in the sample.
# E_i  : exposure_flow_std (Russian dependence, RU x G).
# The main effects of S_t are absorbed by l_t; G, Cap, E by a_{i,calmonth}.
#
# Validation: the switch should run both ways: coal -> gas when gas was cheap
# (2019-20) and gas -> coal from 2021. Split 2015-2020 vs 2021-2024.
################################################################################

suppressPackageStartupMessages({ library(dplyr); library(fixest); library(ggplot2); library(readxl); library(tidyr) })
out_fig <- "output/figures/exploration"; out_tab <- "output/tables/exploration"
raw_dir <- "C:/Masterarbeit_Daten"

# ---- Prices -------------------------------------------------------------------------
f_wb <- file.path(raw_dir, "07. Fuel and Carbon Prices", "CMO-Historical-Data-Monthly.xlsx")
hdr  <- suppressMessages(read_excel(f_wb, sheet = "Monthly Prices", col_names = FALSE, n_max = 6))
nms  <- as.character(unlist(hdr[5, ]))
wb   <- suppressMessages(read_excel(f_wb, sheet = "Monthly Prices", col_names = FALSE, skip = 6))
col  <- function(pattern) suppressWarnings(as.numeric(wb[[grep(pattern, nms)[1]]]))
prices <- tibble(
  ym       = wb[[1]],
  gas_eu   = col("^Natural gas, Europe"),      # $/mmbtu
  coal_za  = col("^Coal, South African"),      # $/t
  coal_au  = col("^Coal, Australian")) %>%
  filter(grepl("^[0-9]{4}M[0-9]{2}$", ym)) %>%
  mutate(date = as.Date(sprintf("%s-%s-01", substr(ym, 1, 4), substr(ym, 6, 7))),
         gas_el  = gas_eu * 3.412 / 0.50,      # $/MWh_el
         coal_el = coal_za / 6.978 / 0.38,     # $/MWh_el (6,000 kcal/kg)
         coal_el_au = coal_au / 6.978 / 0.38,
         spread    = (gas_el - coal_el) / 10,  # 10 $/MWh_el
         spread_au = (gas_el - coal_el_au) / 10,
         log_ratio = log(gas_el / coal_el)) %>%
  select(date, gas_eu, coal_za, gas_el, coal_el, spread, spread_au, log_ratio)
saveRDS(prices, "data/processed/fuel_prices_monthly_test.rds")
cat("Spread (10 $/MWh_el), yearly means:\n")
print(prices %>% filter(date >= "2015-01-01", date <= "2024-12-01") %>%
        group_by(year = format(date, "%Y")) %>%
        summarise(gas_el = round(mean(gas_el)), coal_el = round(mean(coal_el)), spread = round(mean(spread), 2)) %>%
        as.data.frame())

# ---- Panel -----------------------------------------------------------------------------
p <- as.data.frame(readRDS("data/processed/final_panel.rds"))
w_vars <- c("hdd", "cdd", "wind_pot", "solar_pot", "precip")
d <- p %>%
  filter(main_sample %in% TRUE, year >= 2015, year <= 2024) %>%
  left_join(prices %>% select(date, spread, spread_au, log_ratio), by = "date") %>%
  mutate(sh_coal = 100 * generation_t_wh_coal / generation_t_wh_total_generation,
         sh_gas  = 100 * generation_t_wh_gas  / generation_t_wh_total_generation,
         coal_of_fossil = 100 * generation_t_wh_coal /
           (generation_t_wh_coal + generation_t_wh_gas + generation_t_wh_other_fossil),
         gen_base = NA_real_)
d <- d[complete.cases(d[, c("ci_gen", "sh_coal", "sh_gas", "gas_share_gen_pre", "solid_cap_share_pre",
                            "exposure_flow_std", "spread", w_vars)]), ]
cs <- d %>% distinct(geo, gas_share_gen_pre, solid_cap_share_pre)
std <- function(x, ref) (x - mean(ref)) / sd(ref)
d <- d %>% mutate(G = std(gas_share_gen_pre, cs$gas_share_gen_pre),
                  Cap = std(solid_cap_share_pre, cs$solid_cap_share_pre),
                  E = exposure_flow_std, GC = G * Cap)
gw <- d %>% filter(year %in% 2017:2019) %>% group_by(geo) %>%
  summarise(w_gen = mean(generation_t_wh_total_generation))
d <- left_join(d, gw, by = "geo")
cat("\nSample:", nrow(d), "obs,", n_distinct(d$geo), "countries (no CHE/GBR: capacity missing)\n")
cat("coal_of_fossil missing (no fossil generation):", sum(is.na(d$coal_of_fossil)), "\n")

w  <- paste(w_vars, collapse = " + ")
fe <- "| geo^month + date"
mk <- function(rhs, y = "c(ci_gen, coal_of_fossil, sh_coal, sh_gas)", s = "spread")
  as.formula(paste(y, "~", gsub("S", s, rhs), "+", w, fe))

specs <- list(
  A = "G:S",
  B = "G:S + Cap:S + GC:S",
  C = "G:S + Cap:S + GC:S + E:S")
run <- function(rhs, data, s = "spread", weights = NULL)
  feols(mk(rhs, s = s), data, cluster = ~geo, weights = weights)

res <- list(
  "A: G x S"                   = run(specs$A, d),
  "B: + Cap, G x Cap"          = run(specs$B, d),
  "C: + E x S (Haupt)"         = run(specs$C, d),
  "C gewichtet (Erzeugung)"    = run(specs$C, d, weights = ~w_gen),
  "C 2015-2020"                = run(specs$C, filter(d, year <= 2020)),
  "C 2021-2024"                = run(specs$C, filter(d, year >= 2021)),
  "C Kohle Australien"         = run(specs$C, d, s = "spread_au"),
  # D: G, Cap, GC, E each x year FE -> only within-year monthly price variation;
  #    removes the long-run convergence of coal-heavy systems
  "D: C + Variablen x Jahr"    = run(paste(specs$C, "+ i(year, G) + i(year, Cap) + i(year, GC) + i(year, E)"), d),
  "D log(Gas/Kohle)"           = run(paste(specs$C, "+ i(year, G) + i(year, Cap) + i(year, GC) + i(year, E)"), d, s = "log_ratio"),
  "D gewichtet"                = run(paste(specs$C, "+ i(year, G) + i(year, Cap) + i(year, GC) + i(year, E)"), d, weights = ~w_gen))

tidy_all <- bind_rows(lapply(names(res), function(n) {
  mm <- res[[n]]
  bind_rows(lapply(seq_along(mm), function(j) {
    m <- mm[[j]]; ct <- as.data.frame(coeftable(m)); ct$term <- rownames(ct)
    ct %>% filter(grepl("spread|log_ratio", term)) %>%
      transmute(spec = n, outcome = as.character(m$fml[[2]]),
                term = sub(":(spread|spread_au|log_ratio)$|^(spread|spread_au|log_ratio):", "", term),
                b = Estimate, se = `Std. Error`, p = `Pr(>|t|)`, N = nobs(m))
  }))
}))
write.csv(tidy_all, file.path(out_tab, "price_design_coefs.csv"), row.names = FALSE)

star <- function(p) ifelse(p < .01, "**", ifelse(p < .05, "*", ifelse(p < .1, ".", "")))
tab <- tidy_all %>% mutate(cell = sprintf("%.2f (%.2f)%s", b, se, star(p))) %>%
  select(spec, outcome, term, cell) %>%
  pivot_wider(names_from = term, values_from = cell)
for (o in c("ci_gen", "coal_of_fossil", "sh_coal", "sh_gas")) {
  cat("\n=== Outcome:", o, "(per 10 $/MWh spread; G, Cap per SD; E per SD) ===\n")
  print(as.data.frame(tab %>% filter(outcome == o) %>% select(-outcome)), row.names = FALSE, right = FALSE)
}
write.csv(tab, file.path(out_tab, "price_design_table.csv"), row.names = FALSE)

# ---- Figures ------------------------------------------------------------------------
gp <- prices %>% filter(date >= "2015-01-01", date <= "2024-12-01") %>%
  select(date, `Gas (TTF, 50 %)` = gas_el, `Kohle (Südafrika, 38 %)` = coal_el) %>%
  pivot_longer(-date) %>%
  ggplot(aes(date, value, colour = name)) + geom_line() +
  geom_vline(xintercept = as.Date("2022-02-24"), linetype = 2) +
  scale_colour_manual(values = c("#3b75af", "#444444")) +
  labs(x = NULL, y = "$/MWh Strom (nur Brennstoff)", colour = NULL,
       title = "Brennstoffkosten der Stromerzeugung (Weltbank Pink Sheet)") +
  theme_minimal(base_size = 10) + theme(legend.position = "bottom")
ggsave(file.path(out_fig, "fuel_cost_el.png"), gp, width = 7.5, height = 3.8, dpi = 200, bg = "white")

# Dose-response by year: G x year, to see the switch over time (coal_of_fossil)
dy <- d %>% mutate(yr = factor(year))
my <- feols(as.formula(paste("c(coal_of_fossil, ci_gen) ~ i(yr, G, ref = '2019') + i(yr, Cap, ref = '2019') +",
                             "i(yr, GC, ref = '2019') + i(yr, E, ref = '2019') +", w, fe)), dy, cluster = ~geo)
yr <- bind_rows(lapply(seq_along(my), function(j) {
  m <- my[[j]]; ct <- as.data.frame(coeftable(m)); ct$term <- rownames(ct)
  ct %>% filter(grepl("^yr::[0-9]+:(G|GC|E)$", term)) %>%
    transmute(outcome = as.character(m$fml[[2]]),
              year = as.integer(sub("^yr::([0-9]+):.*$", "\\1", term)),
              var = sub("^yr::[0-9]+:", "", term), b = Estimate, se = `Std. Error`)
})) %>% mutate(var = recode(var, G = "Gasanteil G", GC = "G x Kohlekapazität", E = "Russland-Exposure E"),
               outcome = recode(outcome, coal_of_fossil = "Kohleanteil an fossiler Erzeugung (pp)", ci_gen = "CI (g/kWh)"))
gy <- ggplot(yr, aes(year, b, colour = var)) + geom_hline(yintercept = 0, colour = "grey50") +
  geom_vline(xintercept = 2021.5, linetype = 2) +
  geom_pointrange(aes(ymin = b - 1.96 * se, ymax = b + 1.96 * se), position = position_dodge(width = .5), size = .25) +
  facet_wrap(~outcome, scales = "free_y", ncol = 1) +
  scale_colour_manual(values = c("#3b75af", "#c0392b", "#7a8696")) +
  labs(x = NULL, y = "Effekt pro 1 SD (relativ zu 2019)", colour = NULL,
       title = "Effekt nach Jahr: Gasabhängigkeit, Wechselkapazität, Russland-Exposure",
       subtitle = "Jahr x Variable, Referenz 2019; Land x Kalendermonat- und Monats-FE, Wetter; 95%-KI, Cluster Land") +
  theme_minimal(base_size = 10) + theme(legend.position = "bottom")
ggsave(file.path(out_fig, "price_design_by_year.png"), gy, width = 7.5, height = 6, dpi = 200, bg = "white")
cat("\nDone.\n")
