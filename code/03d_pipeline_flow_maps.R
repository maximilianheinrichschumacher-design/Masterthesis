################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 03d_pipeline_flow_maps.R
# Purpose: Maps of the main European gas pipelines, each drawn along its
#          whole route with width = annual flow and colour = Russian share
#          of the gas, on countries filled by the carbon intensity of their
#          electricity (Ember, annual), 2019 and 2021-2024.
#
# Input:  data/processed/gas_pair_flows_monthly.rds (01_gas_origin_flows.R)
#         SciGRID_gas IGGIELGN v1.1.2 (CC-BY 4.0): faint background network,
#           LNG terminals
# Output: output/figures/pipelines/pipeflow_<year>.pdf/.png
#         output/figures/pipelines/pipeflow_all_years.pdf
#         output/figures/pipelines/pipeflow_overview.pdf/.png
#
# Method:
#   - Each pipeline is a chain of legs. A leg is one border crossing (one
#     country pair) drawn along a simplified route (hand-set waypoints that
#     follow the real line). Width = gross annual flow in the pair's main
#     direction (not netted: transit enters and leaves a country at
#     different points); colour = Russian share of that flow. OPAL
#     (DE -> CZ) and Waidhaus (CZ -> DE) each take one direction.
#     Example: Yamal-Europe = Belarus -> Poland leg (BY-PL flow) + Poland ->
#     Germany leg (PL-DE flow).
#   - Several pipelines on the same border share the flow by capacity
#     (column `share`): Langeled / Vesterled, TurkStream / Blue Stream.
#   - Relabelled corridors (route adjustments in 01_...R) go back to the
#     physical border: TurkStream gas (Russia -> Bulgaria) to the
#     Turkiye-Bulgaria leg, TAP / Kipi gas (Azerbaijan -> Greece) to the
#     Turkiye-Greece leg.
#   - Legs with < 0.5 bcm flow in a year: thin dashed grey. Legs of
#     pipelines not yet built are not drawn (Baltic Pipe from 2022,
#     TurkStream from 2020, TAP from 2020).
#   - Latvia's Russian imports come from the Eurostat fallback (no pair
#     flows), so Pskov-Riga is not drawn.
#   - LNG: one square per terminal (see section 2).
#   - Routes inside a country (e.g. NEL, MEGAL) carry no border flow and
#     are not drawn as thick lines.
################################################################################

source("code/00_setup.R")
source("code/theme_thesis.R")
library(sf)
library(rnaturalearth)
library(patchwork)
source("code/map_helpers.R")

dir_pipes <- file.path(dir_figures, "pipelines")
dir.create(dir_pipes, showWarnings = FALSE)
sg_dir <- file.path(raw_dir, "98. Gas Pipelines", "SciGRID_gas_IGGIELGN_v1.1.2", "data")

map_years <- c(2019, 2021, 2022, 2023, 2024)
idle_bcm  <- 0.5
lng_min   <- 0.5   # LNG squares from 0.5 bcm per terminal and year
pair_key  <- function(a, b) ifelse(a < b, paste(a, b), paste(b, a))
fix_cc    <- function(x) dplyr::recode(x, EL = "GR", UK = "GB")


################################################################################
# 1. Pipeline legs: name, country pair, capacity share, route (lon lat; ...)
################################################################################

legs <- tibble::tribble(
  ~pipeline,            ~key,    ~share, ~from_year, ~route,
  # --- Russian supply routes -------------------------------------------------
  "Nord Stream",        "DE RU", 1,    2011, "28.05 60.55; 26.3 59.95; 23.2 59.45; 20.6 58.3; 19.4 57.0; 17.3 55.8; 15.4 55.05; 14.2 54.45; 13.65 54.14",
  "OPAL",               "CZ DE", 1,    2011, "13.65 54.14; 14.15 53.1; 14.35 52.1; 14.0 51.25; 13.55 50.6",
  "Yamal–Europe",       "BY PL", 1,    1999, "27.6 53.9; 25.6 53.25; 23.75 52.85; 22.25 52.98; 19.05 52.65",
  "Yamal–Europe",       "DE PL", 1,    1999, "19.05 52.65; 16.9 52.4; 14.6 52.45",
  "Brotherhood",        "RU UA", 1,    1967, "35.55 51.2; 33.5 50.75; 30.5 50.1; 27.5 49.5; 24.6 48.8; 22.6 48.6",
  "Brotherhood",        "SK UA", 1,    1967, "22.6 48.6; 22.1 48.55; 21.2 48.6; 19.5 48.5; 18.1 48.35; 17.25 48.5",
  "Brotherhood",        "AT SK", 1,    1967, "17.25 48.5; 17.05 48.4; 16.88 48.32",
  "Transgas (CZ)",      "CZ SK", 1,    1973, "17.25 48.5; 16.95 48.75; 16.6 49.2; 15.6 49.4; 14.3 49.6; 12.47 49.65",
  "Waidhaus",           "CZ DE", 1,    1973, "13.55 50.6; 13.35 50.1; 12.9 49.75; 12.47 49.65; 12.1 49.7",
  "UA–HU",              "HU UA", 1,    1975, "22.6 48.6; 22.55 48.2; 21.6 47.6; 19.95 47.3",
  "UA–PL",              "PL UA", 1,    1975, "24.0 49.85; 22.75 49.8; 22.0 50.05",
  "Trans-Balkan",       "RO UA", 1,    1986, "29.8 47.7; 28.9 46.5; 28.45 45.27",
  "Trans-Balkan",       "BG RO", 1,    1986, "28.45 45.27; 28.6 44.3; 28.2 43.8",
  "Trans-Balkan",       "BG TR", 1,    1986, "28.2 43.8; 27.6 43.2; 27.3 42.5; 27.1 42.05; 28.1 41.63",
  "TurkStream",         "RU TR", 0.5,  2020, "37.3 44.9; 35.0 44.1; 33.0 43.3; 30.0 42.3; 28.1 41.63",
  "Blue Stream",        "RU TR", 0.5,  2003, "38.15 44.45; 37.6 43.0; 36.9 41.9; 36.3 41.35",
  "Balkan Stream",      "BG RS", 1,    2021, "27.1 42.05; 26.0 42.8; 24.6 43.4; 23.0 43.8; 22.5 43.9",
  "Balkan Stream",      "HU RS", 1,    2021, "22.5 43.9; 21.6 44.5; 19.85 45.25; 19.95 46.17; 20.05 46.27",
  "Minsk–Vilnius",      "BY LT", 1,    1974, "27.6 53.9; 26.0 54.45; 25.3 54.7; 23.9 54.9",
  "Värska–Tallinn",     "EE RU", 1,    1972, "27.6 57.95; 26.7 58.4; 25.5 59.0; 24.75 59.4",
  "Imatra–Helsinki",    "FI RU", 1,    1974, "28.8 61.2; 27.6 60.85; 26.7 60.6; 25.0 60.3",
  # --- Norway ----------------------------------------------------------------
  "Europipe / Norpipe", "DE NO", 1,    1977, "5.5 59.3; 4.4 57.5; 5.0 55.5; 6.6 54.2; 7.3 53.65",
  "Norpipe (Emden)",    "NL NO", 1,    1977, "3.2 56.55; 4.6 55.2; 6.2 54.0; 7.2 53.35",
  "Zeepipe",            "BE NO", 1,    1993, "4.85 60.55; 3.6 58.6; 3.0 56.0; 2.9 53.5; 3.2 51.33",
  "Franpipe",           "FR NO", 1,    1998, "2.2 58.3; 1.9 56.0; 1.9 53.5; 2.25 51.05",
  "Langeled",           "GB NO", 0.65, 2006, "6.95 62.85; 4.5 61.0; 1.9 58.4; 1.2 56.0; 0.1 53.65",
  "Vesterled",          "GB NO", 0.35, 1978, "2.2 59.6; 0.5 58.6; -1.85 57.57",
  "Baltic Pipe",        "DK NO", 1,    2022, "3.2 56.9; 5.5 56.2; 8.15 55.65",
  "Baltic Pipe",        "DK PL", 1,    2022, "8.15 55.65; 9.7 55.4; 11.8 55.3; 12.4 55.15; 14.0 54.5; 15.1 54.1",
  # --- North Africa, Caspian ---------------------------------------------------
  "TransMed",           "DZ TN", 1,    1983, "7.6 35.6; 8.4 36.3; 10.0 36.6; 11.0 37.05",
  "TransMed",           "IT TN", 1,    1983, "11.0 37.05; 12.6 37.65; 14.0 38.0; 15.6 38.2",
  "Greenstream",        "IT LY", 1,    2004, "12.3 32.85; 13.4 35.0; 14.25 37.06",
  "Medgaz",             "DZ ES", 1,    2011, "-1.3 35.3; -1.8 36.0; -2.3 36.83",
  "Maghreb–Europe",     "ES MA", 1,    1996, "-5.8 35.75; -5.6 36.02; -5.3 37.0; -4.8 37.9",
  "TAP",                "GR TR", 1,    2020, "26.3 40.9; 25.4 41.1; 24.4 40.95; 22.9 40.65; 21.3 40.5; 20.95 40.45",
  "TAP",                "AL GR", 1,    2020, "20.95 40.45; 20.2 40.6; 19.55 40.7",
  "TAP",                "AL IT", 1,    2020, "19.55 40.7; 19.2 40.8; 18.35 40.27",
  # --- Intra-European transit ------------------------------------------------
  "TAG",                "AT IT", 1,    1974, "16.88 48.32; 16.2 47.8; 15.4 47.1; 14.3 46.6; 13.6 46.52; 13.2 46.2",
  "WAG / MEGAL",        "AT DE", 1,    1980, "12.47 49.65; 13.0 49.2; 13.78 48.55; 14.6 48.3; 15.7 48.3; 16.88 48.32",
  "HAG",                "AT HU", 1,    1996, "16.88 48.32; 17.25 47.9; 17.6 47.7",
  "Transitgas",         "CH IT", 1,    1974, "7.9 47.57; 8.0 47.2; 8.35 46.45; 8.45 46.0; 8.6 45.5",
  "Transitgas",         "CH DE", 1,    1974, "8.4 47.85; 7.9 47.57",
  "Transitgas",         "CH FR", 1,    1974, "6.9 47.65; 7.35 47.5; 7.9 47.57",
  "Zeebrugge–Eynatten", "BE DE", 1,    1990, "3.2 51.33; 4.5 50.95; 5.6 50.65; 6.1 50.68; 6.5 50.8",
  "NL–DE",              "DE NL", 1,    1970, "6.4 52.4; 6.9 51.95; 7.3 51.5",
  "NL–BE",              "BE NL", 1,    1970, "5.1 51.6; 4.6 51.25; 4.4 50.95",
  "BE–FR",              "BE FR", 1,    1970, "4.4 50.95; 3.95 50.35; 3.3 49.9; 2.8 49.6",
  "MEGAL (FR)",         "DE FR", 1,    1980, "8.4 49.5; 7.6 49.25; 7.2 49.12; 6.4 49.0",
  "Interconnector",     "BE GB", 1,    1998, "1.45 52.85; 2.4 52.0; 3.2 51.33",
  "BBL",                "GB NL", 1,    2006, "4.75 52.9; 3.0 52.9; 1.45 52.85",
  "UK–Ireland",         "GB IE", 1,    1993, "-3.4 55.3; -5.0 54.9; -6.2 53.65",
  "FR–ES",              "ES FR", 1,    1993, "-0.4 43.6; -1.0 43.05; -1.65 42.8",
  "SI–IT",              "IT SI", 1,    1974, "14.5 46.05; 13.6 45.95; 13.2 45.85",
  "BG–GR",              "BG GR", 1,    1996, "23.3 42.7; 23.35 41.4; 22.95 40.65"
)

# Legs on a border with several crossing points in opposite directions use
# one direction only (OPAL enters Czechia at Brandov, transit leaves at
# Waidhaus). All other legs show the larger of the two directions.
leg_dir <- c("OPAL" = "DE>CZ", "Waidhaus" = "CZ>DE")
legs <- legs |> mutate(dir = unname(leg_dir[pipeline]))

route_line <- function(txt) {
  m <- matrix(as.numeric(unlist(strsplit(trimws(unlist(strsplit(txt, ";"))), " +"))),
              ncol = 2, byrow = TRUE)
  st_linestring(m)
}
legs_sf <- legs |>
  mutate(leg_id = row_number(),
         geometry = st_sfc(lapply(route, route_line), crs = 4326)) |>
  st_as_sf() |>
  select(-route) |>
  st_transform(3035)

# Background: SciGRID network, faint
bbox_3035 <- st_bbox(c(xmin = map_xlim[1], xmax = map_xlim[2],
                       ymin = map_ylim[1], ymax = map_ylim[2]), crs = st_crs(3035))
network <- st_read(file.path(sg_dir, "IGGIELGN_PipeSegments.geojson"), quiet = TRUE) |>
  st_geometry() |> st_transform(3035) |> st_crop(bbox_3035)


################################################################################
# 2. Annual flows per country pair (net) and LNG
################################################################################

to_iso2 <- function(x) {
  countrycode::countrycode(x, "country.name", "iso2c", warn = FALSE,
                           custom_match = c("Republic of Türkiye" = "TR",
                                            "Moldova, Republic" = "MD",
                                            "Russian LNG" = "LNG_RU",
                                            "Liquefied Natural Gas" = "LNG"))
}

pair_flows <- readRDS(file.path(dir_processed, "gas_pair_flows_monthly.rds")) |>
  filter(year %in% map_years) |>
  mutate(from = to_iso2(exit), to = to_iso2(entry)) |>
  filter(!is.na(from), !is.na(to))

# Gross annual flow per direction (no netting: transit through a country
# enters and leaves at different points)
dir_flows <- pair_flows |>
  filter(!from %in% c("LNG", "LNG_RU"), !to %in% c("LNG", "LNG_RU")) |>
  mutate(from = case_when(from == "RU" & to == "BG" ~ "TR",    # TurkStream
                          from == "AZ" & to == "GR" ~ "TR",    # TAP / Kipi
                          TRUE ~ from)) |>
  group_by(year, from, to) |>
  summarise(bcm = sum(mcm) / 1000, ru_share = sum(ru_mcm) / sum(mcm), .groups = "drop") |>
  mutate(key = pair_key(from, to), dir = paste0(from, ">", to))
# Main direction per pair
pipe_pair <- dir_flows |>
  group_by(year, key) |>
  slice_max(bcm, n = 1, with_ties = FALSE) |>
  ungroup()

# Keys in the catalogue without any flow data (typo check)
missing_keys <- setdiff(legs$key, pipe_pair$key)
if (length(missing_keys)) message("Legs without flow data: ", paste(missing_keys, collapse = ", "))

# LNG per terminal --------------------------------------------------------------
# Volumes: each country's LNG inflow (pair_flows, incl. gap fills and the
# Russian LNG split) is spread over its terminals by each terminal's share
# of the IEA terminal flows that year. Colour = the country's Russian LNG
# share (Eurostat has no origin per terminal).
# Locations: SciGRID_gas terminal list, matched by name within the country
# (exact, then partial, then fuzzy). Terminals SciGRID does not have (built
# after 2021, FSRUs) are geocoded with OpenStreetMap Nominatim; results are
# cached in raw_dir so the script does not query again.
# Germany and Finland report their FSRUs only as "Not Elsewhere Specified":
# one square at a representative site (Wilhelmshaven, Inkoo).
path_gtf <- file.path(raw_dir, "02. Gas Imports", "Export_GTF_IEA_202608.xlsx")
nes_site <- c("Germany" = "Wilhelmshaven", "Finland" = "Inkoo")

lng_terminal_year <- readxl::read_excel(path_gtf, sheet = "GTF_data", col_types = "text") |>
  filter(Exit == "Liquefied Natural Gas") |>
  select(terminal = Borderpoint, country = Entry, matches("^[A-Z][a-z]{2}-[0-9]{2}$")) |>
  pivot_longer(-c(terminal, country), names_to = "month", values_to = "mcm") |>
  mutate(year = 2000 + as.integer(substr(month, 5, 6)),
         mcm = suppressWarnings(as.numeric(mcm))) |>
  filter(year %in% map_years) |>
  group_by(terminal, country, year) |>
  summarise(mcm = sum(mcm, na.rm = TRUE), .groups = "drop") |>
  mutate(terminal = ifelse(terminal == "Not Elsewhere Specified",
                           unname(nes_site[country]), terminal),
         iso2 = to_iso2(country)) |>
  filter(!is.na(terminal))

clean_name <- function(x) {
  x |> stringi::stri_trans_general("Latin-ASCII") |> tolower() |>
    gsub("\\(lng\\)|\\blng\\b|\\bfsru\\b|terminal", "", x = _) |>
    gsub(".* - ", "", x = _) |>            # "Krk - Omisalj" -> "omisalj"
    gsub("[^a-z ]", " ", x = _) |> stringr::str_squish()
}
sg_terminals <- read.csv2(file.path(sg_dir, "IGGIELGN_LNGs.csv"), stringsAsFactors = FALSE) |>
  transmute(iso2 = fix_cc(country_code), sg_name = clean_name(name),
            lat = as.numeric(lat), lon = as.numeric(long))
match_sg <- function(nm, cc) {
  cand <- sg_terminals |> filter(iso2 == cc)
  n <- clean_name(nm)
  hit <- cand |> filter(sg_name == n)
  if (!nrow(hit)) hit <- cand |> filter(stringr::str_detect(sg_name, stringr::fixed(n)) |
                                          stringr::str_detect(n, stringr::fixed(sg_name)) |
                                          stringr::word(sg_name, 1) == stringr::word(n, 1))
  if (!nrow(hit)) hit <- cand[agrepl(n, cand$sg_name, max.distance = 0.15), ]
  if (!nrow(hit)) return(c(lon = NA_real_, lat = NA_real_))
  c(lon = mean(hit$lon), lat = mean(hit$lat))   # e.g. Fos Cavaou + Fos Tonkin
}

geo_cache_path <- file.path(raw_dir, "98. Gas Pipelines", "lng_terminals_osm_geocoded.csv")
geo_cache <- if (file.exists(geo_cache_path)) read.csv(geo_cache_path, stringsAsFactors = FALSE) else
  data.frame(query = character(), lon = numeric(), lat = numeric(), osm_name = character())
# Nominatim search restricted to the terminal's country; `extra` adds e.g.
# featureType=settlement (towns only, no businesses with the same name)
geocode_osm <- function(q, cc, extra = "") {
  key <- paste(q, cc, extra, sep = "|")
  if (key %in% geo_cache$query) return(geo_cache[geo_cache$query == key, ][1, ])
  Sys.sleep(1.1)                                   # Nominatim usage policy: 1 request/s
  url <- paste0("https://nominatim.openstreetmap.org/search?format=json&limit=1",
                "&countrycodes=", tolower(cc), extra,
                "&q=", utils::URLencode(q, reserved = TRUE))
  res <- tryCatch(jsonlite::fromJSON(rawToChar(httr::GET(
    url, httr::user_agent("thesis-map-geocoder/1.0"))$content)), error = function(e) NULL)
  row <- if (is.null(res) || !length(res)) data.frame(query = key, lon = NA, lat = NA, osm_name = NA) else
    data.frame(query = key, lon = as.numeric(res$lon[1]), lat = as.numeric(res$lat[1]),
               osm_name = res$display_name[1])
  geo_cache <<- rbind(geo_cache, row)
  row
}
km_between <- function(lon1, lat1, lon2, lat2) {
  as.numeric(st_distance(st_sfc(st_point(c(lon1, lat1)), crs = 4326),
                         st_sfc(st_point(c(lon2, lat2)), crs = 4326))) / 1000
}

terminals <- lng_terminal_year |> distinct(terminal, country, iso2)
terminals <- bind_cols(terminals, t(mapply(match_sg, terminals$terminal, terminals$iso2))) |>
  mutate(loc_source = ifelse(is.na(lon), NA_character_, "SciGRID_gas (name)"))
for (i in which(is.na(terminals$lon))) {
  n  <- clean_name(terminals$terminal[i]); cc <- terminals$iso2[i]
  # 1. the LNG facility itself in OpenStreetMap ("Adriatic LNG")
  g <- geocode_osm(paste(n, "LNG"), cc); src <- "OpenStreetMap (facility)"
  # 2. the town the terminal is named after
  #    (city first: "settlement" can return the province of the same name)
  if (is.na(g$lon)) { g <- geocode_osm(n, cc, "&featureType=city"); src <- "OpenStreetMap (town)" }
  if (is.na(g$lon)) g <- geocode_osm(n, cc, "&featureType=settlement")
  if (is.na(g$lon)) next
  # 3. a SciGRID terminal within 60 km is the same site under another name
  #    (Livorno = OLT Toscana)
  sg <- sg_terminals |> filter(iso2 == cc) |>
    mutate(km = mapply(km_between, lon, lat, MoreArgs = list(g$lon, g$lat))) |>
    filter(km <= 60) |> slice_min(km, n = 1)
  if (nrow(sg) && src == "OpenStreetMap (town)") { g$lon <- sg$lon; g$lat <- sg$lat; src <- "SciGRID_gas (near town)" }
  terminals$lon[i] <- g$lon; terminals$lat[i] <- g$lat; terminals$loc_source[i] <- src
}
write.csv(geo_cache, geo_cache_path, row.names = FALSE)
if (any(is.na(terminals$lon))) message("LNG terminals without location (left off the map): ",
                                       paste(terminals$terminal[is.na(terminals$lon)], collapse = ", "))
print(count(terminals, loc_source))
write.csv(terminals, file.path(dir_pipes, "lng_terminal_locations.csv"), row.names = FALSE)

lng_country <- pair_flows |>
  filter(from %in% c("LNG", "LNG_RU")) |>
  group_by(year, iso2 = to) |>
  summarise(bcm_ctry = sum(mcm) / 1000, ru_share = sum(ru_mcm) / sum(mcm), .groups = "drop")

lng_flows <- lng_terminal_year |>
  group_by(iso2) |>
  mutate(total_all = ave(mcm, terminal, FUN = sum)) |>       # fallback weight
  group_by(iso2, year) |>
  mutate(w = if (sum(mcm) > 0) mcm / sum(mcm) else as.numeric(total_all == max(total_all)) /
           sum(total_all == max(total_all))) |>
  ungroup() |>
  inner_join(lng_country, by = c("iso2", "year")) |>
  mutate(bcm = bcm_ctry * w) |>
  filter(bcm >= lng_min) |>
  inner_join(terminals |> select(terminal, iso2, lon, lat), by = c("terminal", "iso2")) |>
  filter(!is.na(lon))
lng_xy <- st_as_sf(lng_flows, coords = c("lon", "lat"), crs = 4326) |> st_transform(3035)
lng_flows <- cbind(st_drop_geometry(lng_xy), st_coordinates(lng_xy))

# Pipeline names: placed at the middle of the named leg, shown if it carries
# at least 5 bcm that year
name_at <- tibble::tribble(
  ~pipeline,            ~key,    ~nudge_x, ~nudge_y,
  "Nord Stream",        "DE RU",  0,     90e3,
  "Yamal–Europe",       "BY PL",  0,     80e3,
  "Brotherhood",        "RU UA",  0,     90e3,
  "TurkStream",         "RU TR",  0,    -80e3,
  "Blue Stream",        "RU TR",  110e3,  0,
  "Trans-Balkan",       "RO UA", -140e3,  0,
  "TAG",                "AT IT",  80e3,  -50e3,
  "Europipe / Norpipe", "DE NO",  170e3,  0,
  "Langeled",           "GB NO", -90e3,   0,
  "Zeepipe",            "BE NO",  30e3, -170e3,
  "Franpipe",           "FR NO", -100e3, -60e3,
  "TransMed",           "IT TN",  0,    -60e3,
  "TAP",                "GR TR",  0,    -60e3,
  "Baltic Pipe",        "DK PL",  0,     60e3,
  "OPAL",               "CZ DE", -110e3,  0
)
leg_mid <- legs_sf |>
  inner_join(name_at, by = c("pipeline", "key")) |>
  mutate(geometry = st_line_sample(geometry, sample = 0.5) |> st_cast("POINT"))
leg_mid <- cbind(st_drop_geometry(leg_mid), st_coordinates(leg_mid)) |>
  mutate(X = X + nudge_x, Y = Y + nudge_y)


################################################################################
# 3. Maps
################################################################################

ru_cols  <- c("#7f8fa0", "#b9c1c9", "#e2a874", "#c8742c", "#7a3f12")
# Country fill: carbon intensity of electricity generation (Ember lifecycle,
# gCO2e/kWh), annual, weighted by monthly generation. Purple so it does not
# clash with the grey-brown Russian-share scale of the pipelines.
ci_cols   <- c("#f6f3f8", "#e3dbea", "#cbbcdb", "#ad99c6", "#8d77ad", "#6c5891", "#4d3d6f")
ci_breaks <- c(100, 200, 300, 400, 500, 700)
ci_year <- readRDS(file.path(dir_processed, "final_panel.rds")) |>
  filter(year %in% map_years, !is.na(ci_gen)) |>
  group_by(iso_3_code, year) |>
  summarise(ci = weighted.mean(ci_gen, generation_t_wh_total_generation, na.rm = TRUE),
            .groups = "drop")
idle_col <- "#c9c9c9"
max_bcm  <- 100

legs_for_year <- function(yr) {
  fixed <- legs_sf |> filter(!is.na(dir), from_year <= yr) |>
    left_join(dir_flows |> filter(year == yr) |> select(dir, bcm, ru_share), by = "dir")
  main  <- legs_sf |> filter(is.na(dir), from_year <= yr) |>
    left_join(pipe_pair |> filter(year == yr) |> select(key, bcm, ru_share), by = "key")
  bind_rows(fixed, main) |>
    mutate(bcm_leg = pmax(bcm, 0) * share,
           active  = !is.na(bcm_leg) & bcm_leg >= idle_bcm)
}

pipeflow_map <- function(yr, compact = FALSE) {
  l   <- legs_for_year(yr)
  lng <- lng_flows |> filter(year == yr)
  nm  <- leg_mid |>
    inner_join(st_drop_geometry(l) |> filter(active, bcm_leg >= 5) |>
                 select(pipeline, key), by = c("pipeline", "key"))
  total_ru <- pair_flows |>
    filter(year == yr, from %in% c("RU", "BY", "LNG_RU")) |>
    summarise(bcm = sum(mcm) / 1000) |> pull(bcm)
  sc <- if (compact) 0.6 else 1
  ctry <- europe |> left_join(ci_year |> filter(year == yr), by = "iso_3_code")

  ggplot() +
    geom_sf(data = ctry, aes(fill = ci), colour = "#ffffff", linewidth = 0.25) +
    geom_sf(data = network, colour = "#a9a6ad", linewidth = 0.1 * sc, alpha = 0.35) +
    geom_sf(data = l |> filter(!active), colour = idle_col,
            linewidth = 0.35 * sc, linetype = "22") +
    # widest first, so thinner pipelines stay visible where routes meet
    geom_sf(data = l |> filter(active) |> arrange(desc(bcm_leg)),
            aes(colour = ru_share, linewidth = pmin(bcm_leg, max_bcm)),
            lineend = "round", linejoin = "round") +
    geom_point(data = lng, aes(X, Y, size = bcm), shape = 15, colour = "white") +
    geom_point(data = lng, aes(X, Y, colour = ru_share, size = bcm * 0.7), shape = 15) +
    geom_label(data = nm, aes(X, Y, label = pipeline), size = 2.6 * sc,
               family = th_font, colour = th_col$ink, fontface = "italic",
               fill = scales::alpha("#f7f7f5", 0.8), linewidth = 0,
               label.padding = unit(0.06, "lines")) +
    scale_colour_gradientn(colours = ru_cols, limits = c(0, 1), labels = scales::percent,
                           name = "Russian share\nof the gas",
                           guide = guide_colourbar(barheight = unit(30, "mm"),
                                                   barwidth = unit(3, "mm"), order = 1)) +
    scale_fill_stepsn(colours = ci_cols, breaks = ci_breaks, limits = c(0, 1000),
                      na.value = "#ecebe8", name = "Carbon intensity\nof electricity\ngCO\u2082e/kWh",
                      guide = guide_coloursteps(barheight = unit(30, "mm"), barwidth = unit(3, "mm"),
                                                even.steps = TRUE, order = 4)) +
    scale_linewidth_continuous(range = c(0.4, 9) * sc, limits = c(0, max_bcm),
                               breaks = c(5, 20, 50), name = "Pipeline flow\nbcm per year",
                               guide = guide_legend(order = 2)) +
    scale_size_area(max_size = 7 * sc, limits = c(0, 25), breaks = c(5, 15),
                    name = "LNG imports\nbcm per year",
                    guide = guide_legend(order = 3,
                                         override.aes = list(colour = "#7f8fa0", shape = 15))) +
    coord_sf(xlim = map_xlim, ylim = map_ylim, expand = FALSE, datum = NA, crs = 3035) +
    labs(title = if (compact) as.character(yr) else
           sprintf("Gas flows and carbon intensity of electricity, %d", yr),
         subtitle = if (compact) sprintf("Russian gas into the region: %.0f bcm", total_ru) else
           sprintf(paste0("Pipelines: width = annual flow, colour = Russian share. Countries: carbon intensity. ",
                          "Russian gas into the region (pipelines + LNG): %.0f bcm"), total_ru),
         x = NULL, y = NULL,
         caption = if (compact) NULL else stringr::str_wrap(paste(
           "Each pipeline is drawn along a simplified route; every border crossing carries the annual flow",
           "in the main direction between the two countries (several pipelines on one border share it by capacity).",
           "Dashed grey: < 0.5 bcm that year. Russian shares trace transit through the whole network",
           "(01_gas_origin_flows.R). Squares: LNG imports per terminal (country total split by IEA terminal flows; colour = country's Russian LNG share). Faint lines: full network.",
           "Countries: annual carbon intensity of electricity generation (Ember, lifecycle), weighted by monthly generation; grey = outside the panel.",
           "Sources: IEA Gas Trade Flows, ENTSOG, Eurostat, Ember; network: SciGRID_gas IGGIELGN (CC-BY 4.0)."), 200)) +
    theme_thesis_map() +
    theme(legend.position = if (compact) "none" else "right")
}

pages <- list()
for (yr in map_years) {
  p <- pipeflow_map(yr)
  save_thesis(p, sprintf("pipeflow_%d", yr), width = 10, height = 8, dir = dir_pipes)
  pages[[as.character(yr)]] <- p
}
grDevices::cairo_pdf(file.path(dir_pipes, "pipeflow_all_years.pdf"), width = 10, height = 8,
                     onefile = TRUE, family = th_font)
for (p in pages) print(p)
grDevices::dev.off()

legend_only <- cowplot::get_legend(pipeflow_map(2019) + theme(legend.position = "right") +
                                   guides(fill = guide_coloursteps(barheight = unit(30, "mm"), barwidth = unit(3, "mm"),
                                                                   even.steps = TRUE, order = 4, ncol = 1)) +
                                   theme(legend.box = "horizontal"))
overview <- wrap_plots(c(lapply(map_years, pipeflow_map, compact = TRUE),
                         list(wrap_elements(legend_only))), ncol = 3) +
  plot_annotation(
    title = "Gas flows and carbon intensity of electricity, 2019–2024",
    subtitle = "Pipelines: width = annual flow, colour = Russian share; squares = LNG imports; countries: carbon intensity of electricity (gCO₂e/kWh)",
    caption = "Sources: IEA Gas Trade Flows, ENTSOG, Eurostat, Ember; network: SciGRID_gas IGGIELGN (CC-BY 4.0).",
    theme = theme_thesis_map())
save_thesis(overview, "pipeflow_overview", width = 15, height = 10.5, dir = dir_pipes)

cat("Pipeline flow maps written to", dir_pipes, "\n")
