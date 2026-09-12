
#################################################################
#Folgendes Script soll einen Intensitätsfaktor 
# berechnen also CO2/Output=Intensität 
# zunächst Laden wir die Output 
#okay x ist eine Datei die darstellt wie viel ein Land von einem bestimmten Produkt 
# produziert Wert der Produktion (in Mio. EUR)
#Exobiase fuer das Jahr 2019
#################################################################

install.packages("data.table")
library(data.table)

x_output <- fread("C:/Masterarbeit_Daten/Sektorco2/x.txt")

head(x_output)
# Drei Spalten: Region, Sector und Indout
str(x_output)
nrow(x_output)        
length(unique(x_output$region))
#49 Regionen 44 Länder plus 5 Weltregionen
length(unique(x_output$sector)) 
#200 verschieden Produktsektoren wie bspw. "Paddy rice" oder "Wheat"




#######################################################################
# Jetzt betrachten wir die tatsächlichen Air Emissions aus der F Datei fuer
# 2019
#######################################################################

# CO2-Emissionen je Land-Sektor (air_emissions/F.txt)
# Achtung: andere Struktur als x.txt - zwei Header-Zeilen (Region, Sektor),
# erst ab Zeile 4 beginnen die eigentlichen Werte
# das ding ist die f text emissions datei hat alle moeglichen verschiedenen umwelt emissionen
# zunächst muessen wir also nach den relevanten hier c02 filtern.


header <- readLines("C:/Masterarbeit_Daten/Sektorco2/air_emissions/F.txt", n = 3)
region_row <- strsplit(header[1], "\t")[[1]][-1]
sector_row <- strsplit(header[2], "\t")[[1]][-1]
col_names <- c("stressor", paste(region_row, sector_row, sep = "_"))
F_emissions <- fread("C:/Masterarbeit_Daten/Sektorco2/air_emissions/F.txt",
                     skip = 3, header = FALSE, sep = "\t",
                     col.names = col_names)

F_emissions[stressor %like% "CO2", stressor]

co2_rows <- c("CO2 - combustion - air",
              "CO2 - non combustion - Cement production - air",
              "CO2 - non combustion - Lime production - air",
              "CO2 - waste - fossil - air")
#stressor steht hier fuer die verschiedenen emission
#wie durchsuchen also die emissionsarten nach allen was irgendwie co2 hat

co2_only <- F_emissions[stressor %in% co2_rows]
co2_total <- co2_only[, lapply(.SD, sum), .SDcols = -"stressor"]

#dann formatieren wir das ins long format um

co2_long <- data.table(
  region = region_row,
  sector = sector_row,
  co2    = as.numeric(co2_total[1, ])
)

##################################################################################
#jetzt haben wir also einen datensatz mit dem ganzen output der länder aus verschiedenen 
#Produkten und ein mit der co2 produktion der länder und der produkte. 
# jetzt beides einmal mergen. 
############################################################################

intensity <- merge(co2_long, x_output, by = c("region", "sector"))
#jetzt die tatsächliche co2 intensität ausrechnen. 
intensity[, co2_intensity := co2 / indout]
#es gibt manche situation in denen die werte nicht teilbar sind.
# sodass wir NaN ergebnisse bekommen die im folgenden dann ueberschrieben werden.

sum(is.nan(intensity$co2_intensity))       # 0/0 - Fälle

sum(is.infinite(intensity$co2_intensity))  # positives CO2 / 0 Output
#okay hier wäre es verinfachend wuerden wir annehmen das hier die intensität auch gleich null wäre
#damit wir keien Infs haben bei der INtensität die unsere Ergebnsiss sprengen koennten 
#schreiben wir den inf ein average effekt zu 

sector_avg <- intensity[is.finite(co2_intensity), 
                        .(avg_intensity = mean(co2_intensity)), by = sector]

intensity <- merge(intensity, sector_avg, by = "sector", all.x = TRUE)

intensity[is.nan(co2_intensity), co2_intensity := 0]
intensity[is.infinite(co2_intensity), co2_intensity := avg_intensity]

#############################################################
#letzter schritt die intensitäts co2 speichern
############################################################

saveRDS(intensity[, .(region, sector, co2_intensity)], 
        "C:/Masterarbeit_Daten/Aufbereitet/exio_2019_composition_weights.rds")

uniqueN(intensity$sector)





