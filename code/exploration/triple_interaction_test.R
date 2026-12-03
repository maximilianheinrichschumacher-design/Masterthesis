################################################################################
# triple_interaction_test.R: TEST (not final)
#
# Does exposure matter more where coal capacity allows a switch?
#   ci_gen_it = a_{i,calmonth} + l_t + sum_p [ b_p E_i + c_p C_i + h_p E_i*C_i ] 1[p]
#               + sum_k sum_p d_kp Z_ik 1[p] + weather + e_it
# p = phases (reference Mar 2017 - Feb 2020), C_i = pre-war capacity share,
# centred at the sample mean (b_p = effect of E at average capacity).
# h_p > 0 in the acute phase would support "switch where possible".
#
# Variant B: E x phase separately for countries above / below median capacity.
# Capacity: solid_cap_share_pre (coal + multi-fuel solid), robustness
# coal_cap_share_pre (coal only). 33 countries (GBR, CHE lack capacity data).
################################################################################

suppressPackageStartupMessages({ library(dplyr); library(fixest); library(ggplot2) })
out_fig <- "output/figures/exploration"; out_tab <- "output/tables/exploration"

p <- as.data.frame(readRDS("data/processed/final_panel.rds"))
w_vars <- c("hdd", "cdd", "wind_pot", "solar_pot", "precip")
z_other <- c("coal_share_gen_pre", "ren_share_gen_pre", "coal_share_ru_pre")

d <- p %>%
  filter(main_sample %in% TRUE, year >= 2015, year <= 2024) %>%
  mutate(phase = factor(case_when(
           date <  as.Date("2017-03-01") ~ "a_pre",
           date <  as.Date("2020-03-01") ~ "ref",
           date <  as.Date("2021-07-01") ~ "b_covid",
           date <  as.Date("2022-03-01") ~ "c_anticip",
           date <  as.Date("2023-03-01") ~ "d_acute",
           TRUE                          ~ "e_adjust")),
         E = exposure_flow_std)
d <- d[complete.cases(d[, c("ci_gen", "E", "solid_cap_share_pre", "coal_cap_share_pre",
                            z_other, w_vars)]), ]

# country-level overview
cs <- d %>% distinct(geo, .keep_all = TRUE) %>%
  select(geo, exposure_flow, solid_cap_share_pre, coal_cap_share_pre) %>% arrange(desc(exposure_flow))
cat("Countries:", nrow(cs), "\n"); print(cs %>% mutate(across(where(is.numeric), ~ round(.x, 3))), row.names = FALSE)
cat("Corr(E, solid cap) =", round(cor(cs$exposure_flow, cs$solid_cap_share_pre), 2),
    "; Corr(E, coal cap) =", round(cor(cs$exposure_flow, cs$coal_cap_share_pre), 2), "\n")

w  <- paste(w_vars, collapse = " + ")
zo <- paste0("i(phase, ", z_other, ", ref = 'ref')", collapse = " + ")
fe <- "| geo^month + date"

run_triple <- function(capvar) {
  dd <- d %>% mutate(C = .data[[capvar]] - mean(cs[[capvar]]), EC = E * C)
  f <- as.formula(paste("ci_gen ~ i(phase, E, ref = 'ref') + i(phase, C, ref = 'ref') +",
                        "i(phase, EC, ref = 'ref') +", zo, "+", w, fe))
  feols(f, dd, cluster = ~geo)
}
run_split <- function(capvar) {
  med <- median(cs[[capvar]])
  dd <- d %>% mutate(hi = factor(ifelse(.data[[capvar]] > med, "hoch", "niedrig")),
                     E_hi = E * (hi == "hoch"), E_lo = E * (hi == "niedrig"))
  f <- as.formula(paste("ci_gen ~ i(phase, E_hi, ref = 'ref') + i(phase, E_lo, ref = 'ref') +",
                        "i(phase, hi, ref = 'ref', ref2 = 'niedrig') +", zo, "+", w, fe))
  list(model = feols(f, dd, cluster = ~geo), med = med,
       n = table(distinct(dd, geo, hi)$hi))
}

tr  <- list("Triple: feste Brennst." = run_triple("solid_cap_share_pre"),
            "Triple: nur Kohle"      = run_triple("coal_cap_share_pre"))
spl <- list("Split: feste Brennst."  = run_split("solid_cap_share_pre"),
            "Split: nur Kohle"       = run_split("coal_cap_share_pre"))

dict <- c(E = "E", C = "Kapazität (zentriert)", EC = "E x Kapazität",
          E_hi = "E (hohe Kapazität)", E_lo = "E (niedrige Kapazität)",
          a_pre = "vor Ref.", b_covid = "COVID", c_anticip = "Antizip.",
          d_acute = "Akut", e_adjust = "Anpassung")

cat("\n=== Triple interaction (continuous capacity, centred) ===\n")
print(etable(tr, keep = "%^phase::.*:(E|EC)$", dict = dict, digits = 2, se.below = TRUE))
cat("\n=== Split by median capacity ===\n")
for (n in names(spl)) cat(n, ": median", round(spl[[n]]$med, 3), "; countries hoch/niedrig =",
                          spl[[n]]$n["hoch"], "/", spl[[n]]$n["niedrig"], "\n")
print(etable(lapply(spl, `[[`, "model"), keep = "%^phase::.*:E_(hi|lo)$", dict = dict,
             digits = 2, se.below = TRUE))

etable(c(tr, lapply(spl, `[[`, "model")), keep = "%^phase::.*:(E|EC|E_hi|E_lo)$", dict = dict,
       digits = 2, se.below = TRUE, file = file.path(out_tab, "triple_interaction.tex"), replace = TRUE)

# Figure: split version, E x phase by capacity group
pd <- bind_rows(lapply(names(spl), function(n) {
  ct <- as.data.frame(coeftable(spl[[n]]$model)); ct$term <- rownames(ct)
  ct %>% filter(grepl("^phase::.*:E_(hi|lo)$", term)) %>%
    transmute(spec = n, phase = sub("^phase::(.*):E_.*$", "\\1", term),
              group = ifelse(grepl("E_hi$", term), "hohe Kohlekapazität", "niedrige Kohlekapazität"),
              b = Estimate, se = `Std. Error`)
})) %>% mutate(phase = factor(phase, c("a_pre", "b_covid", "c_anticip", "d_acute", "e_adjust"),
                              c("vor Ref.", "COVID", "Antizip.", "Akut", "Anpassung")))
g <- ggplot(pd, aes(phase, b, colour = group)) + geom_hline(yintercept = 0, colour = "grey50") +
  geom_pointrange(aes(ymin = b - 1.96 * se, ymax = b + 1.96 * se),
                  position = position_dodge(width = .5), size = .3) +
  facet_wrap(~spec) + scale_colour_manual(values = c("#c0392b", "#3b75af")) +
  labs(x = NULL, y = "Effekt von E auf CI (g/kWh pro 1 SD)", colour = NULL,
       title = "Effekt der Exposure nach Kohlekapazität (Median-Split)",
       subtitle = "Referenz Mär 2017 - Feb 2020; Z x Phase und Wetter kontrolliert; 95%-KI, Cluster Land") +
  theme_minimal(base_size = 10) + theme(legend.position = "bottom")
ggsave(file.path(out_fig, "triple_split_ci_gen.png"), g, width = 8, height = 4.3, dpi = 200, bg = "white")
cat("\nDone.\n")
