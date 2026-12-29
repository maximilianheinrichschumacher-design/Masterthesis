################################################################################
# Master's thesis: The Carbon Cost of Gas Dependence
# Script: 2_build/24c_hub_assignment.R
# Purpose: Assign each country a gas hub for version 2 of the gas price
#          (hub front month), using the physical gas network
#          (decisions_log.md, 22 Dec 2026, "Land -> Hub: Flussregel").
#
# Rule:
#   1. Own hub with a price series: NLD TTF, DEU THE, ITA PSV, AUT CEGH,
#      FRA PEG, GBR NBP, ESP PVB.
#   2. Integrated market zone: BEL, LUX -> TTF (ZTP tracks TTF; BeLux zone),
#      PRT -> PVB (Iberian market MIBGAS).
#   3. Otherwise the largest pipeline source among European countries
#      (gas_pair_flows_monthly.rds, gross physical flows, base year
#      base_years), followed back step by step until a hub country is
#      reached. LNG counts as TTF. Imports from outside Europe (external)
#      have no hub price and are skipped. A step needs at least min_share
#      of the country's European imports (decision 22 Dec 2026: 10 %).
#      A loop or a dead end inside a chain sends the search back to the
#      country's next source.
#   4. No resolvable European source (e.g. not in the flow data: BIH, NOR,
#      MLT; no gas grid: CYP, MNE, XKX) -> TTF, as in version 1.
#   Main: base 2021 (network at the start of the crisis: TurkStream from
#   2020, TAP from Nov 2020, LNG Krk 2021). Comparison: base 2017-19.
#   Robustness (decided 22 Dec): GRC -> PSV (TAP), column hub_grc_psv.
#
# Known limits (for the text): gross flows include transit; shares refer to
# European imports only (external sources removed before shares are taken).
#
# Input:  data/processed/gas_pair_flows_monthly.rds,
#         data/processed/gas_origin_flows_monthly.rds (country names -> ISO),
#         data/processed/efficiency.rds (country list of mc_daily)
# Output: data/processed/hub_assignment.rds
#         output/tables/checks/hub_assignment.csv
################################################################################

source("code/00_setup.R")

min_share  <- 10          # percent of European imports per chain step
base_years <- 2021
comp_years <- 2017:2019

own_hub <- c(NLD = "TTF", DEU = "THE", ITA = "PSV", AUT = "CEGH", FRA = "PEG", GBR = "NBP", ESP = "PVB")
zone    <- c(BEL = "TTF", LUX = "TTF", PRT = "PVB")
external <- c("Russia", "Belarus", "Ukraine", "Azerbaijan", "Algeria", "Libya", "Tunisia", "Morocco",
              "Iran, Islamic Republic", "Norway", "Georgia", "Not Elsewhere Specified", "Albania")
lng <- c("Liquefied Natural Gas", "Russian LNG")

pairs <- readRDS(file.path(dir_processed, "gas_pair_flows_monthly.rds"))
names_iso <- readRDS(file.path(dir_processed, "gas_origin_flows_monthly.rds")) |>
  distinct(country, iso3) |> filter(!is.na(iso3))
iso_of <- setNames(names_iso$iso3, names_iso$country)
countries <- sort(unique(readRDS(file.path(dir_processed, "efficiency.rds"))$iso_3_code))

# European, non-LNG exit names must all map to an ISO code
unmapped <- setdiff(unique(pairs$exit), c(external, lng, names(iso_of)))
if (length(unmapped)) stop("Exit countries without ISO code: ", paste(unmapped, collapse = ", "))

assign_hubs <- function(years) {
  src <- pairs |>
    filter(year %in% years, !exit %in% external) |>
    group_by(entry, exit) |> summarise(mcm = sum(mcm), .groups = "drop") |>
    filter(mcm > 0) |>
    mutate(entry_iso = iso_of[entry]) |>
    group_by(entry_iso) |> mutate(share = 100 * mcm / sum(mcm)) |> arrange(-share, .by_group = TRUE) |>
    ungroup()
  src <- split(src, src$entry_iso)

  resolve <- function(c, path = character()) {
    if (c %in% names(own_hub)) return(list(hub = own_hub[[c]], via = c, tier = 1L))
    if (c %in% names(zone))    return(list(hub = zone[[c]], via = paste(c, "(zone)"), tier = 2L))
    d <- src[[c]]
    if (!is.null(d)) for (i in seq_len(nrow(d))) {
      if (d$share[i] < min_share) next
      sh <- round(d$share[i])
      if (d$exit[i] %in% lng) return(list(hub = "TTF", via = paste0("LNG ", sh, "%"), tier = 3L))
      e <- iso_of[[d$exit[i]]]
      if (e %in% c(path, c)) next
      r <- resolve(e, c(path, c))
      if (is.null(r)) next
      return(list(hub = r$hub, via = paste0(e, " ", sh, "% > ", r$via), tier = 3L))
    }
    if (length(path)) return(NULL)   # dead end inside a chain: parent tries its next source
    list(hub = "TTF", via = "no resolvable European source -> TTF", tier = 4L)
  }
  map_dfr(countries, \(c) { r <- resolve(c); tibble(iso_3_code = c, hub = r$hub, via = r$via, tier = r$tier) })
}

main <- assign_hubs(base_years)
comp <- assign_hubs(comp_years)

hub_assignment <- main |>
  left_join(select(comp, iso_3_code, hub_1719 = hub, via_1719 = via), by = "iso_3_code") |>
  mutate(no_gas_grid = iso_3_code %in% c("CYP", "MNE", "XKX"),
         via = if_else(no_gas_grid, "no gas grid -> TTF (as version 1)", via),
         hub_grc_psv = if_else(iso_3_code == "GRC", "PSV", hub))

stopifnot(!anyNA(hub_assignment$hub), !anyDuplicated(hub_assignment$iso_3_code),
          all(hub_assignment$hub %in% c("TTF", "THE", "PSV", "CEGH", "PEG", "NBP", "PVB")))

options(width = 200)
cat("Hub assignment (base ", paste(range(base_years), collapse = "-"), ", min share ", min_share, " %):\n", sep = "")
print(hub_assignment |> select(iso_3_code, hub, tier, via, hub_1719), n = 50)
cat("\nCountries per hub:\n")
hub_assignment |> group_by(hub) |> summarise(countries = paste(iso_3_code, collapse = " ")) |> print()
cat("\nDifferent hub with base 2017-19:",
    paste(with(hub_assignment, iso_3_code[hub != hub_1719]), collapse = " "), "\n")

saveRDS(hub_assignment, file.path(dir_processed, "hub_assignment.rds"))
write_csv(hub_assignment, file.path(dir_tables, "checks", "hub_assignment.csv"))
message("Saved hub_assignment.rds: ", nrow(hub_assignment), " countries")
