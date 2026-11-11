# ARCHIVED (Nov 2026): superseded by code/02_build_panel.R section 3.3,
# which reads the ERA5 files and merges them into the panel directly.
# Kept for reference only; not part of the pipeline.

library(dplyr)
library(readr)
library(purrr)
library(stringr)
library(tidyr)
library(lubridate)

# 1. Dateipfade definieren
ordner_pfad <- "C:/Masterarbeit_Daten/06. Era5/"
dateien <- list.files(path = ordner_pfad, pattern = "\\.csv$", full.names = TRUE)

# Liste der europäischen Ländercodes (bei Bedarf anpassen)
euro_codes <- c(
  "AL", "AT", "BA", "BE", "BG", "CH", "CY", "CZ", "DE", "DK", 
  "EE", "ES", "FI", "FR", "GB", "GR", "HR", "HU", "IE", "IS", 
  "IT", "LT", "LU", "LV", "MD", "ME", "MK", "MT", "NL", "NO", 
  "PL", "PT", "RO", "RS", "SE", "SI", "SK", "UA", "XK"
)

# 2. Komplette Datenaufbereitung in einer Pipeline
era5_panel_eu <- dateien %>%
  set_names(basename(dateien)) %>% 
  map_dfr(~ read_csv(.x, comment = "#", show_col_types = FALSE), .id = "Dateiname") %>%
  mutate(Variable = str_extract(Dateiname, "(?<=T639_)[A-Z]{3}")) %>%
  pivot_longer(
    cols = -c(Dateiname, Date, Variable),
    names_to = "Country",
    values_to = "Value"
  ) %>%
  select(-Dateiname) %>%
  pivot_wider(
    names_from = Variable,
    values_from = Value
  ) %>%
  filter(Country %in% euro_codes) %>%
  rename(
    Cooling_Degree_Days = CDD,
    Heating_Degree_Days = HDD,
    Energy_Degree_Days  = EDD,
    Solar_PV            = SPV,
    Wind_Onshore        = WON,
    Capacity_Weighted_Precipitation = IWP
  ) %>%
  # Datum aufteilen
  mutate(
    Jahr = year(Date),
    month = month(Date)
  ) %>%
  # Ursprüngliche Date-Spalte entfernen, da Jahr und Monat nun separat vorliegen
  select(-Date)

# 3. Finalen Datensatz speichern
saveRDS(era5_panel_eu, "C:/Masterarbeit_Daten/06. Era5/era5_panel_eu_final.rds")