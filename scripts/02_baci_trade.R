########################################
# Hier die Handelsdaten betrachten und schauen was die so beinhaltne
# erstmal fuer das Jahr 2019 da sie grundsätzlich gleich aufgebaut sind.
#List of Variables:
#  t: year
#i: exporter
#j: importer
#k: product Products in Harmonized System 6-digit nomenclature.
#v: value - Values in thousand USD
#q: quantity -quantities in metric tons.
##################################################
library(data.table)

data_dir <- "C:/Masterarbeit_Daten/Trade/BACI/BACI_HS92_V202601" 

baci_2019 <- fread(file.path(data_dir, "BACI_HS92_Y2019_V202601.csv"))

head(baci_2019)
str(baci_2019)
dim(baci_2019)

# Problem bei manchen codes verschwindet die 0 am anfang -> wird später schwierig 
# zu mergen mit produkt codes, daher im folgenden korrigierne.

baci_2019[, k := sprintf("%06d", k)]

#weiter zum mergen sollten die countryt codes einheitlich sein


country_codes <- fread(file.path(data_dir, "country_codes_V202601.csv"))

head(country_codes)
str(country_codes)


#Produkte anschauen, da wir ja auch die produkte mit exiobiase vereinheitlichen muessen.

uniqueN(baci_2019$k)


product_codes <- fread(file.path(data_dir, "product_codes_HS92_V202601.csv"))
head(product_codes)
str(product_codes)


#funktione schreiben um einfach alle baci jahres daten zu laden und zusammenzufuehren.
load_baci_year <- function(year) {
  file <- file.path(data_dir, paste0("BACI_HS92_Y", year, "_V202601.csv"))
  dt <- fread(file)
  dt[, k := sprintf("%06d", k)]
  return(dt)
}

years <- 1995:2024

baci_list <- lapply(years, load_baci_year)
baci_full <- rbindlist(baci_list)

nrow(baci_full)
uniqueN(baci_full$t)   # sollte 9 sein

# Zusätzliche, deskriptive Analyse: wie verschieben sich einzelne
# HS6-Produkte über die Zeit? (nicht für den Index selbst, sondern zur Illustration)
produkt_shift <- baci_2019[, .(value = sum(v)), by = .(iso3c = i, year = t, k)]
produkt_shift[, share := value / sum(value), by = .(iso3c, year)]


# z.B. für ein Land: welche einzelnen Produkte haben sich am stärksten verschoben?
produkt_shift[iso3c == "XXX"][order(year)]



rus_code <- country_codes[grepl("Russia", country_name, ignore.case = TRUE)]$country_code

dt_test <- fread(file.path(data_dir, "BACI_HS92_Y2019_V202601.csv"))
dt_test[, k := sprintf("%06d", k)]

exposure_2019 <- dt_test[j == rus_code, .(imports_from_rus = sum(v)), by = .(i, t)]
sector_2019   <- dt_test[, .(v = sum(v)), by = .(i, t, k)]

nrow(dt_test)         # ~11 Mio, wie vorher
nrow(exposure_2019)   # deutlich kleiner
nrow(sector_2019)     # ebenfalls deutlich kleiner, aber alle Länder x Produkte enthalten

rm(dt_test); gc()

