
library(ggplot2)
library(readxl)
library(data.table)


data_dir <- "C:/Masterarbeit_Daten/Energy"

excel_sheets(file.path(data_dir, "EI-Stats-Review-ALL-data.xlsx"))

energy <- read_excel(file.path(data_dir, "EI-Stats-Review-ALL-data.xlsx"),
                  sheet = "Total Energy Supply (TES) -EJ")
