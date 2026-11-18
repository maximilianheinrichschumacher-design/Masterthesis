################################################################################
# theme_thesis.R: one visual style for every figure in the thesis ("Journal")
# Rules and how-to: docs/figures_README.md
#
#   - white background, no grid, black axis lines (L shape) with outward ticks
#   - serif type (Cambria), bold left-aligned titles, grey subtitles/captions
#   - fixed colours per fuel and per data source (below); same thing = same
#     colour in every figure
#   - shaded base period 2017-2019, dashed line at the invasion (Feb 2022)
#
# Palettes checked with the dataviz validator (validate_palette.js,
# 18 Nov 2026): fuel colours pass the adjacent colour-blind (CVD) and
# normal-vision separation checks on white. Coal and Other are greys on
# purpose (neutral); light tones always come with a legend and white gaps.
#
# Usage (after source("code/00_setup.R")):
#   source("code/theme_thesis.R")
#   ggplot(...) + theme_thesis()
#   save_thesis(plot, "name", width = 7, height = 4.5)
################################################################################

library(ggplot2)

# ---- Type --------------------------------------------------------------------
th_font <- "Cambria"

# ---- Colours -----------------------------------------------------------------
th_col <- list(
  ink      = "#111111",   # titles, axis lines, main labels
  ink2     = "#444444",   # axis text
  ink3     = "#666666",   # subtitles, captions, annotations
  shade    = "#efefef",   # shaded periods (base period 2017-2019)
  nodata   = "#dcdcdc",   # map: countries outside the sample
  line     = "#1f1f1f",   # main single series (e.g. carbon intensity, smoothed)
  line_raw = "#b0b0b0",   # raw / unsmoothed version of the main series
  flows    = "#3b75af",   # Russian share from physical flows (IEA, ENTSOG)
  eurostat = "#c8742c",   # Russian share from Eurostat
  current  = "#3b75af",   # a highlighted year (e.g. 2022)
  base     = "#111111"    # the base-period reference (e.g. 2017-19 mean)
)

# Fuels: fixed order and colours in every figure (stack order = this order)
fuel_cols <- c(Coal = "#4d4d4d", Gas = "#c8742c", Nuclear = "#a8487a",
               Hydro = "#3b75af", Wind = "#5c9e4a", Solar = "#e8c13a",
               Other = "#a9a9a9")

# Exposure groups (thirds of the main sample), light -> dark, and the focal
# country the text is about (always ochre, drawn on top, labelled directly)
th_group_cols <- c(Low = "#93b6d9", Medium = "#3b75af", High = "#17375a")
th_focal      <- "#c8742c"

# Maps and other magnitudes / changes
th_seq_blue  <- c("#e6eef7", "#c3d6ea", "#93b6d9", "#5f91c3", "#3b75af", "#24507f")  # exposure
th_seq_ochre <- c("#f7e8d8", "#efcfac", "#e2a874", "#c8742c", "#9c561c", "#6b3a12")  # intensity level
th_div       <- c("#17375a", "#3b75af", "#9dbbdc", "#efefef", "#e6ad80", "#c8742c", "#7a3f12")  # change: blue = fall

# ---- Theme -------------------------------------------------------------------
# grid = "none" (default, journal look), or "y" / "x" for a faint grid when
# values must be read precisely
theme_thesis <- function(grid = c("none", "y", "x"), base_size = 10) {
  grid <- match.arg(grid)
  grid_line <- element_line(colour = "#e6e6e6", linewidth = 0.35)
  theme_classic(base_size = base_size, base_family = th_font) +
    theme(
      plot.background  = element_rect(fill = "white", colour = NA),
      panel.background = element_rect(fill = "white", colour = NA),
      plot.title    = element_text(face = "bold", colour = th_col$ink, size = rel(1.1),
                                   margin = margin(b = 3)),
      plot.subtitle = element_text(colour = th_col$ink3, size = rel(0.85),
                                   margin = margin(b = 6)),
      plot.caption  = element_text(colour = th_col$ink3, size = rel(0.72), hjust = 0,
                                   margin = margin(t = 6)),
      plot.title.position   = "plot",
      plot.caption.position = "plot",
      plot.margin   = margin(8, 10, 6, 8),
      axis.line     = element_line(colour = th_col$ink, linewidth = 0.35),
      axis.ticks    = element_line(colour = th_col$ink, linewidth = 0.35),
      axis.ticks.length = unit(3, "pt"),
      axis.text     = element_text(colour = th_col$ink2, size = rel(0.85)),
      axis.title    = element_text(colour = th_col$ink2, size = rel(0.85)),
      panel.grid.major.x = if (grid == "x") grid_line else element_blank(),
      panel.grid.major.y = if (grid == "y") grid_line else element_blank(),
      legend.title  = element_blank(),
      legend.text   = element_text(colour = th_col$ink, size = rel(0.82)),
      legend.key.size = unit(0.36, "cm"),
      legend.background = element_rect(fill = "white", colour = NA),
      strip.background  = element_blank(),
      strip.text    = element_text(face = "bold", colour = th_col$ink, hjust = 0)
    )
}

# Map version: no axes at all
theme_thesis_map <- function(base_size = 10) {
  theme_thesis(base_size = base_size) +
    theme(axis.line = element_blank(), axis.ticks = element_blank(),
          axis.text = element_blank(), axis.title = element_blank(),
          legend.title = element_text(colour = th_col$ink2, size = rel(0.85)),
          legend.key.size = unit(0.42, "cm"))
}

# Legend inside the panel (corner given as x, y in 0-1; justification follows)
legend_inside <- function(x = 0.98, y = 0.98) {
  theme(legend.position = "inside", legend.position.inside = c(x, y),
        legend.justification = c(round(x), round(y)))
}

# Shared time-axis elements: base period shading and invasion line
base_from  <- as.Date("2017-01-01")
base_to    <- as.Date("2019-12-31")
event_date <- as.Date("2022-02-01")
layer_base_period <- function() annotate("rect", xmin = base_from, xmax = base_to,
                                         ymin = -Inf, ymax = Inf, fill = th_col$shade)
layer_invasion    <- function() geom_vline(xintercept = event_date, colour = th_col$ink3,
                                           linewidth = 0.4, linetype = "dashed")

# ---- Saving ----------------------------------------------------------------------
# PDF via cairo (fonts embedded, use in LaTeX) + PNG for quick viewing
save_thesis <- function(plot, name, width, height, dir = dir_figures) {
  ggsave(file.path(dir, paste0(name, ".pdf")), plot, width = width, height = height,
         device = cairo_pdf, bg = "white")
  ggsave(file.path(dir, paste0(name, ".png")), plot, width = width, height = height,
         dpi = 200, type = "cairo", bg = "white")
}

# Several pages in one PDF (all pages share one size) + one PNG per page
save_thesis_pages <- function(pages, name, width, height, dir = dir_figures) {
  grDevices::cairo_pdf(file.path(dir, paste0(name, ".pdf")), width = width,
                       height = height, onefile = TRUE, family = th_font)
  for (p in pages) print(p)
  grDevices::dev.off()
  for (i in seq_along(pages))
    ggsave(file.path(dir, sprintf("%s_p%d.png", name, i)), pages[[i]],
           width = width, height = height, dpi = 170, type = "cairo", bg = "white")
}
