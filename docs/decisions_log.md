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
