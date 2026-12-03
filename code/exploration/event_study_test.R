################################################################################
# event_study_test.R: TEST of the main specification (not final)
#
# Continuous-dose event study (TWFE), one common shock date:
#   ci_gen_it = a_{i,calmonth} + l_t + sum_q b_q * E_i * 1[q]
#               + sum_k sum_q d_kq * Z_ik * 1[q] + weather_it'g + e_it
#
# - E_i = exposure_flow_std (RU x G, 2017-19, standardised): b per 1 SD
# - q   = event-time quarters aligned to March 2022 (q = 0: Mar-May 2022),
#         so no bin straddles the invasion
# - REFERENCE (main, decided 3 Dec 2026): q -20..-9 = Mar 2017 - Feb 2020,
#   i.e. three full years before COVID, matching the exposure period 2017-19.
#   Robustness: old reference q -12..-9 = Mar 2019 - Feb 2020.
# - SEs clustered by country. No wild bootstrap yet (fwildclusterboot missing).
#
# Samples: GBR and CHE have no capacity data (solid_cap_share_pre NA), so specs
# with Z run on 33 countries; specs without Z on all 35.
#
# Output: output/figures/exploration/, output/tables/exploration/
################################################################################

suppressPackageStartupMessages({
  library(dplyr); library(fixest); library(ggplot2); library(tidyr)
})

out_fig <- "output/figures/exploration"; out_tab <- "output/tables/exploration"
dir.create(out_fig, recursive = TRUE, showWarnings = FALSE)
dir.create(out_tab, recursive = TRUE, showWarnings = FALSE)

# ---- Settings -----------------------------------------------------------------
z_vars  <- c("coal_share_gen_pre", "ren_share_gen_pre", "solid_cap_share_pre",
             "coal_share_ru_pre")
w_vars  <- c("hdd", "cdd", "wind_pot", "solar_pot", "precip")
ref_main <- -20:-9            # Mar 2017 - Feb 2020
ref_alt  <- -12:-9            # Mar 2019 - Feb 2020 (robustness)
ref_start_main <- as.Date("2017-03-01")
ref_start_alt  <- as.Date("2019-03-01")

# ---- Data ---------------------------------------------------------------------
p <- as.data.frame(readRDS("data/processed/final_panel.rds"))

phase_of <- function(dt, ref_start) case_when(
  dt <  ref_start               ~ "a_pre",      # Jan 2015 - before reference
  dt <  as.Date("2020-03-01")   ~ "ref",
  dt <  as.Date("2021-07-01")   ~ "b_covid",    # Mar 2020 - Jun 2021
  dt <  as.Date("2022-03-01")   ~ "c_anticip",  # Jul 2021 - Feb 2022
  dt <  as.Date("2023-03-01")   ~ "d_acute",    # Mar 2022 - Feb 2023
  TRUE                          ~ "e_adjust")   # Mar 2023 - Dec 2024

d35 <- p %>%
  filter(main_sample %in% TRUE, year >= 2015, year <= 2024) %>%
  mutate(msince = (year - 2022) * 12 + (month - 3),
         eq     = floor(msince / 3),
         phase  = factor(phase_of(date, ref_start_main)),
         phase_alt = factor(phase_of(date, ref_start_alt)),
         E  = exposure_flow_std, G = gas_share_gen_pre, RU = ru_sup_flow_pre)
d35 <- d35[complete.cases(d35[, c("ci_gen", "E", "G", "RU", w_vars)]), ]
d33 <- d35[complete.cases(d35[, z_vars]), ]
cat("No Z:  ", nrow(d35), "obs,", n_distinct(d35$geo), "countries\n")
cat("With Z:", nrow(d33), "obs,", n_distinct(d33$geo), "countries; dropped:",
    paste(setdiff(unique(d35$geo), unique(d33$geo)), collapse = ", "), "\n")

# ---- Formula builders ------------------------------------------------------------
w  <- paste(w_vars, collapse = " + ")
fe <- "| geo^month + date"
fml <- function(tvar, ref, z = FALSE, gru = FALSE) {
  r   <- if (is.character(ref)) sprintf("'%s'", ref) else sprintf("c(%s)", paste(ref, collapse = ","))
  rhs <- sprintf("i(%s, E, ref = %s)", tvar, r)
  if (z)   rhs <- paste(rhs, "+", paste0(sprintf("i(%s, ", tvar), z_vars, sprintf(", ref = %s)", r), collapse = " + "))
  if (gru) rhs <- paste(rhs, "+", sprintf("i(%s, G, ref = %s) + i(%s, RU, ref = %s)", tvar, r, tvar, r))
  as.formula(paste("ci_gen ~", rhs, "+", w, fe))
}

# ---- Event study (main reference) ----------------------------------------------------
est <- list(
  "S1 keine Z (35)"        = feols(fml("eq", ref_main),                       d35, cluster = ~geo),
  "S2 + Z x Zeit (33)"     = feols(fml("eq", ref_main, z = TRUE),             d33, cluster = ~geo),
  "S3 + G, RU x Zeit (33)" = feols(fml("eq", ref_main, z = TRUE, gru = TRUE), d33, cluster = ~geo),
  "S4 = S2 ohne LVA"       = feols(fml("eq", ref_main, z = TRUE), filter(d33, geo != "Latvia"), cluster = ~geo),
  "S5 = S2 balanciert"     = feols(fml("eq", ref_main, z = TRUE), filter(d33, balanced_sample %in% TRUE), cluster = ~geo),
  "S6 = S2, Ref. 2019/20"  = feols(fml("eq", ref_alt,  z = TRUE),             d33, cluster = ~geo)
)

get_es <- function(m, name, ref) {
  ct <- as.data.frame(coeftable(m)); ct$term <- rownames(ct)
  ct %>% filter(grepl("^eq::-?[0-9]+:E$", term)) %>%
    transmute(spec = name, q = as.integer(sub("^eq::(-?[0-9]+):E$", "\\1", term)),
              b = Estimate, se = `Std. Error`) %>%
    bind_rows(tibble(spec = name, q = ref, b = 0, se = 0)) %>%
    mutate(lo = b - 1.96 * se, hi = b + 1.96 * se, k = 2 + 3 * q + 1,
           qdate = as.Date(sprintf("%d-%02d-15", 2022 + k %/% 12, k %% 12 + 1))) %>%
    select(-k)
}
es <- bind_rows(Map(function(m, n) get_es(m, n, if (grepl("2019/20", n)) ref_alt else ref_main),
                    est, names(est)))
write.csv(es, file.path(out_tab, "event_study_coefs.csv"), row.names = FALSE)

# Joint pre-trend tests (clustered Wald). Note: many restrictions vs 33-35
# clusters, so the test tends to over-reject.
pre_p <- function(m, qs) {
  nm <- intersect(paste0("eq::", qs, ":E"), names(coef(m)))
  if (!length(nm)) return(NA_real_)
  round(unname(wald(m, keep = paste0("^(", paste(nm, collapse = "|"), ")$"), print = FALSE)$p), 3)
}
tests <- bind_rows(lapply(names(est), function(n) {
  m <- est[[n]]; pre <- if (grepl("2019/20", n)) -29:-13 else -29:-21
  tibble(spec = n, `p Pre-Trend (vor Referenz)` = pre_p(m, pre),
         `p COVID + Antizipation` = pre_p(m, -8:-1), N = nobs(m))
}))
cat("\nJoint pre-trend tests (H0: all b = 0):\n"); print(as.data.frame(tests))
write.csv(tests, file.path(out_tab, "pretrend_tests.csv"), row.names = FALSE)

# ---- Phase version (one coefficient per phase; Z also by phase) ----------------------
ph <- list(
  "P1 keine Z (35)"   = feols(fml("phase", "ref"),                       d35, cluster = ~geo),
  "P2 + Z (33)"       = feols(fml("phase", "ref", z = TRUE),             d33, cluster = ~geo),
  "P3 + G, RU (33)"   = feols(fml("phase", "ref", z = TRUE, gru = TRUE), d33, cluster = ~geo),
  "P4 = P2 ohne LVA"  = feols(fml("phase", "ref", z = TRUE), filter(d33, geo != "Latvia"), cluster = ~geo),
  "P5 = P2 balanc."   = feols(fml("phase", "ref", z = TRUE), filter(d33, balanced_sample %in% TRUE), cluster = ~geo),
  "P6 = P2 Ref 19/20" = feols(fml("phase_alt", "ref", z = TRUE),         d33, cluster = ~geo)
)
dict <- c("phase::a_pre:E" = "E x vor Referenz", "phase::b_covid:E" = "E x COVID",
          "phase::c_anticip:E" = "E x Antizipation", "phase::d_acute:E" = "E x Akut (Mär22-Feb23)",
          "phase::e_adjust:E" = "E x Anpassung (ab Mär23)",
          "phase_alt::a_pre:E" = "E x vor Referenz", "phase_alt::b_covid:E" = "E x COVID",
          "phase_alt::c_anticip:E" = "E x Antizipation", "phase_alt::d_acute:E" = "E x Akut (Mär22-Feb23)",
          "phase_alt::e_adjust:E" = "E x Anpassung (ab Mär23)")
cat("\nPhase specification (E x phase, g/kWh per 1 SD exposure; reference Mar 2017 - Feb 2020,\n",
    "P6: Mar 2019 - Feb 2020):\n")
print(etable(ph, keep = "%^phase(_alt)?::.*:E$", dict = dict, digits = 2, se.below = TRUE))
etable(ph, keep = "%^phase(_alt)?::.*:E$", dict = dict, digits = 2, se.below = TRUE,
       file = file.path(out_tab, "phase_spec.tex"), replace = TRUE)

# ---- Leave-one-out on P2 ------------------------------------------------------------
b_p2 <- coeftable(ph[["P2 + Z (33)"]])
loo <- bind_rows(lapply(sort(unique(d33$geo)), function(g) {
  ct <- coeftable(feols(fml("phase", "ref", z = TRUE), filter(d33, geo != g), cluster = ~geo))
  tibble(dropped = g,
         acute = ct["phase::d_acute:E", 1], acute_se = ct["phase::d_acute:E", 2],
         adjust = ct["phase::e_adjust:E", 1], pre = ct["phase::a_pre:E", 1])
}))
write.csv(loo, file.path(out_tab, "leave_one_out_phase.csv"), row.names = FALSE)
cat("\nLeave-one-out (P2), acute phase: range", round(range(loo$acute), 1), "; most influential:\n")
print(loo %>% mutate(dev = acute - b_p2["phase::d_acute:E", 1]) %>%
        arrange(desc(abs(dev))) %>% head(5) %>% select(dropped, acute, pre, dev))

# ---- Figures -----------------------------------------------------------------------
shade <- function(ref_from) list(
  annotate("rect", xmin = ref_from, xmax = as.Date("2020-02-28"),
           ymin = -Inf, ymax = Inf, fill = "grey85", alpha = .5),
  annotate("rect", xmin = as.Date("2021-07-01"), xmax = as.Date("2022-02-28"),
           ymin = -Inf, ymax = Inf, fill = "orange", alpha = .15),
  geom_vline(xintercept = as.Date("2022-02-24"), linetype = 2),
  geom_hline(yintercept = 0, colour = "grey50"))

g1 <- ggplot(filter(es, spec %in% names(est)[1:3]), aes(qdate, b)) + shade(ref_start_main) +
  geom_ribbon(aes(ymin = lo, ymax = hi), fill = "#3b75af", alpha = .2) +
  geom_line(colour = "#3b75af") + geom_point(colour = "#3b75af", size = 1.2) +
  facet_wrap(~spec, ncol = 1) +
  labs(x = NULL, y = "Effekt auf CI (gCO2e/kWh) pro 1 SD Exposure",
       title = "Event Study: Kohlenstoffintensität ~ Exposure x Event-Quartal",
       subtitle = "Referenz Mär 2017 - Feb 2020 (grau); orange: Antizipation; 95%-KI, Cluster Land") +
  theme_minimal(base_size = 10)
ggsave(file.path(out_fig, "es_ci_gen_main.png"), g1, width = 7.5, height = 8, dpi = 200, bg = "white")

g2 <- ggplot(filter(es, spec %in% names(est)[c(2, 4, 5, 6)]), aes(qdate, b, colour = spec)) +
  shade(ref_start_main) + geom_line() + geom_point(size = 1) +
  labs(x = NULL, y = "Effekt pro 1 SD Exposure", colour = NULL,
       title = "Robustheit: ohne Lettland, balanciert, alte Referenz 2019/20") +
  theme_minimal(base_size = 10) + theme(legend.position = "bottom")
ggsave(file.path(out_fig, "es_ci_gen_robust.png"), g2, width = 7.5, height = 4.2, dpi = 200, bg = "white")

phd <- bind_rows(lapply(names(ph), function(n) {
  ct <- as.data.frame(coeftable(ph[[n]])); ct$term <- rownames(ct)
  ct %>% filter(grepl("^phase(_alt)?::.*:E$", term)) %>%
    transmute(spec = n, phase = sub("^phase(_alt)?::(.*):E$", "\\2", term),
              b = Estimate, se = `Std. Error`)
})) %>% mutate(phase = factor(phase, levels = c("a_pre", "b_covid", "c_anticip", "d_acute", "e_adjust"),
                              labels = c("vor Ref.", "COVID", "Antizip.", "Akut", "Anpassung")),
               spec = factor(spec, levels = names(ph)))
g3 <- ggplot(phd, aes(phase, b, colour = spec)) + geom_hline(yintercept = 0, colour = "grey50") +
  geom_pointrange(aes(ymin = b - 1.96 * se, ymax = b + 1.96 * se),
                  position = position_dodge(width = .6), size = .25) +
  labs(x = NULL, y = "Effekt pro 1 SD Exposure (g/kWh)", colour = NULL,
       title = "Phasen-Spezifikation", subtitle = "Referenz Mär 2017 - Feb 2020 (P6: Mär 2019 - Feb 2020)") +
  theme_minimal(base_size = 10) + theme(legend.position = "bottom")
ggsave(file.path(out_fig, "phase_ci_gen.png"), g3, width = 7.5, height = 4.5, dpi = 200, bg = "white")

g4 <- ggplot(loo, aes(reorder(dropped, acute), acute)) +
  geom_hline(yintercept = b_p2["phase::d_acute:E", 1], linetype = 2) +
  geom_pointrange(aes(ymin = acute - 1.96 * acute_se, ymax = acute + 1.96 * acute_se), size = .2) +
  coord_flip() + labs(x = "weggelassenes Land", y = "Effekt Akutphase pro 1 SD",
                      title = "Leave-one-out, Phasen-Spezifikation P2") +
  theme_minimal(base_size = 9)
ggsave(file.path(out_fig, "loo_acute.png"), g4, width = 6, height = 6.5, dpi = 200, bg = "white")

# remove figures of the earlier test run that no longer exist in this script
unlink(file.path(out_fig, "es_ci_gen_35.png"))
unlink(file.path(out_tab, "phase_spec_ref1719.tex"))

cat("\nDone.\n")
