# 2. Paket laden (muss bei jedem Neustart von R oder RStudio ausgeführt werden)
library(eurostat)
library(restatapi)
library(dplyr)
library(janitor)
library(tidyr)
library(readr)
library(lubridate)
library(countrycode)
# 1. Struktur des Datensatzes abrufen (z.B. für nrg_cb_gas)
# struktur_gas <- get_eurostat_dsd("nrg_cb_gas")

################################
# Gas Consumption different Indicators
################################
gas_consumption <- get_eurostat(
  id = "nrg_cb_gas", 
  filters = list(
    nrg_bal = c("NRG_E", "FC", "FC_E", "FC_NE", "ID", "IC_CAL", "IC_OBS"), 
    siec = "G3000",
    unit = "TJ_GCV",      # <--- THE FIX: Explicitly request only Terajoules
    time = 2010:2024
  ), 
  type = "label", 
  time_format = "num"
) %>%
  select(geo, time, nrg_bal, values) %>%
  pivot_wider(
    names_from = nrg_bal, 
    values_from = values,
    names_prefix = "gas_" 
  ) %>%
  clean_names()


################################
# Oil and petroleum products imports - annual data nrg_ti_oil
###############################
oil_import <- get_eurostat(
  id = "nrg_ti_oil",
  filters = list(
    partner = c("RU", "TOTAL"),
    siec = "O4000",
    unit = "THS_T",         # FIX: Tausend Tonnen, um Duplikate zu vermeiden
    time = 2010:2024 
  ),
  type = "label", 
  time_format = "num"
) %>%
  # Nur die relevanten Spalten behalten (hier ist 'partner' wichtig!)
  select(geo, time, partner, values) %>%
  # Aus den Handelspartnern eigene Spalten machen
  pivot_wider(
    names_from = partner,
    values_from = values,
    names_prefix = "oil_import_"
  ) %>%
  clean_names()

################################
# Solid fossil fuels imports nrg_ti_sff
###############################

coal_import <- get_eurostat(
  id = "nrg_ti_sff",
  filters = list(
    partner = c("RU", "TOTAL"),
    siec = "C0000X0350-0370",
    unit = "THS_T",         # FIX: Tausend Tonnen
    time = 2010:2024 
  ),
  type = "label", 
  time_format = "num"
) %>%
  select(geo, time, partner, values) %>%
  pivot_wider(
    names_from = partner,
    values_from = values,
    names_prefix = "coal_import_"
  ) %>%
  clean_names()

################################
# Natural gas import dependency by country of origin nrg_ind_idogas
###############################
gas_import_dependency <- get_eurostat(
  id = "nrg_ind_idogas",
  filters = list(
    partner = c("RU", "TOTAL", "NO", "QA", "US", "UK", "NG", "DZ"),
    siec = "G3000",
    unit = "PC",            # FIX: Prozent (Percentage) für Abhängigkeitsquoten
    time = 2015:2020 
  ),
  type = "label", 
  time_format = "num"
) %>%
  select(geo, time, partner, values) %>%
  pivot_wider(
    names_from = partner,
    values_from = values,
    names_prefix = "gas_dep_" # z.B. "gas_dep_russian_federation"
  ) %>%
  clean_names()

################################
# Electricity Capacity
###############################

capacity_detailed <- get_eurostat(
  id = "nrg_inf_epc", 
  filters = list(
    plant_tec = "CAP_NET_ELC", 
    operator = "TOTAL",        
    unit = "MW",               
    # Explicitly request Total plus the individual sources
    siec = c(
      "TOTAL",       # Total
      "G3000",       # Natural gas
      "C0000",       # Coal and manufactured gases
      "O4000",       # Oil and petroleum products
      "N9000",       # Nuclear fuels
      "RA100",       # Hydro
      "RA200",       # Geothermal
      "RA300",       # Wind
      "RA420",       # Solar photovoltaic
      "R5000_W6000"  # Biofuels and waste
    ),
    time = 2010:2024           
  ), 
  type = "label", 
  time_format = "num"
) %>%
  select(geo, time, siec, values) %>%
  pivot_wider(
    names_from = siec, 
    values_from = values,
    names_prefix = "cap_"
  ) %>%
  clean_names()


################################
# Data mergen
###############################

# Alle Datensätze nacheinander über 'geo' und 'time' zusammenfügen
eurostat_panel <- gas_consumption %>%
  full_join(oil_import, by = c("geo", "time")) %>%
  full_join(coal_import, by = c("geo", "time")) %>%
  full_join(capacity_detailed, by = c("geo","time")) %>%
  full_join(gas_import_dependency, by = c("geo", "time")) %>%
  
  # Am Ende alles sauber alphabetisch nach Land und chronologisch nach Jahr sortieren
  arrange(geo, time)

##############################
# Russia share 
##############################

eurostat_panel <- eurostat_panel %>%
  mutate(
    # Anteil in Prozent: (Importe aus RU / Gesamtimporte) * 100
    oil_share_ru_pct = (oil_import_russia/ oil_import_total) * 100,
    
    coal_share_ru_pct = (coal_import_russia / coal_import_total) * 100
  )

#############################
# EMBER Electricity Data Set 
############################

# read_delim statt read_csv verwenden und das Trennzeichen (delim) angeben
electricity_data <- read_delim(
  "C:/Masterarbeit_Daten/01. European Electricity Generation and Emissions 2015–2026/release_generation_monthly_lower.csv", 
  delim = ";"
) %>%
  clean_names()

electricity_data <- electricity_data %>%
  mutate(
    # 1. dmy() wandelt den Text "31.01.2020" in ein maschinenlesbares Datum um
    date_clean = dmy(date), 
    
    # 2. Jetzt lassen sich Jahr und Monat problemlos extrahieren
    time = year(date_clean),
    month = month(date_clean),
  
  ) %>%
  # (Optional) Die alte, fehlerhafte Textspalte entfernen und aufräumen
  select(-date) %>%
  rename(date = date_clean)

electricity_data <- electricity_data %>%
  rename(geo = area)

######################
# Panel Namen angleichen
######################

electricity_data <- electricity_data %>%
  mutate(geo = recode(geo, "Bosnia Herzegovina" = "Bosnia and Herzegovina"))

eurostat_panel <- eurostat_panel %>%
  mutate(geo = recode(geo, "Kosovo*" = "Kosovo"))


##############################
#Merge Electricity and Eurosstat Data
##############################

final_panel <- electricity_data %>%
  mutate(
    # 1. Zwingend notwendig für den Join: Die Jahres-Spalte 'time' aus dem Datum extrahieren
    # (Falls date noch Text ist, hier time = year(dmy(date)) nutzen)
    time = year(date),
  ) %>%
  
  # 3. Daten um Aggregate bereinigen (z.B. "EU27" erhält in Schritt 2 ein NA, weil es kein einzelnes Land ist)
  filter(!is.na(geo)) %>%
  
  # 4. Der Join mit deinen Eurostat-Daten
  left_join(eurostat_panel, by = c("geo", "time")) %>%
  
  arrange(geo, date)

#hier einmal vom charakter umformatieren
final_panel <- final_panel %>%
  mutate(across(c(generation_t_wh,
                  generation_yo_y_change_t_wh, 
                  generation_yo_y_change_percent, 
                  share_of_generation_percent, 
                  share_of_generation_yo_y_change_percent_points,
                  emissions_mt_co2e,
                  emissions_yo_y_change_mt_co2e,
                  emissions_yo_y_change_percent,
                  share_of_emissions_percent), ~ as.numeric(gsub(",", ".", .))))

###############################
# Emission intensity total generation
###############################

emission_intensity_panel <- final_panel %>%
  # 1. Nur die Gesamtstromerzeugung filtern
  filter(electricity_source == "Total generation") %>%
  
  # 2. Zur Sicherheit: Entferne direkt Zeilen, in denen deine y-Variable fehlt (NAs),
  #    damit fixest dir später nicht unvorhergesehen Beobachtungen löscht.
  filter(!is.na(emissions_intensity_g_co2e_k_wh))

# 1. Anteile aus den un-gefilterten Originaldaten ziehen und ins Wide-Format bringen
source_shares <- electricity_data %>%
  # Nur die relevanten Spalten behalten (geo oder area, date, Quelle, Anteil)
  # WICHTIG: Nutze hier 'geo', falls du es in electricity_data schon umbenannt hattest. 
  # Falls es dort noch 'area' oder 'Area' heißt, ändere 'geo' unten entsprechend in 'area' um.
  select(geo, date, electricity_source, share_of_generation_percent) %>%
  
  # Optional, aber empfohlen: Filtere nur die für dich relevanten Quellen heraus, 
  # damit du nicht 20 unnötige Spalten (wie "Other fossil") erstellst.
  filter(electricity_source %in% c("Gas", "Coal", "Wind", "Solar", "Nuclear", "Hydro")) %>%
  
  # Pivot: Macht aus den Stromquellen eigene Spalten!
  pivot_wider(
    names_from = electricity_source,
    values_from = share_of_generation_percent,
    names_prefix = "share_" # Setzt "share_" vor den Namen (z.B. "share_Gas")
  )

emission_intensity_panel <- emission_intensity_panel %>%
  left_join(source_shares, by = c("geo", "date"))

emission_intensity_panel <- emission_intensity_panel %>%
  mutate(across(c(share_Solar,
                  share_Nuclear, 
                  share_Hydro, 
                  share_Gas, 
                  share_Wind,
                  share_Coal), ~ as.numeric(gsub(",", ".", .))))




saveRDS(era5_panel_eu, "C:/Masterarbeit_Daten/99. Aufbereitet/emission_intensity.rds")


