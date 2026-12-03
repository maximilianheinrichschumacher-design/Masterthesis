################################################################################
# mechanism_outcomes_test.R: TEST (not final)
#
# Same specification as the main test (event_study_test.R, phase version):
#   y_it = a_{i,calmonth} + l_t + sum_p b_p E_i 1[p] + sum_k sum_p d_kp Z_ik 1[p]
#          + weather + e_it,   reference Mar 2017 - Feb 2020, SE clustered by country
#
# Outcomes
#  A) generation shares in percentage points (computed from TWh, sum to 100):
#     gas, coal, other fossil, nuclear, hydro, wind + solar, bioenergy
#  B) volumes in % of the country's mean monthly generation in the reference
#     period: gas, coal, total generation, demand, net imports
# Main: P2 (Z x phase, 33 countries). Check: P1 (no Z, 35 countries).
################################################################################

suppressPackageStartupMessages({ library(dplyr); library(fixest); library(ggplot2); library(tidyr) })
out_fig <- "output/figures/exploration"; out_tab <- "output/tables/exploration"

p <- as.data.frame(readRDS("data/processed/final_panel.rds"))
z_vars <- c("coal_share_gen_pre", "ren_share_gen_pre", "solid_cap_share_pre", "coal_share_ru_pre")
w_vars <- c("hdd", "cdd", "wind_pot", "solar_pot", "precip")
g <- function(x) paste0("generation_t_wh_", x)

d35 <- p %>%
  filter(main_sample %in% TRUE, year >= 2015, year <= 2024) %>%
  mutate(
    msince = (year - 2022) * 12 + (month - 3), eq = floor(msince / 3),
    phase = factor(case_when(
      date <  as.Date("2017-03-01") ~ "a_pre",
      date <  as.Date("2020-03-01") ~ "ref",
      date <  as.Date("2021-07-01") ~ "b_covid",
      date <  as.Date("2022-03-01") ~ "c_anticip",
      date <  as.Date("2023-03-01") ~ "d_acute",
      TRUE                          ~ "e_adjust")),
    E = exposure_flow_std,
    tot = .data[[g("total_generation")]],
    sh_gas      = 100 * .data[[g("gas")]] / tot,
    sh_coal     = 100 * .data[[g("coal")]] / tot,
    sh_oth_foss = 100 * .data[[g("other_fossil")]] / tot,
    sh_nuclear  = 100 * .data[[g("nuclear")]] / tot,
    sh_hydro    = 100 * .data[[g("hydro")]] / tot,
    sh_windsol  = 100 * (.data[[g("wind")]] + .data[[g("solar")]]) / tot,
    sh_bio      = 100 * .data[[g("bioenergy")]] / tot) %>%
  group_by(geo) %>%
  mutate(base = mean(tot[phase == "ref"], na.rm = TRUE),
         v_gas     = 100 * .data[[g("gas")]] / base,
         v_coal    = 100 * .data[[g("coal")]] / base,
         v_total   = 100 * tot / base,
         v_demand  = 100 * .data[[g("demand")]] / base,
         v_netimp  = 100 * .data[[g("net_imports")]] / base) %>%
  ungroup()

sh_out <- c(sh_gas = "Gas", sh_coal = "Kohle", sh_oth_foss = "Sonst. fossil",
            sh_nuclear = "Kernkraft", sh_hydro = "Wasser", sh_windsol = "Wind+Solar",
            sh_bio = "Bioenergie")
v_out  <- c(v_gas = "Gas", v_coal = "Kohle", v_total = "Gesamterzeugung",
            v_demand = "Nachfrage", v_netimp = "Nettoimporte")
all_out <- c(names(sh_out), names(v_out))

d35 <- d35[complete.cases(d35[, c(all_out, "ci_gen", "E", w_vars)]), ]
d33 <- d35[complete.cases(d35[, z_vars]), ]
cat("Obs:", nrow(d35), "(35) /", nrow(d33), "(33)\n")
cat("Check shares sum to 100: max |sum - 100| =",
    round(max(abs(rowSums(d35[, names(sh_out)]) - 100)), 3), "\n")

w  <- paste(w_vars, collapse = " + ")
zp <- paste0("i(phase, ", z_vars, ", ref = 'ref')", collapse = " + ")
fe <- "| geo^month + date"
f_main  <- as.formula(paste("c(", paste(c("ci_gen", all_out), collapse = ","), ") ~ i(phase, E, ref = 'ref') +", zp, "+", w, fe))
f_noz   <- as.formula(paste("c(", paste(c("ci_gen", all_out), collapse = ","), ") ~ i(phase, E, ref = 'ref') +", w, fe))
m_main <- feols(f_main, d33, cluster = ~geo)
m_noz  <- feols(f_noz,  d35, cluster = ~geo)

tidy_ph <- function(mm, spec) bind_rows(lapply(seq_along(mm), function(j) {
  m <- mm[[j]]; ct <- as.data.frame(coeftable(m)); ct$term <- rownames(ct)
  ct %>% filter(grepl("^phase::.*:E$", term)) %>%
    transmute(spec = spec, outcome = as.character(m$fml[[2]]),
              phase = sub("^phase::(.*):E$", "\\1", term),
              b = Estimate, se = `Std. Error`, p = `Pr(>|t|)`)
}))
res <- bind_rows(tidy_ph(m_main, "P2 + Z (33)"), tidy_ph(m_noz, "P1 keine Z (35)")) %>%
  mutate(label = c(ci_gen = "CI (g/kWh)", sh_out, v_out)[outcome],
         block = case_when(outcome == "ci_gen" ~ "CI",
                           outcome %in% names(sh_out) ~ "Anteil (pp)",
                           TRUE ~ "Menge (% Vorkriegserz.)"),
         phase = factor(phase, c("a_pre", "b_covid", "c_anticip", "d_acute", "e_adjust"),
                        c("vor Ref.", "COVID", "Antizip.", "Akut", "Anpassung")))
write.csv(res, file.path(out_tab, "mechanism_phase_coefs.csv"), row.names = FALSE)

# compact table: main spec, pre / acute / adjust
fmt <- function(b, se, p) sprintf("%.2f (%.2f)%s", b, se, ifelse(p < .01, "**", ifelse(p < .05, "*", ifelse(p < .1, ".", ""))))
tab <- res %>% filter(phase %in% c("vor Ref.", "Akut", "Anpassung")) %>%
  mutate(cell = fmt(b, se, p)) %>%
  select(spec, block, label, phase, cell) %>%
  pivot_wider(names_from = phase, values_from = cell) %>%
  arrange(spec, factor(block, c("CI", "Anteil (pp)", "Menge (% Vorkriegserz.)")))
cat("\nE x phase per 1 SD exposure; ** p<.01 * p<.05 . p<.1\n")
print(as.data.frame(tab), right = FALSE, row.names = FALSE)
write.csv(tab, file.path(out_tab, "mechanism_phase_table.csv"), row.names = FALSE)

# sum of share effects (should be ~0)
cat("\nSum of share coefficients, acute phase (main):",
    round(sum(res$b[res$spec == "P2 + Z (33)" & res$phase == "Akut" & res$block == "Anteil (pp)"]), 3), "\n")

# ---- Figures ---------------------------------------------------------------------
pl <- res %>% filter(spec == "P2 + Z (33)", block != "CI")
gp <- ggplot(pl, aes(phase, b)) + geom_hline(yintercept = 0, colour = "grey50") +
  geom_pointrange(aes(ymin = b - 1.96 * se, ymax = b + 1.96 * se,
                      colour = phase %in% c("Akut", "Anpassung")), size = .25) +
  facet_wrap(~ paste(block, label, sep = ": "), scales = "free_y", ncol = 4) +
  scale_colour_manual(values = c(`FALSE` = "grey45", `TRUE` = "#c0392b"), guide = "none") +
  labs(x = NULL, y = "Effekt pro 1 SD Exposure",
       title = "Mechanismus-Outcomes: E x Phase (Referenz Mär 2017 - Feb 2020)",
       subtitle = "Z x Phase und Wetter kontrolliert, 33 Länder; 95%-KI, Cluster Land") +
  theme_minimal(base_size = 9) + theme(axis.text.x = element_text(angle = 30, hjust = 1))
ggsave(file.path(out_fig, "mechanism_phase.png"), gp, width = 9, height = 7, dpi = 200, bg = "white")

# event study (quarters) for the key outcomes
ref_q <- -20:-9
key <- c(sh_gas = "Gasanteil (pp)", sh_coal = "Kohleanteil (pp)",
         sh_windsol = "Wind+Solar-Anteil (pp)", v_netimp = "Nettoimporte (% Vorkriegserz.)")
zq <- paste0("i(eq, ", z_vars, ", ref = ref_q)", collapse = " + ")
m_es <- feols(as.formula(paste("c(", paste(names(key), collapse = ","), ") ~ i(eq, E, ref = ref_q) +", zq, "+", w, fe)),
              d33, cluster = ~geo)
es <- bind_rows(lapply(seq_along(m_es), function(j) {
  m <- m_es[[j]]; ct <- as.data.frame(coeftable(m)); ct$term <- rownames(ct)
  ct %>% filter(grepl("^eq::-?[0-9]+:E$", term)) %>%
    transmute(outcome = as.character(m$fml[[2]]), q = as.integer(sub("^eq::(-?[0-9]+):E$", "\\1", term)),
              b = Estimate, se = `Std. Error`) %>%
    bind_rows(tibble(outcome = as.character(m$fml[[2]]), q = ref_q, b = 0, se = 0))
})) %>% mutate(label = key[outcome], k = 2 + 3 * q + 1,
               qdate = as.Date(sprintf("%d-%02d-15", 2022 + k %/% 12, k %% 12 + 1)))
ge <- ggplot(es, aes(qdate, b)) +
  annotate("rect", xmin = as.Date("2017-03-01"), xmax = as.Date("2020-02-28"), ymin = -Inf, ymax = Inf, fill = "grey85", alpha = .5) +
  annotate("rect", xmin = as.Date("2021-07-01"), xmax = as.Date("2022-02-28"), ymin = -Inf, ymax = Inf, fill = "orange", alpha = .15) +
  geom_vline(xintercept = as.Date("2022-02-24"), linetype = 2) + geom_hline(yintercept = 0, colour = "grey50") +
  geom_ribbon(aes(ymin = b - 1.96 * se, ymax = b + 1.96 * se), fill = "#3b75af", alpha = .2) +
  geom_line(colour = "#3b75af") + geom_point(colour = "#3b75af", size = .9) +
  facet_wrap(~label, scales = "free_y", ncol = 2) +
  labs(x = NULL, y = "Effekt pro 1 SD Exposure", title = "Event Study: Mechanismus-Outcomes (Haupt-Spezifikation)") +
  theme_minimal(base_size = 9)
ggsave(file.path(out_fig, "mechanism_event_study.png"), ge, width = 9, height = 6, dpi = 200, bg = "white")
cat("\nDone.\n")
