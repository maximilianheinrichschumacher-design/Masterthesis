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

# ---- Output folders ------------------------------------------------------------
# output/figures/maps          choropleth maps (03_descriptives.R, 03b_maps.R)
# output/figures/descriptives  time series and scatter plots
# output/figures/pipelines     pipeline flow maps (03d_pipeline_flow_maps.R)
# output/figures/country       country pages (appendix)
fig_dir <- function(sub) {
  d <- file.path(dir_figures, sub)
  dir.create(d, recursive = TRUE, showWarnings = FALSE)
  d
}

# ---- Saving ----------------------------------------------------------------------
# PDF only (cairo, fonts embedded), for Overleaf. The figure's own title,
# subtitle and caption are dropped (strip_text = TRUE): they live in the LaTeX
# caption and notes. Scripts still set them, so the code documents what each
# figure shows. Panel labels inside multi-panel figures (e.g. "A  Flows",
# facet strips with years) are kept, since the LaTeX notes refer to them.
# Use strip_text = FALSE only for working figures that are not in the thesis.
strip_figure_text <- function(plot, keep_title = FALSE) {
  if (inherits(plot, "patchwork")) {
    if (keep_title) plot + patchwork::plot_annotation(subtitle = NULL, caption = NULL)
    else plot + patchwork::plot_annotation(title = NULL, subtitle = NULL, caption = NULL)
  } else {
    if (keep_title) plot + labs(subtitle = NULL, caption = NULL)
    else plot + labs(title = NULL, subtitle = NULL, caption = NULL)
  }
}

# The dropped text is not lost: it is written to NOTES.md in the figure's
# folder (one section per figure, replaced on every run), as a draft for the
# LaTeX caption and notes.
figure_text <- function(plot) {
  lab <- if (inherits(plot, "patchwork")) plot$patches$annotation else plot$labels
  txt <- function(x) if (is.null(x) || inherits(x, "waiver")) NA_character_
                     else gsub("\\s*\n\\s*", " ", paste(as.character(x), collapse = " "))
  c(title = txt(lab$title), subtitle = txt(lab$subtitle), caption = txt(lab$caption))
}

# NOTES.md: one "## <file>" section per output, replaced on every run, kept
# in alphabetical order. Shared by figures and tables.
update_notes <- function(f, head, section, body) {
  secs <- list()
  if (file.exists(f)) {
    lines <- readLines(f, encoding = "UTF-8", warn = FALSE)
    starts <- grep("^## ", lines)
    for (k in seq_along(starts)) {
      end <- if (k < length(starts)) starts[k + 1] - 1 else length(lines)
      secs[[sub("^## ", "", lines[starts[k]])]] <- lines[(starts[k] + 1):end]
    }
  }
  secs[[section]] <- c("", body, "")
  secs <- secs[order(names(secs))]
  out <- c(head, unlist(lapply(names(secs), function(n) c(paste("##", n), secs[[n]]))))
  writeLines(enc2utf8(out), f, useBytes = TRUE)
}

write_figure_notes <- function(plot, name, dir) {
  head <- paste0("# Figure notes\n\nTitle, subtitle and caption removed from each PDF ",
                 "(draft text for the LaTeX caption and notes), plus a suggested label. ",
                 "Written by save_thesis(); do not edit by hand.\n")
  t <- figure_text(plot)
  t <- t[!is.na(t) & nzchar(t)]
  body <- c(paste0("- **label:** `fig:", name, "`"),
            if (length(t)) paste0("- **", names(t), ":** ", t) else "- (no text)")
  update_notes(file.path(dir, "NOTES.md"), head, paste0(name, ".pdf"), body)
}

# Notes for a LaTeX table written as a bare tabular: caption, label, notes
# and a ready-to-paste table environment. `notes` may contain LaTeX.
write_table_notes <- function(name, dir, caption, notes, label = paste0("tab:", name),
                              placement = "Main text", size = NULL) {
  head <- paste0("# Table notes\n\nOne section per table: file, placement, suggested label, ",
                 "caption and notes, and the LaTeX block to paste into Overleaf ",
                 "(paths as in the Overleaf project, which sync_overleaf.ps1 fills with output/). ",
                 "Preamble: \\usepackage{booktabs, amssymb}. ",
                 "Written by the scripts in code/; do not edit by hand.\n")
  body <- c(
    paste0("- **file:** `", name, ".tex`"),
    paste0("- **placement:** ", placement),
    paste0("- **label:** `", label, "`"),
    paste0("- **caption:** ", caption),
    paste0("- **notes:** ", notes),
    "",
    "```latex",
    "\\begin{table}[htbp]",
    "  \\centering",
    paste0("  \\caption{", caption, "}"),
    paste0("  \\label{", label, "}"),
    if (!is.null(size)) paste0("  \\", size),
    # same path in Overleaf: sync_overleaf.ps1 mirrors output/ as output/
    paste0("  \\input{", dir, "/", name, "}"),
    "  \\par\\medskip",
    paste0("  \\begin{minipage}{\\linewidth}\\footnotesize \\textit{Notes:} ", notes, "\\end{minipage}"),
    "\\end{table}",
    "```")
  update_notes(file.path(dir, "NOTES.md"), head, paste0(name, ".tex"), body)
}

save_thesis <- function(plot, name, width, height, dir = dir_figures, strip_text = TRUE) {
  write_figure_notes(plot, name, dir)
  if (strip_text) plot <- strip_figure_text(plot)
  ggsave(file.path(dir, paste0(name, ".pdf")), plot, width = width, height = height,
         device = cairo_pdf, bg = "white")
}

# Several pages in one PDF (all pages share one size). keep_title keeps the
# page title (e.g. the country name on country pages) and drops the rest.
save_thesis_pages <- function(pages, name, width, height, dir = dir_figures,
                              strip_text = TRUE, keep_title = TRUE, notes = TRUE) {
  if (notes) write_figure_notes(pages[[1]], name, dir)   # text of the first page
  grDevices::cairo_pdf(file.path(dir, paste0(name, ".pdf")), width = width,
                       height = height, onefile = TRUE, family = th_font)
  for (p in pages) print(if (strip_text) strip_figure_text(p, keep_title) else p)
  grDevices::dev.off()
}
