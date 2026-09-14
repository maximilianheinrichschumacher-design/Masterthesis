
#Hier einmal den DAtensatz zum ueberpruefen vom Global Carbon Project.
# Fuer die territorialen Country co2 emissions und die AV total co2 emissions

install.packages("readxl")
install.packages("ggplot2")

library(ggplot2)
library(readxl)
library(data.table)

# hiermit schauen wie die excel aufgebaut ist welche sheets. Hier kann man sich aber auch
# direkt in Excel einfach einen ueberblick verschaffen. 
#
data_dir <- "C:/Masterarbeit_Daten/Territorialco2"

excel_sheets(file.path(data_dir, "National_Fossil_Carbon_Emissions_2025_v0.3.xlsx"))

co2 <- read_excel(file.path(data_dir, "National_Fossil_Carbon_Emissions_2025_v0.3.xlsx"),
                  sheet = "Territorial Emissions")

# die ersten 9 Zeilen sind beschreibung und referenzen 
# dann kommt Zeile 10 und 11 country name 
# dann panel daten von 1850 bis 2024 zum co2 ausstoss der verschiedenne länder
# spalten sind die länder und international shipping aviation extra
# kontinente auch aggregiert
# länder >200
head(co2)
str(co2)
dim(co2)

co2_wide <- read_excel(file.path(data_dir, "National_Fossil_Carbon_Emissions_2025_v0.3.xlsx"),
                       sheet = "Territorial Emissions",
                       skip = 11)   # überspringt bis inkl. Zeile 10, Zeile 11 wird zum Header

names(co2_wide)[1:5]   # zur Kontrolle - erste Spalte sollte "Year" o.ä. sein

names(co2_wide)[1] <- "year"



setDT(co2_wide)

co2_long <- melt(co2_wide, 
                 id.vars = names(co2_wide)[1],   # die Jahr-Spalte
                 variable.name = "country_name", 
                 value.name = "co2")

setnames(co2_long, names(co2_wide)[1], "year")

# jetzt mal kurz schauen ob sich die territorialen co2 emission nach 
# kriegseinbruch verändern
# kurz mit claude eingeordnet nach russland exponiertheit (das natuerlich später
# fundiert nach importabhängigkeit oder ggf. energie abhängigkeit.
# aber Bild zeigt klaren shift in den co2 emission)



hoch_exponiert <- c("Germany", "Poland", "Slovakia", "Hungary", "Czechia", 
                    "Austria", "Bulgaria", "Finland", "Italy", 
                    "Latvia", "Lithuania", "Estonia", "Serbia",
                    "Greece", "Slovenia", "Croatia", "Romania", 
                    "North Macedonia", "Turkey")

niedrig_exponiert <- c("USA", "United Kingdom", "Spain", "Portugal", 
                       "Ireland", "Norway", "Canada", "Australia", "Japan",
                       "France", "Netherlands", "Sweden", "Switzerland",
                       "South Korea", "New Zealand", "Belgium")

alle_namen <- c(hoch_exponiert, niedrig_exponiert)

check_data <- co2_long[country_name %in% alle_namen]
# Erstmal Namen bestätigen - GCP schreibt manche Länder anders als erwartet

check_data[, gruppe := ifelse(country_name %in% hoch_exponiert, "Hoch exponiert", "Niedrig exponiert")]
check_data[, co2_indexed := co2 / co2[year == 2019] * 100, by = country_name]

group_avg_indexed <- check_data[, .(mean_index = mean(co2_indexed, na.rm = TRUE)), by = .(year, gruppe)]

ggplot(group_avg_indexed[year >= 2000 & year <= 2024], aes(x = year, y = mean_index, color = gruppe)) +
  geom_line(linewidth = 1.2) +
  geom_hline(yintercept = 100, linetype = "dotted", color = "grey60") +
  geom_vline(xintercept = 2022, linetype = "dashed", color = "grey40") +
  scale_x_continuous(breaks = seq(2000, 2024, by = 5)) +
  labs(title = "CO2-Emissionen, indexiert auf 2019 = 100",
       x = NULL, y = "Index (2019 = 100)") +
  theme_minimal()


# Corona hat natuerlich einen schwierigen einbruch verursacht. vielleicht wäre 
# es schlau nochmal nach monatlichen daten zu schauen um corona effekte besser 
# rauszufiltern. 
# auch 2008 schon ziemlich starker einbruch 
# globale finanzkrise -> vielleicht auhc weil vorallem
# hausbau und gebäude sektor betroffen und dieser co2 intensiv?!



