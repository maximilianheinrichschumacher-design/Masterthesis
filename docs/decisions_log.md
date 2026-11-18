# Datenentscheidungen – Log

## Composition-Index
- Basisjahr für fixe Sektorgewichte: 2019 (letztes unverzerrtes Vorkriegsjahr,
  2020 wegen Corona ausgeschlossen)
- EXIOBASE-Version: 3.9.6 (Zenodo DOI 10.5281/zenodo.15689391)
- pxp statt ixi (200 Produktsektoren)
- CO2-Definition: fossil, exkl. Biogen/LULUCF (4 von 7 Stressor-Zeilen)
- Fallback für CO2>0/Output=0: sektorspezifischer Regionsdurchschnitt
  (betraf 92/9800 Fälle, v.a. TW, WE)
  
## Trade / Konkordanz (Update)
- HS92 -> HS96 gewechselt (Datum: 12.09.2026)
  Grund: Offizielle EXIOBASE-eigene Konkordanztabelle (hs1996_exiobase3p.csv,
  github.com/EXIOBASE/00-concordances-public) existiert nur für HS96, nicht
  HS92. Kein Abdeckungsverlust für Analysezeitraum 2015-2023, da beide
  Revisionen diesen Zeitraum abdecken.
- Konkordanzkette vollständig: HS96 -> EXIOBASE-Produktcode (z.B. "p01.a")
  -> EXIOBASE-Produktname ("Paddy rice" etc.), beide Teile jetzt aus
  offiziellen EXIOBASE-Quellen (kein manueller stringdist-Fallback mehr
  nötig, ursprünglicher CPC-Zwischenschritt über WITS damit hinfällig).
  
  
## BACI Aktualisiert 
- jetzt die Version von HS96 damit das Mergen von Exiobase moeglich ist.
- territorial co2 überprueft von 1850 bis 2024 fuer ueber 200 verschiedene länder 
- ausserdem territorial co2 ueberprueft 
- angefangen die energie daten zu betrachten.

# naechste schritte sind die paneldaten zusammen 
zufuehren und die jeweiligen indexe zu bilden

## Panel-Bereinigung (Nov 2026)
Full log with reasons and checks: Claude Doc "Data Cleaning Log"
(https://claude.ai/artifact/XqW4j6QwAWmbFQVrggaKpv).
- 11.11.2026 ci_gen: Ember-CSV mit Dezimalkomma einlesen (locale); vorher
  bis Faktor 1000 falsch. Check 8.11 ergänzt.
- 11.11.2026 Kapazität: Hauptkontrolle solid_cap_share_pre =
  (C0000 + SF_LF + SF_G3000 + SF_LF_G3000) / TOTAL; C0000 allein erfasst
  Kohlekraftwerke nicht, die als Mehrstoff-Anlagen gemeldet sind (IT, CZ,
  HU, IE). coal_cap_share_pre bleibt als Robustheit. Torf-only (P1000)
  nicht gezählt. Ölschiefer (EE) und Torf (FI) in SF-Kategorien enthalten.
- 11.11.2026 Österreich: Russischer Gasanteil in nrg_ind_idogas = 0, weil
  AT keine Herkunftsländer meldet -> fehlender Wert, Behandlung offen.
- 11.11.2026 Russischer Gasanteil: Konzept = Anteil am Gasaufkommen (supply:
  Importe - Exporte + Produktion), nicht Anteil an Importen. Eurostat
  veröffentlicht faktisch den Importanteil (Replikation: 0,7 pp Abstand),
  obwohl die Methodik einen Aufkommensanteil beschreibt.
- 11.11.2026 Flussbasierte Variante (code/02_gas_origin_flows.R, IEA Gas
  Trade Flows): Ukraine als normaler Knoten modelliert (Exporte 99,6 %
  russisch, 2017-2019), Belarus als russische Quelle. Haupt- vs.
  Robustheitsmaß noch offen.
- 12.11.2026 Stichprobe: CHE nur in Regressionen mit exposure_flow
  (flow_sample). Länder mit weniger als 36 Vorkriegsmonaten (BIH, HRV, LUX,
  TUR, XKX) bleiben im Panel, Flag short_pre; Hauptregression mit und ohne.
- 12.11.2026 Strukturelle Nullen: CYP, MNE, XKX bekommen Exposure 0
  (kein Gasnetz; Eurostat nrg_cb_gas Importe, Produktion, IC_CAL = 0 in
  2015-2021; Ember 0 TWh Gas). XKX hat Ember-Daten erst ab Jan 2022.
- 12.11.2026 Niederschlag (ERA5 IWP) in den Rohdaten leer für DNK, EST,
  HUN, NLD, MLT, CYP, XKX -> auf 0 gesetzt, Flag precip_zero_fill.
- 12.11.2026 Dänemark: Nettoexporteur-Regel bleibt (Anteil 0 in
  2017-2019); Nettoimporteur erst 2020 (außerhalb Basisperiode, Covid).
- 12.11.2026 Transitpipelines (OPAL, Yamal, TAG): keine routenspezifische
  Behandlung; Exposure misst den Gasmix des integrierten Marktes.
- 12.11.2026 Monatliche russische Gasanteile (Flüsse) 2010-2026 als
  deskriptive Variablen im Panel; Exposure bleibt jährlich (2017-2019).
  Alternative Horizonte als Robustheit aus Monatsdaten (exposure_windows:
  2017-19 gepoolt, 2019-21, 2021, Feb 2021-Jan 2022).
- 12.11.2026 Eurostat-Monatsdaten nach Partner (nrg_ti_gasm) unbrauchbar
  (SVK, HUN 0 % russisch) -> keine monatliche Eurostat-Variante.
- 12.11.2026 IEA-Lücken (N/A) ab 2021 mit ENTSOG Physical Flow gefüllt
  (Umrechnung kalibriert je Punkt, sonst Median 0,0895 mcm/GWh). ENTSOG-API
  liefert nur die letzten 5 Jahre; 2019-2020 bleibt imputiert.
- 18.11.2026 Von Hand kodierte Variablen: eu27, ets (EU-27 + NOR; GBR bis
  12/2020; CHE ab 01/2020 über die Verknüpfung), iberia_cap (ESP, PRT,
  06/2022-12/2023, 19 Monate), pipeline_ru (DEU, POL, LTU, LVA, EST, FIN,
  TUR) und pipeline_ru_ukr (+ SVK, HUN, ROU). Definitionen in 00_setup.R,
  Checks 8.14/8.15. Bisherige 139 Spalten nach Neubau unverändert.
- 18.11.2026 Ember-Emissionsfaktoren geprüft: je Land und Brennstoff
  zeitlich konstant (Gas DEU 459, ESP 524, NLD 428 g/kWh in allen Jahren;
  Bioenergie 230, Other fossil 700). ci_gen misst also nur den Brennstoff-
  mix mit festen Gewichten, keine Wirkungsgradänderungen.
- 18.11.2026 Eurostat-Rohdaten eingefroren: get_eurostat_frozen() speichert
  jede Abfrage einmal unter data/raw/eurostat/ (11 Tabellen, 118 KB, im
  Repo) und liest danach nur noch diese Kopie. Neubau gegenüber dem Stand
  vom 12.11.: nur ru_sup_flow_m ROU 08/2026 geändert (0,3999 % -> 0,4004 %,
  neue Monatsproduktion bei Eurostat); alle Exposures unverändert.
- 18.11.2026 Fehlende Brennstoffe bei Ember (Kernkraft, Kohle, Gas usw.)
  auf 0 gesetzt, wo die Gesamterzeugung vorliegt; Flag gen_zero_filled.
  Ember-Summe der Quellen = Gesamterzeugung, also konsistent. Zu prüfen:
  BGR Gas 2015-16, HUN Solar 2015-18 (wohl Lücken in Embers Quelle).
- 18.11.2026 Österreich: Eurostat-Exposure übernimmt den Flusswert (82 %
  russisch statt 0 %), Flag ru_eurostat_filled; Importanteil NA.
  Korrelation Eurostat/Flüsse steigt von 0,96 auf 0,99.
