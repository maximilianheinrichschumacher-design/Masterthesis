################################################################################
# Master's thesis: Russian gas exposure and carbon intensity of electricity
# Script: 03c_pipeline_maps.R
# Purpose: Maps of the European gas pipeline network, each pipeline coloured
#          by the Russian share of the gas it carried, 2019 and 2021-2024.
#
# Input:  data/processed/gas_pair_flows_monthly.rds (01_gas_origin_flows.R):
#           flows per country pair and month (IEA Gas Trade Flows, ENTSOG
#           gap fill, route adjustments) with their Russian content
#         data/processed/gas_origin_flows_monthly.rds: Russian share of each
#           country's imports
#         SciGRID_gas IGGIELGN v1.1.2 (Zenodo 10.5281/zenodo.4767098,
#           CC-BY 4.0), raw_dir "98. Gas Pipelines": routes, LNG terminals
# Output: output/figures/pipelines/pipelines_<year>.pdf/.png   one per year
#         output/figures/pipelines/pipelines_all_years.pdf     all years
#         output/figures/pipelines/pipelines_overview.pdf/.png all years, grid
#
# Method:
#   - Cross-border pipelines (SciGRID segments whose two ends lie in two
#     countries): colour = Russian share of the net annual flow between the
#     two countries, width = that flow in bcm. Several pipelines between
#     the same two countries share the flow by capacity. Pipelines without
#     flow in that year (< 0.5 bcm) are thin and grey.
#   - Offshore segments (SciGRID "XX"): Baltic Sea = Nord Stream (Russia ->
#     Germany), Black Sea = Blue Stream / TurkStream (Russia -> Turkiye);
#     other offshore lines (Norway, North Africa, UK interconnectors) thin.
#   - Flows assigned to the physical border: TurkStream gas (Russia ->
#     Bulgaria after the route adjustment) to the TR-BG pipelines; TAP / Kipi
#     (Azerbaijan -> Greece) to the TR-GR pipelines.
#   - Pipelines built after the SciGRID release (Baltic Pipe 2022,
#     TurkStream offshore) are added as simplified lines.
#   - Domestic pipelines: thin, colour = Russian share of the country's
#     imports that year (pipelines and LNG; transit traced through the
#     network). Russia and Belarus = 1.
#   - LNG: square at the main terminal, size = bcm per year, colour =
#     Russian share of LNG imports.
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
idle_bcm  <- 0.5    # below this, a cross-border pipeline counts as idle
lng_min   <- 1      # LNG squares from 1 bcm per year


################################################################################
# 1. Pipeline network (SciGRID_gas)
################################################################################

param_num <- function(x, key) as.numeric(stringr::str_match(x, paste0('"', key, '": ([0-9.]+)'))[, 2])
pair_key  <- function(a, b) ifelse(a < b, paste(a, b), paste(b, a))
fix_cc    <- function(x) dplyr::recode(x, EL = "GR", UK = "GB")

bbox_3035 <- st_bbox(c(xmin = map_xlim[1], xmax = map_xlim[2],
                       ymin = map_ylim[1], ymax = map_ylim[2]), crs = st_crs(3035))

pipes_raw <- st_read(file.path(sg_dir, "IGGIELGN_PipeSegments.geojson"), quiet = TRUE)
cc <- stringr::str_match_all(as.character(pipes_raw$country_code), "[A-Z]{2}")
mid <- suppressWarnings(st_coordinates(st_centroid(st_geometry(pipes_raw))))

pipes <- pipes_raw |>
  transmute(diameter = param_num(param, "diameter_mm"),
            cap      = param_num(param, "max_cap_M_m3_per_d"),
            a = fix_cc(vapply(cc, \(m) m[1, 1], "")),
            b = fix_cc(vapply(cc, \(m) m[nrow(m), 1], "")),
            lon = mid[, 1], lat = mid[, 2]) |>
  mutate(
    type = case_when(a == b ~ "domestic", TRUE ~ "cross"),
    key  = ifelse(type == "cross", pair_key(a, b), NA_character_),
    # offshore corridors by location; Nord Stream also appears as DE-FI
    key  = case_when(
      key == "DE FI" ~ "DE RU",
      type == "cross" & (a == "XX" | b == "XX") & lon > 12 & lon < 31 & lat > 54 & lat < 61 ~ "DE RU",
      type == "cross" & (a == "XX" | b == "XX") & lon > 27.5 & lon < 42 & lat > 40.5 & lat < 46 ~ "RU TR",
      TRUE ~ key),
    type = ifelse(type == "cross" & grepl("XX", key), "offshore", type),
    home = ifelse(type == "domestic", a, NA_character_),
    weight = coalesce(cap, (diameter / 1000)^2 * 50, 10)
  ) |>
  st_transform(3035) |>
  st_crop(bbox_3035)

# Pipelines newer than SciGRID (simplified routes, lon/lat)
line_sf <- function(coords, key) {
  st_sf(key = key, geometry = st_sfc(st_linestring(matrix(coords, ncol = 2, byrow = TRUE)), crs = 4326))
}
added <- rbind(
  line_sf(c(3.0, 57.0, 8.2, 55.6), "DK NO"),                        # Baltic Pipe (North Sea)
  line_sf(c(8.2, 55.6, 11.0, 55.3, 12.3, 55.2, 14.95, 54.1), "DK PL"), # Baltic Pipe (DK, Baltic)
  line_sf(c(37.3, 44.9, 33.0, 43.3, 28.1, 41.63), "RU TR"),         # TurkStream offshore
  line_sf(c(28.1, 41.63, 27.6, 41.9, 27.01, 42.18), "BG TR")        # TurkStream onshore to BG
) |>
  st_transform(3035) |>
  mutate(type = "cross", home = NA_character_, weight = 50, diameter = 800, a = NA, b = NA,
         cap = NA, lon = NA, lat = NA, added = TRUE)
pipes <- bind_rows(pipes |> mutate(added = FALSE), added)


################################################################################
# 2. Annual flows: per country pair (netted) and per country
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

# Physical border of relabelled corridors (route adjustments in 01_...R)
pipe_pair <- pair_flows |>
  filter(!from %in% c("LNG", "LNG_RU"), !to %in% c("LNG", "LNG_RU")) |>
  mutate(from = case_when(from == "RU" & to == "BG" ~ "TR",    # TurkStream
                          from == "AZ" & to == "GR" ~ "TR",    # TAP / Kipi
                          TRUE ~ from)) |>
  group_by(year, from, to) |>
  summarise(mcm = sum(mcm), ru_mcm = sum(ru_mcm), .groups = "drop") |>
  mutate(key = pair_key(from, to)) |>
  group_by(year, key) |>
  arrange(desc(mcm), .by_group = TRUE) |>
  summarise(from = first(from),
            bcm = (first(mcm) - sum(mcm[-1])) / 1000,
            ru_share = first(ru_mcm) / first(mcm), .groups = "drop")

# Russian share of each country's imports (pipelines + LNG), per year
ctry_share <- readRDS(file.path(dir_processed, "gas_origin_flows_monthly.rds")) |>
  filter(year(date) %in% map_years, !is.na(iso3), import_mcm > 0) |>
  group_by(year = year(date), iso3) |>
  summarise(ru_share = sum(ru_share_imports_flow * import_mcm, na.rm = TRUE) /
              sum(import_mcm), .groups = "drop") |>
  mutate(home = countrycode::countrycode(iso3, "iso3c", "iso2c", warn = FALSE)) |>
  select(year, home, ru_share) |>
  bind_rows(expand_grid(year = map_years, home = c("RU", "BY"), ru_share = 1))

# LNG per country and year, at the main terminal
lng_sg <- read.csv2(file.path(sg_dir, "IGGIELGN_LNGs.csv"), stringsAsFactors = FALSE) |>
  transmute(iso2 = fix_cc(country_code), terminal = name, lat = as.numeric(lat), lon = as.numeric(long),
            cap = suppressWarnings(as.numeric(stringr::str_match(
              param, "'max_cap_store2pipe_M_m3_per_d': ([0-9.]+)")[, 2]))) |>
  group_by(iso2) |>
  slice_max(coalesce(cap, 0), n = 1, with_ties = FALSE) |>
  ungroup() |>
  select(iso2, terminal, lon, lat)
lng_manual <- tibble::tribble(          # terminals newer than SciGRID
  ~iso2, ~terminal,              ~lon,  ~lat,
  "DE",  "Wilhelmshaven",         8.15, 53.57,
  "HR",  "Krk",                  14.58, 45.23,
  "TR",  "Marmara Ereglisi",     27.95, 40.97,
  "FI",  "Inkoo",                24.00, 60.05,
  "EE",  "Paldiski",             24.05, 59.35
)
lng_points <- bind_rows(lng_manual, lng_sg |> filter(!iso2 %in% lng_manual$iso2))

lng_flows <- pair_flows |>
  filter(from %in% c("LNG", "LNG_RU")) |>
  group_by(year, iso2 = to) |>
  summarise(bcm = sum(mcm) / 1000, ru_share = sum(ru_mcm) / sum(mcm), .groups = "drop") |>
  filter(bcm >= lng_min) |>
  inner_join(lng_points, by = "iso2")
lng_xy <- st_as_sf(lng_flows, coords = c("lon", "lat"), crs = 4326) |> st_transform(3035)
lng_flows <- cbind(st_drop_geometry(lng_xy), st_coordinates(lng_xy))

# Corridor names, shown when the corridor carries flow that year
corridors <- tibble::tribble(
  ~label,                 ~lon,  ~lat,  ~key,    ~dir_from,
  "Nord Stream",          17.3,  56.1,  "DE RU", "RU",
  "Yamal–Europe",         25.6,  53.6,  "BY PL", "BY",
  "Transgas\n(Ukraine)",  24.3,  47.6,  "SK UA", "UA",
  "Trans-Balkan",         30.2,  45.6,  "RO UA", "UA",
  "TurkStream",           31.4,  42.0,  "RU TR", "RU",
  "Baltic Pipe",          11.0,  56.2,  "DK PL", "DK",
  "TAP",                  18.6,  39.6,  "AL IT", "AL"
)
corr_xy <- st_as_sf(corridors, coords = c("lon", "lat"), crs = 4326) |> st_transform(3035)
corridors <- cbind(st_drop_geometry(corr_xy), st_coordinates(corr_xy))


################################################################################
# 3. Maps
################################################################################

ru_cols <- c("#7f8fa0", "#b9c1c9", "#e2a874", "#c8742c", "#7a3f12")  # 0 -> 1 Russian
idle_col <- "#d3d3d3"

panel_iso2 <- readRDS(file.path(dir_processed, "final_panel.rds")) |>
  distinct(iso_3_code) |>
  mutate(iso2 = countrycode::countrycode(iso_3_code, "iso3c", "iso2c", warn = FALSE)) |>
  pull(iso2)

pipes_for_year <- function(yr) {
  cross <- pipes |>
    filter(type %in% c("cross", "offshore")) |>
    # added lines only from the year the pipeline existed (Baltic Pipe Oct
    # 2022, TurkStream Jan 2020): not drawn at all before, and they take no
    # share of the flow before
    filter(!(added & key %in% c("DK NO", "DK PL") & yr < 2022),
           !(added & key %in% c("RU TR", "BG TR") & yr < 2020)) |>
    left_join(pipe_pair |> filter(year == yr) |> select(key, from, bcm, ru_share), by = "key") |>
    group_by(key) |>
    mutate(bcm_seg = bcm * weight / sum(weight)) |>
    ungroup() |>
    mutate(active = !is.na(bcm) & bcm >= idle_bcm)
  # Offshore lines that cannot be tied to one country pair (Norwegian
  # pipelines, UK interconnectors, North Africa): thin and non-Russian
  # (Nord Stream, Blue Stream and TurkStream are keyed above). "XX" segments
  # whose other end lies outside the panel (inland Russia etc.) stay grey.
  offshore <- cross |>
    filter(grepl("XX", key)) |>
    mutate(home = ifelse(a == "XX", b, a),
           ru_share = ifelse(home %in% panel_iso2, 0, NA))
  cross <- cross |> filter(!grepl("XX", key))
  # Domestic network: coloured for panel countries, grey outside the panel
  # (Russia, Belarus, Ukraine, Moldova, ...: their whole grid would dominate)
  domestic <- pipes |>
    filter(type == "domestic") |>
    left_join(ctry_share |> filter(year == yr), by = "home") |>
    mutate(ru_share = ifelse(home %in% panel_iso2, ru_share, NA))
  list(cross = cross, offshore = offshore, domestic = domestic)
}

pipeline_map <- function(yr, compact = FALSE) {
  p  <- pipes_for_year(yr)
  l  <- lng_flows |> filter(year == yr)
  # Russian corridors are named only while they carry mostly Russian gas
  # (and only in their original direction: no label for reverse flows)
  on <- p$cross |> st_drop_geometry() |> filter(active) |> distinct(key, ru_share, from)
  cl <- corridors |> inner_join(on, by = "key") |>
    filter(from == dir_from, key %in% c("DK PL", "AL IT") | ru_share >= 0.5) |>
    mutate(label = ifelse(key == "RU TR" & yr < 2020, "Blue Stream",
                          ifelse(key == "RU TR", "TurkStream /\nBlue Stream", label)))
  total_ru <- pair_flows |>
    filter(year == yr, from %in% c("RU", "BY", "LNG_RU")) |>
    summarise(bcm = sum(mcm) / 1000) |> pull(bcm)
  sc <- if (compact) 0.65 else 1

  ggplot() +
    geom_sf(data = europe, fill = "#f7f7f5", colour = "#c9c9c4", linewidth = 0.25) +
    # domestic network, coloured by the country's Russian import share
    geom_sf(data = p$domestic |> filter(!is.na(ru_share)),
            aes(colour = ru_share), linewidth = 0.18 * sc, alpha = 0.75) +
    geom_sf(data = p$domestic |> filter(is.na(ru_share)),
            colour = idle_col, linewidth = 0.15 * sc) +
    geom_sf(data = p$offshore |> filter(!is.na(ru_share)), aes(colour = ru_share),
            linewidth = 0.4 * sc) +
    geom_sf(data = p$offshore |> filter(is.na(ru_share)), colour = idle_col,
            linewidth = 0.15 * sc) +
    # cross-border and offshore pipelines without flow this year
    geom_sf(data = p$cross |> filter(!active), colour = idle_col,
            linewidth = 0.35 * sc, linetype = "22") +
    # cross-border and offshore pipelines with flow: width = bcm
    geom_sf(data = p$cross |> filter(active) |> arrange(bcm_seg),
            aes(colour = ru_share, linewidth = pmin(bcm_seg, 60)), lineend = "butt") +
    geom_point(data = l, aes(X, Y, fill = ru_share, size = bcm),
               shape = 22, colour = "white", stroke = 0.4) +
    geom_text(data = cl, aes(X, Y, label = label), size = 2.7 * sc,
              family = th_font, colour = th_col$ink, lineheight = 0.9, fontface = "italic") +
    scale_colour_gradientn(colours = ru_cols, limits = c(0, 1), labels = scales::percent,
                           name = "Russian share\nof the gas", aesthetics = c("colour", "fill"),
                           guide = guide_colourbar(barheight = unit(30, "mm"),
                                                   barwidth = unit(3, "mm"), order = 1)) +
    scale_linewidth_continuous(range = c(0.45, 4.5) * sc, limits = c(0, 60),
                               breaks = c(5, 20, 50), name = "Cross-border flow\nbcm per year",
                               guide = guide_legend(order = 2)) +
    scale_size_area(max_size = 7 * sc, limits = c(0, 25), breaks = c(5, 15),
                    name = "LNG imports\nbcm per year",
                    guide = guide_legend(order = 3,
                                         override.aes = list(fill = "#7f8fa0", shape = 22))) +
    coord_sf(xlim = map_xlim, ylim = map_ylim, expand = FALSE, datum = NA, crs = 3035) +
    labs(title = if (compact) as.character(yr) else
           sprintf("Russian gas in the European pipeline network, %d", yr),
         subtitle = if (compact) sprintf("Russian gas into the region: %.0f bcm", total_ru) else
           sprintf(paste0("Cross-border pipelines: colour = Russian share of the gas, width = annual flow. ",
                          "Russian gas into the region (pipelines + LNG): %.0f bcm"), total_ru),
         x = NULL, y = NULL,
         caption = if (compact) NULL else stringr::str_wrap(paste(
           "Thick lines: pipelines crossing a border; net annual flow between the two countries, split by capacity",
           "if there are several pipelines. Dashed grey: no flow that year (< 0.5 bcm). Thin lines: domestic network,",
           "coloured by the Russian share of the country's imports. Russian shares trace transit through the whole",
           "network (01_gas_origin_flows.R). Squares: LNG imports at the main terminal. Baltic Pipe and TurkStream",
           "drawn as simplified routes. Sources: IEA Gas Trade Flows, ENTSOG, Eurostat; network: SciGRID_gas",
           "IGGIELGN (CC-BY 4.0)."), 200)) +
    theme_thesis_map() +
    theme(legend.position = if (compact) "none" else "right")
}

# One page per year, plus all years in one PDF
pages <- list()
for (yr in map_years) {
  p <- pipeline_map(yr)
  save_thesis(p, sprintf("pipelines_%d", yr), width = 10, height = 8, dir = dir_pipes)
  pages[[as.character(yr)]] <- p
}
grDevices::cairo_pdf(file.path(dir_pipes, "pipelines_all_years.pdf"), width = 10, height = 8,
                     onefile = TRUE, family = th_font)
for (p in pages) print(p)
grDevices::dev.off()

# Overview: five years + the legend
legend_only <- cowplot::get_legend(pipeline_map(2019) + theme(legend.position = "right"))
overview <- wrap_plots(c(lapply(map_years, pipeline_map, compact = TRUE),
                         list(wrap_elements(legend_only))), ncol = 3) +
  plot_annotation(
    title = "Russian gas in the European pipeline network, 2019–2024",
    subtitle = "Cross-border pipelines: colour = Russian share of the gas, width = annual flow; squares = LNG imports",
    caption = "Sources: IEA Gas Trade Flows, ENTSOG, Eurostat; network: SciGRID_gas IGGIELGN (CC-BY 4.0).",
    theme = theme_thesis_map())
save_thesis(overview, "pipelines_overview", width = 15, height = 10.5, dir = dir_pipes)

cat("Pipeline maps written to", dir_pipes, "\n")
