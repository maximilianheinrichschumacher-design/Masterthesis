
# processed/exio_2019_composition_weights.rds

Erzeugt: 10.09.2026
Skript: 01_exiobase_intensität.R

Enthält: CO2-Intensität (kg CO2 / Mio. EUR Output) je EXIOBASE-Region x Sektor,
Basisjahr 2019, pxp-Klassifikation (200 Sektoren, 49 Regionen).
44 Einzelländer:
AT, BE, BG, CY, CZ, DE, DK, EE, ES, FI, FR, GR, HR, HU, IE, IT,
LT, LU, LV, MT, NL, PL, PT, RO, SE, SI, SK, GB, US, JP, CN, CA,
KR, BR, IN, MX, RU, AU, CH, TR, TW, NO, ID, ZA

5 Rest-of-World-Sammelregionen:
WA, WL, WE, WF, WM


Spalten: region (EXIOBASE ISO2 + RoW-Kürzel), sector, co2_intensity

CO2-Definition: Summe aus 'combustion', 'non-combustion Cement',
'non-combustion Lime', 'waste fossil' (air_emissions/F.txt) - 
konsistent mit GCP-'co2'-Definition (fossil, exkl. biogen/LULUCF).

Bekannte Einschränkungen:
- 92 von 9800 Zeilen hatten CO2>0 bei Output=0 (v.a. Region TW und WE) ->
  ersetzt durch sektorspezifischen Durchschnitt über alle anderen Regionen.
- Region 'WE' (Rest of Europe) ist eine EXIOBASE-Sammelregion, keine
  länderspezifische Zuordnung möglich (betrifft u.a. Kasachstan, Armenien...).

