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
