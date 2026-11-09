# EXPLORATION (old): yearly pre-trend plots and a first event study.
# Written for the earlier data object emission_intensity_panel, which no longer
# exists. To reuse, load data/processed/final_panel.rds and rename variables
# (ci_gen, exposure, year, geo). Not part of the pipeline.

library(dplyr)
library(ggplot2)
library(tidyr)
library(broom)
library(fixest)

# 1. Statische Exposure berechnen (Ø 2015-2019, um Endogenität zu vermeiden)
exposure_df <- emission_intensity_panel %>%
  filter(time >= 2015 & time <= 2019) %>%
  group_by(geo) %>%
  summarise(exposure = mean(gas_dep_russia, na.rm = TRUE), .groups = "drop") %>%
  filter(!is.na(exposure))

# 2. Jahresmittelwerte berechnen (glättet Saisonalität komplett)
df_yearly <- emission_intensity_panel %>%
  filter(time >= 2015 & time <= 2024) %>%
  group_by(geo, time) %>%
  summarise(
    intensity = mean(emissions_intensity_g_co2e_k_wh, na.rm = TRUE),
    # Falls du die Kohledaten hast, füge sie hier ein:
    # coal_gen = mean(coal_generation_t_wh, na.rm = TRUE),
    .groups = "drop"
  ) %>%
  inner_join(exposure_df, by = "geo") %>%
  # Nur Länder behalten, die 2021 Daten haben (wichtig für die Indexierung in Schritt 2)
  group_by(geo) %>%
  filter(any(time == 2021)) %>%
  ungroup()


ggplot(df_yearly, aes(x = time, y = intensity, group = geo, color = exposure)) +
  geom_line(alpha = 0.6, linewidth = 0.8) +
  scale_color_viridis_c(option = "magma", direction = -1) +
  geom_vline(xintercept = 2021.5, linetype = "dashed", color = "black") +
  scale_x_continuous(breaks = 2015:2024) +
  labs(
    title = "Schritt 1: Jahresmittel der CO2-Intensität pro Land",
    x = "Jahr", y = "CO2-Intensität (g CO2e/kWh)", color = "Exposure"
  ) +
  theme_minimal()

# Terzile bilden und indexieren
df_terciles <- df_yearly %>%
  mutate(exposure_tercile = ntile(exposure, 3)) %>%
  mutate(exposure_group = case_when(
    exposure_tercile == 1 ~ "1. Niedrig",
    exposure_tercile == 2 ~ "2. Mittel",
    exposure_tercile == 3 ~ "3. Hoch"
  )) %>%
  group_by(geo) %>%
  mutate(
    # Setzt 2021 = 100 für jedes Land
    idx_intensity = (intensity / intensity[time == 2021]) * 100
    # Für Kohle: idx_coal = (coal_gen / coal_gen[time == 2021]) * 100
  ) %>%
  ungroup()

# Durchschnittliche indexierte Entwicklung pro Gruppe plotten
df_terciles %>%
  group_by(time, exposure_group) %>%
  summarise(mean_idx = mean(idx_intensity, na.rm = TRUE), .groups = "drop") %>%
  ggplot(aes(x = time, y = mean_idx, color = exposure_group)) +
  geom_line(linewidth = 1.2) +
  geom_point(size = 3) +
  geom_vline(xintercept = 2021, linetype = "dashed") +
  geom_hline(yintercept = 100, color = "gray80") +
  scale_x_continuous(breaks = 2015:2024) +
  labs(
    title = "Schritt 2: Relative Entwicklung (2021 = 100)",
    subtitle = "Parallel Trends vor 2022? Knick ab 2022?",
    x = "Jahr", y = "Index (2021 = 100)", color = "Exposure Terzil"
  ) +
  theme_minimal()


# Funktion, um die Steigung (Slope) für einen Zeitraum zu berechnen
get_slopes <- function(data, exclude_2020 = FALSE) {
  if(exclude_2020) data <- filter(data, time != 2020)
  
  data %>%
    group_by(geo) %>%
    do(tidy(lm(intensity ~ time, data = .))) %>%
    filter(term == "time") %>%
    select(geo, slope = estimate) %>%
    inner_join(exposure_df, by = "geo")
}


# Vortrend (2015-2021) MIT 2020
slopes_with_2020 <- df_yearly %>% filter(time <= 2021) %>% get_slopes()
cor_with <- cor.test(slopes_with_2020$slope, slopes_with_2020$exposure)

# Vortrend (2015-2021) OHNE 2020
slopes_without_2020 <- df_yearly %>% filter(time <= 2021) %>% get_slopes(exclude_2020 = TRUE)
cor_without <- cor.test(slopes_without_2020$slope, slopes_without_2020$exposure)

# Ausgabe der Korrelationen in der Konsole
print(paste("Korrelation (mit 2020):", round(cor_with$estimate, 3), "| p-Wert:", round(cor_with$p.value, 3)))
print(paste("Korrelation (ohne 2020):", round(cor_without$estimate, 3), "| p-Wert:", round(cor_without$p.value, 3)))

# Plot des Vortrends gegen Exposure (ohne 2020 als sauberes Beispiel)
ggplot(slopes_without_2020, aes(x = exposure, y = slope)) +
  geom_hline(yintercept = 0, linetype = "dashed") +
  geom_point(size = 3, alpha = 0.7, color = "steelblue") +
  geom_smooth(method = "lm", color = "darkred", se = FALSE) +
  labs(
    title = "Schritt 3: Vortrend vs. Exposure (Ohne 2020)",
    x = "Exposure (Ø Gasabhängigkeit 2015-19)", 
    y = "Vortrend (Steigung 2015-2021)"
  ) +
  theme_minimal()

# Vortrend (2015-2021) MIT 2020
slopes_with_2020 <- df_yearly %>% filter(time <= 2021) %>% get_slopes()
cor_with <- cor.test(slopes_with_2020$slope, slopes_with_2020$exposure)

# Vortrend (2015-2021) OHNE 2020
slopes_without_2020 <- df_yearly %>% filter(time <= 2021) %>% get_slopes(exclude_2020 = TRUE)
cor_without <- cor.test(slopes_without_2020$slope, slopes_without_2020$exposure)

# Ausgabe der Korrelationen in der Konsole
print(paste("Korrelation (mit 2020):", round(cor_with$estimate, 3), "| p-Wert:", round(cor_with$p.value, 3)))
print(paste("Korrelation (ohne 2020):", round(cor_without$estimate, 3), "| p-Wert:", round(cor_without$p.value, 3)))

# Plot des Vortrends gegen Exposure (ohne 2020 als sauberes Beispiel)
ggplot(slopes_without_2020, aes(x = exposure, y = slope)) +
  geom_hline(yintercept = 0, linetype = "dashed") +
  geom_point(size = 3, alpha = 0.7, color = "steelblue") +
  geom_smooth(method = "lm", color = "darkred", se = FALSE) +
  labs(
    title = "Schritt 3: Vortrend vs. Exposure (Ohne 2020)",
    x = "Exposure (Ø Gasabhängigkeit 2015-19)", 
    y = "Vortrend (Steigung 2015-2021)"
  ) +
  theme_minimal()


# i(time, exposure, ref = 2021) erstellt automatisch die Interaktionen für jedes Jahr
event_study <- feols(intensity ~ i(time, exposure, ref = 2021) | geo + time, data = df_yearly)

# Plot der Event-Study Koeffizienten
iplot(event_study, 
      main = "Schritt 4: Event-Study Koeffizienten (Referenzjahr 2021)",
      xlab = "Jahr", ylab = "Effekt der Exposure auf CO2-Intensität")

# Formaler Joint-Test der Pre-Trends (Sind alle Koeffizienten vor 2021 gemeinsam null?)
wald(event_study, keep = "time::201[5-9]|time::2020")


# Wir nutzen nur Daten bis 2021 und tun so, als wäre der Schock 2019 passiert
df_placebo <- df_yearly %>% filter(time <= 2021)

placebo_study <- feols(intensity ~ i(time, exposure, ref = 2019) | geo + time, data = df_placebo)

iplot(placebo_study, 
      main = "Schritt 5: Placebo-Test (Falsches Referenzjahr 2019)",
      xlab = "Jahr", ylab = "Placebo-Effekt der Exposure")

# Joint-Test für die künstlichen Pre-Trends vor 2019
wald(placebo_study, keep = "time::201[5-8]")


# Steigung VORHER (2015-2021)
slopes_pre <- df_yearly %>% filter(time <= 2021) %>% get_slopes(exclude_2020 = TRUE) %>% rename(slope_pre = slope)

# Steigung NACHHER (2022-2024)
slopes_post <- df_yearly %>% filter(time >= 2022) %>% get_slopes() %>% rename(slope_post = slope)

# Differenz der Steigungen (Knick) berechnen
slope_diff <- slopes_pre %>%
  inner_join(slopes_post %>% select(geo, slope_post), by = "geo") %>%
  mutate(delta_slope = slope_post - slope_pre)

ggplot(slope_diff, aes(x = exposure, y = delta_slope)) +
  geom_hline(yintercept = 0, linetype = "dashed") +
  geom_point(size = 3, alpha = 0.7, color = "darkorange") +
  geom_smooth(method = "lm", color = "darkred") +
  labs(
    title = "Schritt 6: Veränderung des Trends (Knick) vs. Exposure",
    x = "Exposure (Ø Gasabhängigkeit 2015-19)", 
    y = "Knick (Trend Nachher minus Trend Vorher)"
  ) +
  theme_minimal()
