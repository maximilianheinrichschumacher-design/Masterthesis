# ARCHIVED (Nov 2026): superseded by code/02_build_panel.R section 3.3,
# which reads the ERA5 files and merges them into the panel directly.
# Kept for reference only; not part of the pipeline.

library(dplyr)

#######################
# Era 5 Panel 
#######################

# 1. Beide RDS-Dateien einlesen
era5_panel <- readRDS("C:/Masterarbeit_Daten/99. Aufbereitet/01era5_panel_eu.rds")


####################
#Emission intensity 
####################

# Bitte hier den tatsächlichen Dateipfad für dein Emissions-Panel einfügen
emissions_panel <- readRDS("C:/Masterarbeit_Daten/99. Aufbereitet/emission_intensity.rds") 




###################
# Merge Era5 and Emission intensity 
###################
# 2. Datensätze zusammenführen
# left_join behält alle Zeilen des Emissions-Panels und spielt die passenden Wetterdaten an
master_panel <- left_join(
  emissions_panel,
  era5_panel,
  by = c("Iso3_code" = "Country", "Time" = "Jahr", "month" = "month")
)

# 3. Kontrolle des finalen Datensatzes
head(master_panel)