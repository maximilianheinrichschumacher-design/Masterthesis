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
- 19.11.2026 Routen-spezifische Behandlung in 01_gas_origin_flows.R
  (Abschnitt 2b, Schalter route_adjust; FALSE = volle Durchmischung wie am
  12.11.): (1) Kaliningrad-Transit BLR -> LTU -> RUS aus LTU herausgerechnet
  (LTU russisch 2017-19: 74 % -> 50 %, Eurostat 51 %; ab 04/2022 ~0);
  (2) TurkStream ab 01/2020: TUR -> BGR als Russland -> BGR (BGR 2023:
  40 % -> 87 % russisch, SRB 36 % -> 78 %, HUN 29 % -> 57 %); (3) Kipi
  TUR -> GRC als Aserbaidschan -> GRC (GRC 2017-19: 58 % -> 52 %).
  Weicht für diese drei Korridore von der Entscheidung vom 12.11. ab.
- 19.11.2026 Russisches LNG: LNG-Zuflüsse je Land mit Eurostats russischem
  Anteil an LNG-Importen (nrg_ti_gas, G3200, jährlich) aufgeteilt. GBR
  2020-22 = Wert 2019, ab 2023 = 0. BEL, FRA, ESP importierten nach 2022
  MEHR russisches LNG (BEL 28 % 2019 -> 46 % 2024 der LNG-Importe).
- 19.11.2026 Fehlende Eurostat-Monatsproduktion: Nicht-Produzenten -> 0,
  Produzenten -> gleicher Kalendermonat des letzten Jahres mit Wert
  (POL ab 10/2023, GBR ab 11/2020). Damit Monatsanteile für LTU und POL
  wieder vollständig.
- 19.11.2026 Neue Monatsvariable ru_sup_flow_r3 (gleitendes 3-Monats-
  Fenster) als Basis des realisierten Verlusts; glättet Speicher-/Netto-
  export-Monate (BGR, GRC, MKD: 0 statt 3-4 Nullmonate). Fallback: Eurostat-
  Jahreswert für LVA, EST und Länder ohne Flussdaten (MLT, NOR, BIH), Flag
  ru_m_eurostat_filled.
- 19.11.2026 coal_share_ru_pre = 0 bei null Kohleimporten (MLT war NA).
  Ember zusätzlich: Hard coal, Lignite, Bioenergy, Other fossil (Steinkohle
  + Braunkohle = Kohle in 29 Ländern; ohne Aufteilung NA, nicht 0).
  Exposure-Rangkorrelation alt/neu 0,995; größte Änderung LTU 0,100 ->
  0,067, GRC 0,220 -> 0,199. Panel 4.840 x 159.
- 23.11.2026 Gasspeicher im Netzwerk (Data Cleaning Log Step 14): Eurostat
  nrg_cb_gasm STK_CHG_MG (positiv = Einspeicherung; geprüft mit IC_OBS =
  IPRD + IMP - EXP - STK_CHG_MG). Ausspeicherungen gehen mit den Importen
  in einen Pool ausländischen Gases, Exporte kommen zuerst aus diesem Pool,
  Einspeicherungen haben den Mix des im Land verbleibenden Gases.
  Ausgespeichertes Gas trägt den russischen Anteil der Einspeicherungen der
  letzten 12 Monate (Monate nacheinander gelöst). Vorher: AUT und SVK in
  Wintermonaten Nettoexporteure -> Anteil 0 (je 12 Monate vor 2022), jetzt
  0. Fehlende Speicherdaten (CHE, BIH, UKR außer 2020-22, GBR ab 11/2020)
  = kein Speicher. Bilanz Importe - Exporte +/- Speicher + Produktion vs
  IC_OBS 2017-19: für die meisten Länder +/- 6 %.
- 23.11.2026 Isaccea (UKR -> ROU) im IEA-File 0 statt N/A in 2017-07,
  2017-10, 2018-05, 2018-06, 2019-11, während Negru Voda (ROU -> BGR, selbe
  Transitleitung) 700-1.500 mcm führt. Gefüllt mit Negru Voda x 1,046
  (Median-Verhältnis). BGR, GRC, MKD in diesen Monaten nicht mehr 0.
  Exposure: ROU 0,007 -> 0,027 (russischer Anteil 4 % -> 16 %, Eurostat
  14 %), GRC 0,199 -> 0,206, MKD 0,142 -> 0,147, sonst < 0,002.
- 23.11.2026 ERA5-Wetterdaten neu geladen (code/01b_era5_download.py,
  sis-energy-global-reanalysis): Jan 2010 - Okt 2026 statt 2015-2024;
  Wetter jetzt in allen 4.840 Panelzeilen (vorher 3.974). HDD, CDD, EDD,
  IWP, SPV identisch mit den alten Dateien. Wind (WON) bewusst mit der
  neuen Referenzturbine 6 MW / 135 m Nabenhöhe (alt: 2,5 MW / 100 m;
  Niveau ca. +0,1, Korrelation 0,975), für die längere Zeitspanne. Alte
  Dateien in "06. Era5/archive_2015_2024_turbine2p5MW".
- 26.11.2026 Step 15 (Referee-Check): (1) main_sample = Flow-Exposure
  vorhanden UND >= 12 Ember-Monate in der Basisperiode -> XKX raus (nur 2
  Vorkriegsmonate, verschob den Mittelwert der Null-Gruppe 2022 von 302 auf
  400), CHE rein (Flow-Exposure ist Hauptmaß). Neu: eurostat_sample (mit
  Eurostat-Exposure, ohne CHE) und balanced_sample (vollständig 2017-2024,
  ohne BIH, HRV, LUX, TUR). (2) Gas- und Kohleanteil an der Erzeugung vor
  dem Krieg aus Eurostat nrg_bal_peh (GEP) statt Ember: Ember lässt
  Brennstoffe weg (SRB Gas 0,01 vs. 0,67 TWh) und ordnet anders zu (GRC:
  Inselöl als Gas, 38,5 % vs. 29,1 %). Ember nur noch Fallback (CHE,
  gen_share_from_ember); alte Werte als *_ember und exposure_flow_embergas.
  Folgen: LVA 0,343 -> 0,412, GRC 0,206 -> 0,156, ITA 0,214 -> 0,194,
  SRB 0 -> 0,013; Korrelation alt/neu 0,979. Vergleich:
  code/exploration/check_ember_vs_eurostat.R. Offen: CHE-Gasanteil ist in
  Ember 0 (vermutlich fehlend), Quelle BFE prüfen.

## Restrukturierung: Frequenz (7. Dez 2026)
- Entscheidung: Option B, tägliche Daten für alle Länder. Erzeugung je
  Produktionstyp von der ENTSO-E Transparency Platform (Actual Generation
  per Production Type, A75), stündlich 2015-2024, aggregiert auf Tage;
  tägliche Preise.
- Grund: Der Preiseffekt (Gas-Kohle-Wechsel) wird über kurzfristige
  Schwankungen identifiziert (Liebensteiner & Kimani 2026, täglich mit
  ENTSO-E); nach dem Herausrechnen der Trends bleiben bei Monatsdaten nur
  12 Beobachtungen pro Jahr.
- Folgen: Stichprobe hängt von der ENTSO-E-Abdeckung ab (TUR, Teile des
  Balkans wahrscheinlich lückenhaft); eigene tägliche CI mit
  Ember-Emissionsfaktoren, validiert gegen Ember ci_gen auf Monatsebene.
- Noch offen: Stichprobenregel, Preisreihen, Grenzkostenformel,
  Wirkungsgrade, Preisvariable, Trendbehandlung, Outcome.

## Preisreihen (7. Dez 2026)
- Reihen wie Liebensteiner & Kimani (2026), Abschnitt 3.2: ICE Dutch TTF
  Front Month (€/MWh), API2 CIF ARA Front Month MTFc1 ($/t), EUA (€/t),
  jeweils täglicher Schlusskurs von investing.com, 2015-2025. Rohdateien in
  "07. Fuel and Carbon Prices". Geprüft: keine Duplikate, Lücken nur
  Wochenenden/Feiertage; API2 hat ca. 250 Handelstage/Jahr, TTF/EUA ca. 257;
  API2 an 7,8 % der Tage unverändert, Volumen bei 59 % leer.
- Tage ohne Preis (Wochenenden, Feiertage): letzter Schlusskurs wird
  übernommen, je Reihe einzeln; Flag für fortgeschriebene Preise (Robustheit:
  nur Handelstage). L&K dokumentieren das nicht; ihre Fallzahl (19.363 bei
  6 Ländern 2015-2023) zeigt aber, dass sie alle Kalendertage nutzen.
- Offen (Punkt Grenzkosten): Umrechnung API2 $/t -> €/MWh_th
  (EZB-Wechselkurs, Heizwert 6.000 kcal/kg NAR laut API2-Spezifikation);
  L&K dokumentieren keine Umrechnung.

## Wirkungsgrade für die Grenzkosten (7. Dez 2026)
- Entscheidung: Wirkungsgrade ρ je Land, Jahr und Brennstoff aus den
  Eurostat-Energiebilanzen (Stromerzeugung / Brennstoffeinsatz, nur reine
  Stromkraftwerke, damit KWK nicht verzerrt). Fehlende Länder/Jahre
  (CHE, teils Balkan) und unplausible Werte: Mittelwert aus
  Liebensteiner & Kimani (2026), Tabelle A2. Robustheit: L&K-Mittelwert für
  alle Länder.
- Validierung: Für CZ, DE, IE, IT, NL, PL Vergleich mit L&K Tabelle A2.
- Verworfen: (a) Platts-Nachbau mit offenen Kraftwerksdaten (GEM) und L&K
  Tabelle A1: 1-2 Tage Aufwand für wenig Gewinn. (b) ρ aus Ember-Faktoren
  zurückrechnen: bei Gas kein Zusammenhang (Korrelation ρ_L&K mit 1/EF_Ember
  = -0,17, 6 Länder 2017-19), weil Ember-Gasfaktoren (Jordaan et al. 2022)
  vor allem Vorketten-Methan und KWK-Behandlung abbilden; bei Steinkohle
  0,91. Ember-Faktoren bleiben nur für die Emissionen/CI.
- Offen: genaue Eurostat-Codes und Plausibilitätsregel nach Sichtung.
- Regel festgelegt (7. Dez 2026): ein fester Wert je Land und Brennstoff,
  Mittel 2017-19 (Vorkriegszeit wie G_i und E_i; vermeidet, dass der
  Betrieb in der Krise 2022 selbst in ρ steckt, und glättet Rauschen).
  Eurostat-Wert nur, wenn reine Stromkraftwerke 2017-19 mind. 50 % der
  Stromerzeugung des Brennstoffs abdecken UND mind. 1 TWh/Jahr erzeugen.
  Sonst L&K Tabelle A2 des Landes (2017-19), sonst Mittel der 6 L&K-Länder
  2017-19. Brennstoffe: Gas G3000; Steinkohle = C0110 + C0121 + C0129
  (Eurostat meldet für Kraftwerke die Sorten, nicht C0100); Braunkohle C0220.
  Schwellen 50 % / 1 TWh sind eigene Wahl, nicht aus der Literatur;
  Robustheit: 25 % / 75 % und L&K-Mittel für alle Länder.
  Skript: code/01d_efficiency.R; Prüfung: code/exploration/check_eurostat_efficiency.R.

## Wechselkurs für API2 (7. Dez 2026)
- USD/EUR: EZB-Referenzkurs, täglich (ECB Data Portal, Reihe
  EXR.D.USD.EUR.SP00.A, USD je 1 EUR; geladen als eurofxref-hist.zip von
  ecb.europa.eu am 7.12.2026, da das Data Portal nicht erreichbar war,
  gleiche Referenzkurse). Tage ohne Kurs (Wochenenden,
  TARGET-Feiertage): letzter Kurs übernommen, wie bei den Preisen.
  API2 in €/t = $/t / (USD je EUR) am selben Tag.

## Heizwerte für die Grenzkosten (7. Dez 2026)
- Kohle (API2): 6.000 kcal/kg NAR laut Argus/McCloskey API-2-Methodik
  (Argus-Komponente "cif ARA 6,000 kcal"); 6.000 × 4,1868 kJ/kcal =
  25,12 GJ/t = 6,978 MWh_th/t (unterer Heizwert). API2 €/MWh_th =
  API2 €/t / 6,978. Die ICE-Kontraktbedingungen (Rotterdam Coal Futures)
  nennen keine Qualität, verweisen nur auf den API-2-Index.
- Gas (TTF): Preis unverändert in €/MWh verwendet, wie Liebensteiner &
  Kimani (2026), die keine Umrechnung erwähnen. Bekannt: TTF-Energie ist
  nach VO (EU) 2015/703 Art. 13 auf Brennwertbasis (kWh based on GCV),
  η (IPCC/UBA) und ρ (Eurostat) auf Heizwertbasis; eine Umrechnung
  (p/0,9) würde Gas um ca. 11 % teurer rechnen. Bewusst nicht umgerechnet,
  um L&K zu folgen; im Methodenteil als Vereinfachung nennen.

## Braunkohle in den Grenzkosten (7. Dez 2026)
- Option A wie Liebensteiner & Kimani (2026), Gl. (1), f ∈ {hard coal,
  natural gas}: Grenzkostenvergleich nur Gas gegen Steinkohle. Braunkohle
  hat keinen Marktpreis, niedrige Brennstoffkosten und läuft meist durch;
  sie bleibt im Outcome (Kohle, CI), nicht in der Formel.
- Hinweis für den Text: In Ländern fast ohne Steinkohle (SRB, BIH, MKD, XKX,
  BGR, teils CZE) ist der Schalter eher ein Signal "Kohle wird gegenüber
  Gas günstig" als ein genauer Wechselpunkt; Länderunterschiede kommen im
  Design über G_i und Cap_i.
- Grenzkosten: MC_f = (p_f + η_f · p_EUA) / ρ_f in €/MWh_el, η Gas 0,2008,
  Steinkohle 0,3382 tCO2/MWh_th (L&K; IPCC 2006, UBA 2022).
  Skript: code/01f_marginal_costs.R.

## Identifikation und Trendbehandlung (7. Dez 2026)
- Option 3 (beides), Tagesdaten:
  1. Hauptergebnis: Krisendesign (Differenz-in-Differenzen / Event-Study)
     auf Tagesdaten. Vergleich 2022 mit der Vorkriegsreferenz
     (Mär 2017 - Feb 2020, Entscheidung 3. Dez) über Länder mit
     unterschiedlicher Umstiegskapazität (Cap_i) und Gasabhängigkeit (G_i).
     Tages-FE (alles, was an einem Tag für alle Länder gleich ist: Preise,
     Krise insgesamt) und Land × Kalendermonat-FE (Saisonalität).
  2. Mechanismus: Schalter 1(MC_Gas > MC_Kohle) wie Liebensteiner &
     Kimani (2026) mit Land × Jahr-, Kalendermonat- und Wochentag-FE
     (kurzfristiges Umschalten innerhalb eines Jahres).
- Grund: Mit Land × Jahr-FE allein fällt 2022 weg (Schalter 2022 an 98 %
  der Länder-Tage = 1, keine Variation innerhalb des Jahres); die
  Forschungsfrage zielt aber auf die Veränderung 2022.
- Risiko Hauptdesign: langfristiger Kohlerückgang in manchen Ländern
  (Test 3. Dez). Vor dem Schätzen festlegen: Pre-Trend-Test; ob
  länderspezifische Trends (auf der Vorkriegszeit geschätzt) aufgenommen
  werden. Noch offen: Outcome, Preisvariable im Mechanismusschritt,
  Behandlung von Cap_i/G_i (stetig/Interaktion), Stichprobenregel.

## Outcome des Hauptdesigns (7. Dez 2026)
- Hauptoutcome: tägliche CO2-Intensität (gCO2e/kWh) aus ENTSO-E-Erzeugung
  × Ember-Lebenszyklusfaktoren je Land und Brennstoff. Grund:
  Forschungsfrage und Titel, gleiches Outcome wie Teil 2 und die
  Monatsergebnisse, erfasst alle Kanäle. Wettereinflüsse auf die
  Erneuerbaren über ERA5-Kontrollen (tägliche Auflösung nötig, siehe unten).
- Mt CO2e am Ende aus CI-Effekt × Erzeugung (keine eigene Emissionsgröße).
- Mechanismus-Outcomes (7. Dez 2026, entschieden):
  (a) Exakte Zerlegung: CI_it = Σ_f EF_if · s_ift (Ember-Faktoren fix je
      Land und Brennstoff); dieselbe Regression mit EF_if · s_ift je
      Quellgruppe als Outcome, die Koeffizienten summieren sich exakt zum
      CI-Effekt (OLS linear). Gruppen: Kohle (Stein + Braun), Gas, Öl und
      sonstige fossile, Kernkraft, Wasser, Wind + Solar, Bioenergie und
      Sonstige. Erfasst auch Länder ohne Kohle oder Gas.
  (b) Zusätzlich Mengen je Quellgruppe in % der mittleren täglichen
      Gesamterzeugung 2017-19 (wie Test 3. Dez), um Nachfragerückgang und
      Importe sichtbar zu machen.
  (c) log Kohleerzeugung nur im Mechanismusschritt mit dem Preisschalter,
      zum Vergleich mit L&K.
- Hinweis für Schritt 2: Länder ohne Kohle/Gas (Cap_i bzw. G_i = 0) sind
  Vergleichsgruppe, haben 2022 aber eigene Schocks (FRA Kernkraft, Dürre
  und Wasserkraft); Umgang damit in Schritt 2 entscheiden.

## Frequenz Teil 2: Russische Abhängigkeit (8. Dez 2026)
- Entscheidung 7: Teil 2 (E_i über den Preis hinaus) täglich, wie das
  Hauptdesign. Grund: Mittelfristige Anpassung (Speicher, Umleitung, LNG)
  kann eine kurzfristige Reaktion auf die russische Exposition im
  Monatspanel verdecken (Test 3. Dez: kein CI-Effekt monatlich, Gasanteil
  sinkt v. a. Q2-Q3 2022). Passt zum Titel ("Evidence from Europe's 2022
  Energy Crisis"). Die monatliche Version bleibt als Vergleich kurze vs.
  mittlere Frist.
- Idee notiert (nicht entschieden): Event-Study um länderspezifische,
  datierte russische Lieferstopps 2022 (z. B. POL/BGR, FIN/NLD/DNK, Nord
  Stream 1 Drosselung und Stopp). Preisschock liegt in den Tages-FE, der
  Lieferstopp trifft nur bestimmte Länder an bestimmten Tagen. Vorher:
  Literatur prüfen, Daten der Stopps aus Quellen belegen. Später
  entscheiden, ob es in die Arbeit passt.

## Entscheidung 4 (Teil): Cap_i und Stichprobe (8. Dez 2026)
- Cap_i = Kapazität aller fossilen Alternativen, die CO2-intensiver als Gas
  sind: Steinkohle, Braunkohle, Ölschiefer, Torf, Öl (inkl. reiner Torf-
  und Ölkraftwerke) plus die Mehrstoffkategorien, die feste Brennstoffe
  verbrennen können (Eurostat nrg_inf_epc, wie bisher). Grund: Outcome ist
  die CO2-Intensität, nicht die Kohleerzeugung (L&K); jeder Umstieg von Gas
  auf einen schmutzigeren Brennstoff erhöht sie. Eigene Definition, bewusst
  breiter als L&K 2026 (Abschnitt 3.1: nur Stein- und Braunkohle).
  Ersetzt die Regel vom 11.11.2026 (Torf-only nicht gezählt).
- Hinweis: Mehrstoffanlagen fest/Gas können auch Gas verbrennen und stehen
  so auf beiden Seiten; bleibt drin (Umstieg innerhalb der Anlage), in der
  Arbeit nennen.
- Stichprobe möglichst groß: alle 35 Länder im Hauptdesign. ESP, PRT, GRC
  (Gaspreisdeckel 2022, Grund für den Ausschluss bei L&K) bleiben drin;
  Ausschluss nur als Robustheit.
- Aufgabe: Cap für GBR und CHE füllen (keine Eurostat-Werte; Quellen
  ENTSO-E installierte Leistung 2019, DUKES, BFE).
- Nenner (8. Dez entschieden): Anteil an der Gesamtkapazität (wie bisher).
- Noch offen: Spezifikation (Vorschlag A stetig G × Cap × Krise als
  Hauptspezifikation, C Gruppenregel nach L&K-Logik mit eigenem Cap als
  Robustheit).

## Wetter auf Tagesbasis (8. Dez 2026)
- Tagesdownload sis-energy-global-reanalysis (ADM0, 1_day) liefert nur
  Wind (WON) und Solar (SPV); HDD, CDD, EDD und IWP gibt es nicht täglich.
- Gradtage: C3S-Definition auf Tagesbasis selbst nachbauen. Quelle: C3S
  Product User Guide, "Electricity and Energy Demand Models" 2.1
  (https://confluence.ecmwf.int/x/rGYEJQ): HDD = 18 - T wenn T < 15 °C,
  CDD = T - 21 wenn T >= 24 °C, T = tägliche 2m-Mitteltemperatur je
  Gitterzelle, dann bevölkerungsgewichtet zum Land (C3S-Gewichte und
  -Masken aus demselben Datensatz). Grund: die ADM0-Temperatur ist ein
  Flächenmittel, Gradtage aus dem Landesmittel wären ein anderes Maß.
  Prüfung: Tageswerte zum Monat summiert vs. monatliche C3S-HDD/CDD im
  Panel. Gradtage aus der ADM0-Temperatur ggf. als Robustheit.
- Niederschlag/Wasserkraft: monatlicher IWP-Wert (n-Monats-Summe, nach
  Wasserkraftleistung gewichtet) wird jedem Tag des Monats zugewiesen.
  Grund: C3S liefert IWP bewusst nicht täglich ("disaggregating n-month
  accumulations to a daily scale would be artificial", Hydropower
  Conversion Models, https://confluence.ecmwf.int/x/3WYEJQ); Wasserkraft
  hängt am Niederschlag der letzten Monate.
- Wind und Solar: tägliche Kapazitätsfaktoren (ADM0, ic6hh135e), Download
  vom 8. Dez (202 Monate, Jan 2010 - Okt 2026).

## Tägliche russische Gasflüsse als Identifikation (8. Dez 2026)
- Geprüft: Shift-Share aus festen Routenanteilen vor dem Krieg (Nord
  Stream, Yamal, Ukraine, TurkStream, LNG) × tägliche Routenflüsse
  (ENTSO-G, API nur letzte 5 Jahre, also ab ca. Dez 2021).
- Entscheidung: NICHT bauen. Umbau der Netzwerkrechnung nach Routen und
  neuer Flussdownload sind unverhältnismäßig für den Zeitplan. Fokus auf
  die Umsetzung der bisherigen Schritte. Teil 2 bleibt E_i × Krise
  (täglich). Ggf. als Ausblick/Limitation nennen.

## Entscheidungen 4b, 5, 6 (8. Dez 2026, als Paket)
- 4b Spezifikation Hauptdesign: Option A, stetig mit Dreifach-Interaktion
  CI_it = a_t + g_i,m + b1 G_i K_t + b2 Cap_i K_t + b3 G_i Cap_i K_t
  + Wetter + e; G und Cap am Mittelwert zentriert; b3 = Umstiegskanal.
  Robustheit: Option C (Dummy Umstiegsland = G und Cap über dem Median,
  Schwellen variiert). Option B (ohne Interaktion) nur als Zwischenspalte.
  Literatur zur stetigen Behandlung (Callaway, Goodman-Bacon & Sant'Anna)
  für die Methodik noch lesen.
- 5 Trends: Haupt = Event-Study ohne Trends mit Vortest (gemeinsamer
  F-Test der Vorperioden). Robustheit: länderspezifische lineare Trends,
  nur auf Jan 2015 - Feb 2020 geschätzt und fortgeschrieben (greift die
  Idee aus Idee..txt auf), sowie HonestDiD (Rambachan & Roth 2023).
  Regel vorab: Fällt der Vortest klar durch, wird die Trendvariante
  Hauptspezifikation. Hinweis Roth (2022): Vortests haben wenig Power.
- 6 Preisvariable Mechanismus: binärer Schalter 1(MC_Gas > MC_Kohle) wie
  L&K als Basis; Erweiterung: Spread in Klassen nach Quantilen (zeigt
  Schwelle und Sättigung 2022). Linearer Spread nur als Zwischenschritt.

## Aufräumen und neue Ordnerstruktur (8. Dez 2026)
- Gelöscht (in Git bis 53c30d6): code/archive, explorative Monatstests vom
  3. Dez (Ergebnisse oben im Log), deren Ausgaben, fuel_prices_monthly_test,
  Idee..txt (jetzt Trend-Robustheit, Entscheidung 5).
- Monatspanel 176 -> 85 Spalten: alternative Basiszeiträume (_1519, _19),
  Monatsfenster (gas_origin_windows.rds) sowie Exposure nach Importkonzept
  und mit Ember-Gasanteil entfernt. Alle übrigen Spalten aller Dateien
  identisch mit dem vorherigen Stand (geprüft). Entfallen ist damit die
  Prüfung "2017-19 gepoolt vs. Mittel der Jahreswerte".
- Neue Struktur: code/1_download, 2_build, 3_describe, 4_analysis, checks
  (Zuordnung alt -> neu in README.md). 03_descriptives.R aufgeteilt in
  31_maps (Karten), 33_country_pages, 34_russian_exposure_figures.
  Testlauf aller Build- und Beschreibungsskripte (außer 32_pipeline_maps)
  fehlerfrei; Daten und Tabellen unverändert.
- ENTSO-E-Download abgeschlossen: 303 Dateien. Zweiter Durchlauf:
  FIN 2015, GBR 2015, HUN 2018 über den Monats-Fallback (ok_monthwise),
  SVN 2023 ok, MLT 2021 no_data.

## Entscheidung 2: Stichprobe der Tagesdaten (10. Dez 2026)
- Keine einheitliche Länge erzwingen: dieselben Schätzungen laufen auf
  mehreren Stichproben (z. B. alle Länder mit ihren verfügbaren Tagen,
  balanciert, ohne kurze Reihen). Unterschiedliche Reihenlängen (HRV ab
  2019, BIH ab 2017, SRB ab Dez 2016, MKD ab Mai 2016, XKX nur 2021-22)
  sind deshalb kein Ausschlussgrund. Genaue Stichprobenliste beim
  Schätzschritt festlegen.
- CYP (ENTSO-E endet Juni 2022): soll in den Daten bleiben; der Nutzer
  sucht selbst eine alternative Tagesquelle (z. B. Netzbetreiber TSO
  Cyprus).

## Tageswetter gebaut (10. Dez 2026)
- 2_build/27_weather_daily.R -> weather_daily.rds (36 Länder, 2015-2024).
  HDD/CDD täglich aus dem t2m-Gitter, Gewicht je Zelle = C3S-Maske
  (Flächenanteil) x C3S-Bevölkerungsgewicht, normiert je Land.
- Prüfung: Tageswerte zum Monat summiert vs. monatliche C3S-HDD/CDD:
  Korrelation 1,000 in allen 36 Ländern, mittlere Abweichung < 0,1
  Gradtage (output/tables/checks/hdd_cdd_daily_vs_c3s.csv). Die
  Gewichtung entspricht damit der von C3S.
- 2_build/28_daily_panel.R -> daily_panel.rds: daily CI + Wetter + Preise/
  Grenzkosten + Ländervariablen (nur Joins; Krisenindikator und
  Stichprobe noch nicht).
- 17_entsoe_load_flows.py auf Monatsabfragen umgestellt (Jahresabfragen
  bekamen HTTP 599 und hingen in 60-s-Wiederholungen).

## Entscheidung 1: ENTSO-E "Other" -> Ember-Kategorien (10. Dez 2026)
- Befund (Jahresmittel 2017-19, Ember minus ENTSO-E je Brennstoff): ENTSO-E
  "Other" entspricht in den meisten Ländern genau der Lücke in einem
  Brennstoff, also Embers eigener Zuordnung. ITA 55,0 TWh = Gaslücke (KWK
  auf Gasbasis), SWE 8,5 TWh = Bioenergielücke, BEL/SVK/LVA/LTU/HUN/SRB =
  Lücke bei Other fossil. NLD (Ember nutzt CBS) ist gemischt.
  "Other renewable" = Other renewables in allen Ländern.
- Entscheidung: Ember folgen. ITA -> Gas, SWE -> Bioenergy, NLD aufgeteilt
  nach den positiven Lücken 2017-19 bei Gas, Kohle, Bioenergie, Other fossil,
  Other renewables (Gas 0,61, Steinkohle 0,13, Bio 0,12, Other ren. 0,09,
  Other fossil 0,05; Solar- und Windlücken nicht, die sind fehlende
  Kleinanlagen), alle anderen -> Other fossil.
- Wirkung auf die Monatsprüfung (mittlere Abweichung CI zu Ember):
  SWE +22 -> -0,1; ITA +46 -> +17 (Korrelation 0,925 -> 0,998);
  NLD +154 -> +71 g/kWh. Rest-NLD: ENTSO-E erfasst nur 91 % der
  Erzeugung (fehlende kleine Solar-/Windanlagen). MKD (+74) und AUT (+15)
  unverändert: nicht durch "Other" verursacht, Ursache offen.
- Code: 2_build/26_daily_ci.R, Abschnitt 3.

## Cap_i gebaut (10. Dez 2026)
- cap_dirty_share = (C0000 + P1000 + O4000 + SF_LF + SF_G3000 +
  SF_LF_G3000) / TOTAL, Eurostat nrg_inf_epc, Mittel 2017-19
  (Variable cap_dirty_share_pre). LF_G3000 (flüssig + Gas) nicht enthalten.
  Ölschiefer (EST) steckt in den SF-Kategorien.
- GBR und CHE aus ENTSO-E installierter Leistung (A68, 2017-19,
  1_download/18_entsoe_capacity.py), Flag cap_from_entsoe. GBR 0,110.
  CHE: ENTSO-E meldet nur Wasser und Kernkraft -> 0.
- Prüfung ENTSO-E vs. Eurostat für 31 Länder mit beiden: Korrelation 0,971,
  mittlere Differenz -0,004 (größte: HRV +0,13, CZE -0,12, MKD +0,11).
- Neu hoch: CYP 0,84 und MLT 0,81 (Ölkraftwerke). cor(G, Cap) = -0,04
  (alte Feststoffkapazität: -0,39). Alle übrigen Panelvariablen unverändert
  (all.equal TRUE). solid_cap_share_pre bleibt zum Vergleich.

## NLD: Solar und Wind aus NED.nl (11. Dez 2026)
- Befund: ENTSO-E meldet für NLD höchstens 0,5 TWh Solar pro Jahr
  (Ember/CBS bis 24,7 TWh) und etwa die Hälfte des Onshore-Winds.
  Kleinanlagen und Anlagen hinter dem Zähler melden nicht an TenneT.
  Ember nutzt für NLD CBS, nicht ENTSO-E. Folge: NLD-CI um 40-140 g/kWh
  zu hoch, und die Lücke wuchs mit dem Solarausbau genau in den
  Krisenjahren.
- Entscheidung: ENTSO-E-Solar, -Onshore- und -Offshore-Wind für NLD ab
  25. Jan 2016 durch NED.nl-Stundenwerte ersetzen, summiert auf
  UTC-Tage (1_download/19_ned_download.py). Davor (2015 bis 24. Jan 2016)
  Embers monatliche Lücke auf die Tage verteilt: Solar nach
  ERA5-Solarpotenzial, Wind nach ENTSO-E-Onshore-Tagesprofil.
- Prüfung NED gegen Ember (Jahressummen): Solar 2016-2023 innerhalb von
  0,6 TWh (2024: 22,2 vs. 24,7), Wind bis 2022 innerhalb von 0,5 TWh
  (2023/24: +2,7/+2,0).
- Wirkung (CI gegenüber Ember): 2016-19 jetzt -9 bis +6 g/kWh (vorher
  +27 bis +44); 2020-24 noch +33 bis +57, die Erzeugung liegt 2-17 % über
  Ember. Ursache: Die feste Aufteilung von "Other" (31-38 TWh/Jahr) auf
  Basis 2017-19 weist nach dem Kohleausstieg zu viel Kohle zu. 2015: -76
  (ENTSO-E fehlen ca. 15 TWh Kohle).
- OFFEN (Entscheidung A): die fossilen Mengen für NLD monatlich auf
  Ember/CBS skalieren?
- Code: 2_build/26_daily_ci.R, Abschnitt 3b.

## Last- und Flussdownload umgebaut (11. Dez 2026)
- Der alte Lauf hatte über Nacht nur ALB geladen (ALB ist nicht im
  Panel). Jetzt: nur die 33 Panel-Länder mit ENTSO-E-Erzeugung (ohne ALB,
  GBR, TUR, MLT). Flüsse je gerichteter Grenze einmal (176 Grenzen,
  Dateien flows_border/<VON>_<NACH>_<JAHR>.csv). 4 parallele Läufe,
  Request-Timeout 90 s (ohne Timeout hingen alle Läufe).

## Explorative Tests G x Cap (11. Dez 2026, NICHT die Hauptspezifikation)
- Skript: 4_analysis/40_explore_triple_interaction.R (nur Ausgabe auf der
  Konsole). Tägliche Daten, 34 Länder, Tag-FE + Land x Monat-FE, Wetter
  mit länderspezifischen Steigungen (HDD, CDD, Wind, Solar, Niederschlag
  am Tag, 30 und 90 Tage). Cluster nach Land.
- Rohvergleich 2x2 (Median G 0,11, Cap 0,19): kein Muster (DDD +5 g/kWh
  gegenüber 2017-19, -19 gegenüber 2021). Überlagert von Kohleausstieg,
  Dürre 2022 (MNE, MKD, BIH, BGR, ITA, HRV) und Frankreichs Atomkrise.
- CI ~ G x Cap x K: nahe null bei K = 2022 und K = Sep 2021-Mär 2023
  (+1,5 bzw. -2,9 g/kWh je 1 SD von G und Cap, SE ca. 15). Power:
  G x Cap variiert nur zwischen 34 Ländern, ein Effekt wäre erst ab ca.
  40 g/kWh sicher erkennbar.
- Mit dem Schalter gas_dearer statt K: Cap x Schalter +21 g/kWh je SD
  (t ca. 2). Der Schalter variiert über die Zeit und erfasst viele
  Episoden.
- Kohleanteil (Pp) ~ ... x Schalter: G x Cap x Schalter +2,6 (t 2,0),
  G x Schalter +2,8 (t 2,9), Cap x Schalter +2,8 (t 2,7). Erstes Signal
  im Sinne der Hypothese.
- Linearer Spread statt Schalter: kein Effekt bei keinem Ergebnismaß
  (Wechseln ist eine Schwelle; 2022 Spread im Mittel 104 EUR/MWh).
- Gasanteil steigt in der Krise bei hohem G x Cap (+2,8 Pp, t 2,8,
  K = Sep 21-Mär 23): ungeklärt.
- Vorsicht: 12 Varianten gerechnet (4 Zeitvariablen x 3 Ergebnisse).
  Hauptspezifikation in der Strategie-Sitzung festlegen, bevor weiter
  getestet wird.
- Wetter mit länderspezifischen Steigungen ändert die Koeffizienten kaum,
  wird aber für die Endspezifikation vorgeschlagen.

## Spillover: Wege 2 und 3 (11. Dez 2026)
- Begründung: Der Strommarkt ist gekoppelt. Ein gasabhängiges Land kann
  Kohlestrom importieren statt selbst zu wechseln. Die Erzeugungs-CI
  sieht den Effekt dann im Nachbarland. Das passt zu den Tests (Cap x
  Schalter wirkt, G allein kaum).
- Entscheidung:
  - Weg 2: konsumbasierte CI als zweites Hauptergebnis, neben der
    Erzeugungs-CI. Einfache Version: (eigene Emissionen + Importe x CI
    des direkten Nachbarn) / (Erzeugung + Importe). Transitflüsse werden
    nicht verfolgt (benannte Vereinfachung). Literatur (Flow Tracing /
    konsumbasierte Intensität) noch suchen.
  - Weg 3: Spillover-Analyse im Mechanismus-Kapitel. Gasabhängigkeit der
    Nachbarn = Mittel ihres G, gewichtet mit den Handelsanteilen
    2017-19 (vor dem Krieg, wie G und Cap). Frage: Fahren Länder mit Cap
    ihre Kohle stärker hoch, wenn ihre Nachbarn gasabhängig sind?
  - Weg 1 (Nettoimporte als Ergebnis) als einfacher Mechanismus-Check.
- Daten: Grenzflüsse (Download läuft). Bau, sobald sie da sind.
- Folge für den Umfang: Teil 2 (E x Krise) eher kurz halten. Abwägung in
  der Strategie-Sitzung.

## ENTSOG-Tagesflüsse doch laden (11. Dez 2026, revidiert 8. Dez)
- 8. Dez: Shift-Share mit täglichen ENTSOG-Flüssen als unverhältnismäßiger
  Umbau eingestuft (nur Ausblick). 11. Dez auf Wunsch revidiert: Der
  Download ist einfach (öffentliche API, kein Schlüssel).
- Zweck: (1) Teil 2 als Shift-Share, E_it = Russlandanteil vor dem Krieg x
  tägliche russische Liefermenge (Nord Stream, Yamal/Mallnow,
  Ukraine-Transit, TurkStream, Baltikum/Finnland): viele Episoden statt
  eines Sprungs. (2) Lieferstopps datieren (K_t). (3) Abbildungen.
- Nicht für G: G ist der Gasanteil der Stromerzeugung vor dem Krieg.
  Tägliche Gasflüsse reagieren auf den Stromsektor (endogen), und
  Transitflüsse zeigen nicht den Verbrauch im Land.
- Code: 1_download/20_entsog_flows.py (alle Punkte pro Monat in Seiten
  zu 1.000 Zeilen, danach gefiltert auf grenzüberschreitende Punkte, LNG
  und Produktion; der Punktfilter der API funktioniert nicht zuverlässig).

## ENTSOG-Paging-Fehler behoben, Downloads neu gestartet (12. Dez 2026)
- ENTSO-E Last/Flüsse: alle 4 Läufe brachen am 12. Dez um 02:00 ab
  (NameResolutionError, Internet weg). Neu gestartet; vorhandene Dateien
  werden übersprungen. Stand: Last 314/330, Flüsse 134/1.760 Grenz-Jahre.
- ENTSOG: meta.total gibt nur die Seitengröße (1.000) zurück, der Lauf
  hörte nach der ersten Seite auf (ca. 600 Zeilen, 18 von 264 Punkten je
  Monat). Kurze Seiten kommen auch mitten im Datenstrom vor (958 Zeilen bei
  Offset 1.000, Feb 2022). Jetzt: bis zur leeren Seite / 404 "No result
  found" blättern. Die 5 unvollständigen Monatsdateien wurden gelöscht.
  Nach dem Fix: 2021-12 mit 11.236 Zeilen, 177 Punkte.
- Neue Option --start (YYYY-MM): Monate vor dem 5-Jahres-Fenster der API
  (vor Dez 2021) liefern nur "archived" und werden übersprungen.
  Offen: 2015 bis Nov 2021 aus den TP Archives holen?

## Regionale Gaspreise (Hub-Preise) in den Datenteil (20. Dez 2026)
- Entscheidung des Nutzers: Die Hub-Spread-Idee vom 14. Dez wird jetzt in
  den Datenteil aufgenommen (gehört zu Preisen und Grenzkosten), bevor der
  Datenteil abgeschlossen wird.
- Begründung: Die Kernaussage ist, dass Gaspreise regional auseinanderliefen
  (Knappheit, Transportengpässe: LNG-Zugang, Interkonnektoren). Ein
  einheitlicher TTF-Preis für alle Länder unterstellt genau das weg.
- Folge: Gaspreis p_gas,it länderspezifisch -> MC_gas,it, Schalter und
  Spread länderspezifisch. TTF-Version bleibt als Robustheit (wie L&K).
- Noch offen (nacheinander entscheiden): (1) Quellen je Hub und Abdeckung
  2015-2024, (2) Zuordnung Land -> Hub für Länder ohne eigenen Hub,
  (3) Umgang mit Tagen ohne Notierung, (4) Rolle in der Schätzung
  (Hauptdesign vs. Erweiterung) und Endogenität des lokalen Preises
  (Instrument: Vorkriegs-Exposition x russische Lieferkürzung).
- Erste Einschätzung (aus dem Gedächtnis, zu prüfen): NBP und MIBGAS 2022
  deutlich unter TTF, PEG zeitweise; CEGH/THE meist nahe TTF. 2022 bliebe
  der binäre Schalter wohl fast überall 1; Unterschiede v. a. im Spread.

## Wirkungsgrade: L&K zuerst, jährlich (21. Dez 2026)
- Entscheidung des Nutzers: L&K ist Hauptquelle. Neue Regel je Land,
  Brennstoff und Jahr 2015-2024: (1) L&K Tabelle A2, Jahreswerte 2015-2024
  (CZE DEU IRL ITA NLD POL), wie bei L&K selbst; (2) sonst Eurostat, fest
  2017-19 (reine Stromkraftwerke, Abdeckung >= 50 % und >= 1 TWh/Jahr);
  (3) sonst Jahresmittel der sechs L&K-Länder (Gas 0,549-0,560,
  Steinkohle 0,408-0,423).
- Begründung: L&K-Werte sind kapazitätsgewichtete Ingenieurwerte (Platts x
  Tabelle A1) und ändern sich nur bei Zu- und Abgängen von Anlagen, nicht
  mit dem Einsatz; Jahreswerte sind daher nicht endogen. Eurostat misst den
  realisierten Betrieb und bleibt deshalb vorkriegs-fest.
- Ersetzt die Reihenfolge vom 7. Dez (Eurostat vor L&K, alles fest
  2017-19). Diese bleibt als Robustheit (rho_es_first, gas_dearer_esfirst).
- Quellen jetzt: Gas 6 L&K / 8 Eurostat / 22 L&K-Mittel; Steinkohle
  6 / 7 / 23 (36 Länder inkl. MLT). Tabelle A2 endet 2024: 2025 übernimmt
  die L&K-Werte von 2024 (Flag rho_carried; Werte ändern sich nur bei
  Anlagenzu- und -abgängen). Grenzkosten damit für alle Preistage
  2015-2025 (Wunsch des Nutzers: 2025 nicht streichen, sondern erweitern). Schalter-Übereinstimmung mit alter Reihenfolge 97,8 %,
  mit L&K-Mittel für alle 93,8 %. Anteil Gas teurer 2022: 98 % -> 99 %.
- Skripte: 2_build/23_efficiency.R, 25_marginal_costs.R; Tabellen
  tab_efficiency, tab_efficiency_vs_lk (39_daily_data_chapter.R).

## UK-CO2-Preis: UKA eingelesen (21. Dez 2026)
- Entscheidung des Nutzers: UK-CO2-Preis aufnehmen; täglich statt ICAP
  (ICAP nur wöchentlich/Auktionen). Quelle: investing.com, ICE UKA
  Front Month (UKAc1), GBP/t, 19 Mai 2021 - 31 Dez 2025, 1.168 Handelstage,
  vom Nutzer heruntergeladen. Achtung: Datumsformat TT/MM/JJJJ.
- 24_prices.R: uka_gbp_t, gbp_per_eur (EZB), uka_eur_t = GBP/t / (GBP je EUR);
  Vortrag nur ab dem ersten Kurs, vor 19 Mai 2021 NA.
- Schweiz: kein eigener Preis. CHE hat ab 2016 keine fossile Erzeugung,
  CH-ETS seit 2020 mit EU-ETS verknüpft -> EUA.
- Entschieden (21. Dez): GBR bis 31.12.2020 EUA (Übergangsphase, EU-Recht
  gilt; Quelle des Nutzers). 1.1.-18.5.2021: EUA als Näherung (UK-ETS gilt,
  aber noch kein Marktpreis); Robustheit ohne GBR in diesem Zeitraum.
- Carbon Price Support (21. Dez): Sätze vom Nutzer geprüft, HMRC
  Environmental Taxes Bulletin, Tabelle 3 (Stand 31.3.2026, PDF im
  Rohdatenordner): 9,55 GBP/t ab 1.4.2014, 18,08 ab 1.4.2015, 18,00 ab
  1.4.2016 (keine spätere Änderung). Gilt nur in Großbritannien; GBR-Daten
  (NESO) = Großbritannien ohne Nordirland. Umrechnung mit EZB-Tageskurs.
- Umsetzung 25_marginal_costs.R: p_co2 = EUA für alle außer GBR; GBR =
  (EUA bis 18.5.2021, dann UKA) + CPS. EUA-für-alle als Spalten *_eua.
- Noch offen: GBR-Preis im Hauptdesign (so umgesetzt, Vorschlag) oder nur
  Robustheit (L&K: EUA für alle). Nachgelagert (29, 37, 39) noch nicht neu
  gerechnet.
- Länder außerhalb des EU-ETS (21. Dez, Entscheidung des Nutzers): kein
  CO2-Preis (p_co2 = 0), Grenzkosten nur über den Brennstoffpreis.
  Zuordnung über ets_periods (00_setup.R): BIH, MKD, MNE, SRB, TUR, XKX
  ganze Periode; CHE vor 2020 (keine fossile Erzeugung ab 2016). Nationale
  Systeme (z. B. Montenegro) bewusst nicht berücksichtigt. Robustheit
  *_eua: EUA für alle.

## Hub-Preise: Databento geprüft (21. Dez 2026)
- Kostenlose Metadaten-Prüfung (1_download/21_databento_metadata.py,
  output/tables/checks/databento_metadata.csv): NDEX.IMPACT und IFEU.IMPACT
  erst ab 23.12.2018. 2015-2018 fehlt, Vorkriegsbasis 2017-2019 nur teilweise.
- Tagesbalken (ohlcv-1d) nur an Handelstagen: CEGH 43, PEG 142 Tage in
  2019-2025 -> unbrauchbar; Settlement-Preise (statistics) wären nötig
  (ca. 17 USD für THE, PSV, CEGH, PEG, NBP).
- Entscheidung des Nutzers: vorerst nicht kaufen; Nutzer sucht eine andere
  Quelle mit Abdeckung ab 2015. Databento bleibt Rückfalloption ab 2019.
- Entscheidung des Nutzers (21. Dez): regionale Gaspreise nur als Fokus auf
  die Krise (2022), wo die Hub-Abstände groß sind und Daten verfügbar sind.
  Hauptanalyse bleibt TTF 2015-2025. Offen: genaues Fenster, Quelle (Databento
  Settlement vs. SAP für GBR), Produkt (Front Month vs. Spot), Iberische
  Ausnahme (Gaspreis für Strom in ESP/PRT gedeckelt 15.6.2022-31.12.2023).
- UK SAP (National Gas, "SAP, Actual Day", p/kWh) vom Nutzer geladen:
  nur 20.12.2021-31.12.2025, täglich lückenlos.

## Hub-Preise: Databento geladen, Abdeckung geprüft (21. Dez 2026)
- Download 1_download/22_databento_hubs.py (Freiguthaben des Nutzers,
  20,32 USD): Front Month (.c.0), Settlement-Preise (statistics, stat_type 3),
  23.12.2018-31.12.2025; THE (GNM), PSV (IGA), CEGH (AVM), PEG, NBP (GWM).
  Rohdaten unverändert in raw_dir/07. Fuel and Carbon Prices/databento/full.
- Abdeckung: THE, PSV, NBP ab 26.12.2018, CEGH ab 5.8.2019, je jeder
  Handelstag, keine Lücke > 4 Tage. PEG erst ab 20.6.2022 und Lücke
  13.2.-22.6.2023 (93 Handelstage fehlen).
- NBP in Pence/Therm -> EUR/MWh: /100 /0,0293071 / (GBP je EUR).
- Prüfen: was ist GNM vor Okt 2021 (THE existiert erst seit 1.10.2021)?

## Hub-Preise: drei Versionen (22. Dez 2026)
- Entscheidung des Nutzers: Gaspreis in drei Versionen.
  (1) TTF Front Month für alle Länder, 2015-2025 (Hauptanalyse, wie L&K).
  (2) Hubs Front Month (Databento: THE, PSV, CEGH, PEG, NBP); übrige
      Länder bekommen ihren zugeordneten Hub; Krisenfenster.
  (3) Hubs Day-ahead für so viele Hubs wie möglich (PVB/MIBGAS, UK SAP,
      ggf. PL/HU); Krisenfenster.
- Prioritäten: ZTP (BEL) entfällt, BEL bekommt TTF (ZTP lief eng mit TTF).
  PVB (ESP, PRT) am wichtigsten (2022 deutlich unter TTF, gasreich,
  Iberische Ausnahme). PL, HU nachrangig (liefen mit THE bzw. CEGH);
  nur falls günstig verfügbar.
- Offen: Version 3 braucht Day-ahead auch für TTF, THE, PSV, CEGH (sonst
  Produktmischung); Kandidat: ICE-Endex-Tageskontrakte auf Databento
  (TTL, TGP, PSL, AVL; Zuordnung zu Hubs noch prüfen, kleiner Kauf). PEG
  Day-ahead: keine freie Quelle bekannt. Länderzuordnung, Fenster,
  Iberische Ausnahme, fehlende Notierungstage weiter offen.

## Hub-Preise: Day-ahead auf Databento geprüft (22. Dez 2026)
- Testdownload Juni 2022 (0,03 USD, Freiguthaben, Zustimmung des Nutzers),
  1_download/23_databento_dayahead.py, Rohdaten in
  raw_dir/07. Fuel and Carbon Prices/databento/dayahead_test.
- Zuordnung (ICE-Produktseiten, Preise passen zu den Front-Month-Reihen,
  Korrelation >= 0,98): TFE = TTF Daily (physisch, ab 2019), TTL = TTF Daily
  Financial ICIS (ab Ende 2020), TGP = THE Daily (physisch, ab Frühjahr 2022),
  TGN = THE Daily Financial ICIS (ab Frühjahr 2022), PSL = PSV Daily
  Financial ICIS (ab Frühjahr 2022), AVL = CEGH Daily (physisch, ab Aug 2021).
- Juni 2022: PSV und CEGH Day-ahead meist 1-5 EUR/MWh über TTF, THE fast
  gleich TTF. Physisch und ICIS weichen nur an einzelnen Tagen ab.
- Vollständiger Download (2019-2025, kontinuierlich) kostet ca. 1,55 USD;
  noch nicht gemacht (Zustimmung des Nutzers nötig).
- Einschränkung: THE- und PSV-Day-ahead erst ab Frühjahr 2022, CEGH ab
  Aug 2021; Version 3 deckt daher den Anlauf und März 2022 nicht ab.
- Vollständiger Download erledigt (22. Dez, 1,63 USD, Zustimmung des Nutzers):
  raw_dir/.../databento/dayahead_full. Settlement-Abdeckung (Handelstage,
  keine Lücke > 5 Tage): TFE 24.12.2018-31.12.2025 (1.809 Tage), TTL ab
  7.12.2020, AVL ab 15.11.2021, TGP/TGN/PSL ab 9.5.2022, alle bis 31.12.2025.
  Noch nicht in 24_prices.R eingelesen.

## Hub-Preise: Version 3 gestrichen, PVB Month-ahead (22. Dez 2026)
- Entscheidung des Nutzers: Version 3 (Day-ahead) entfällt. Begründung im
  Text: Day-ahead-Kontrakte der meisten Hubs auf ICE erst ab Mai 2022
  gelistet; Handel davor v. a. auf EEX/PEGAS (kostenpflichtig). Es bleiben
  (1) TTF Front Month für alle (Hauptanalyse) und (2) Hubs Front Month.
- Day-ahead-Rohdaten (Databento, 1,63 USD) bleiben im Rohdatenordner.
- Spanien/Portugal: PVB Month-ahead von MIBGAS (Produkt GMAES, laut
  Gemini-Recherche des Nutzers in den Jahresdateien MIBGAS_Data_YYYY.xlsx,
  Blatt "Trading Data PVB&VTP"; ungeprüft). Nutzer lädt die Dateien.
  Zu prüfen: Abdeckung/Liquidität, Preisfeld (Last Price vs. Daily
  Reference Price), Rollierung. Rückfall: PVB Day-ahead als Ausnahme.
- Weiter offen: PEG-Lücken in Version 2 (Vorschlag: FRA dann TTF mit Flag,
  Robustheit ohne FRA), Länderzuordnung, Iberische Ausnahme, Krisenfenster.

## PVB Month-ahead (MIBGAS) geprüft (22. Dez 2026)
- Nutzer hat MIBGAS-Jahresdateien geladen: raw_dir/07. Fuel and Carbon
  Prices/Spanish (2015-2020 .xlsx, 2021-2025 .csv).
- Produkt GMAES (PVB Month-ahead, Lieferung im Folgemonat) vorhanden.
  Formate verschieden: xlsx (Blatt "Trading Data"/"Trading Data PVB") mit
  Daily Reference Price, Last Daily Price, Volumen; csv nur eine Spalte
  "MIBGAS Daily Price" (Definition noch unklar).
- Abdeckung: 2016 35, 2017 117 Tage mit Preis (illiquide); ab 2018
  242-255 Tage; 2021-2025 1.262 von 1.284 Handelstagen mit Preis.
- Plausibel: 2022 PVB im Mittel 28 EUR/MWh unter TTF Front Month
  (investing.com), an 97 % der Tage darunter; Q3 2022 -60. 2021, 2023-2025
  nahe TTF (Korrelation 0,99-1,00).
- Offen: Definition des csv-Preises (Reference vs. Last); Rollierung
  (GMAES handelt bis Monatsende, ICE-Front-Month rollt früher).
- Nachtrag (22. Dez): Nutzer hat 2021-2025 auch als .xlsx geladen. Der
  csv-Preis "MIBGAS Daily Price" ist der Last Price (2021: 232 von 237 Tagen
  gleich, 2024: 256/256, 2025: 255/256) und gleich dem EOD Price, wo es den
  gibt (EOD nur 1.6.2021-2023; 2022: 257/258, 2023: 255/255). EOD und Last
  sind also praktisch dieselbe Reihe.
- Vorschlag (noch nicht entschieden): Last Price durchgehend (2018-2020
  "Last Daily Price" aus xlsx, mehr Tage als Reference Price; 2021-2025
  Last Price/EOD). Am nächsten an der ICE-Settlement-Logik (Tagesschluss).
- Entschieden (22. Dez, Nutzer): PVB-Preis = Last Price durchgehend
  (2018-2020 "Last Daily Price" aus xlsx, 2021-2025 Last Price/EOD).

## Land -> Hub: Flussregel, Basis 2021 (22. Dez 2026)
- Entscheidung des Nutzers: Zuordnung über das Gasnetz statt Luftlinie
  (Luftlinie ergab Fehlzuordnungen ohne Leitung, z. B. Westbalkan -> PSV,
  und knappe Gleichstände). Basisjahr 2021 (Netz zu Krisenbeginn, mit
  TurkStream ab 2020, TAP ab Nov 2020, LNG Krk 2021); 2017-19 als Vergleich.
- Regel: (1) eigener Hub; (2) integrierte Marktzone (BEL, LUX -> TTF,
  PRT -> PVB); (3) sonst größte Pipelinequelle unter europäischen Ländern
  (gas_pair_flows_monthly.rds), rückwärts verfolgt bis zu einem Hubland;
  LNG -> TTF; Importe von außerhalb (RUS, BLR, UKR, NOR, DZA, AZE, ...)
  ausgelassen (kein Hubpreis); Kreis -> nächstgrößte eigene Quelle.
- Ergebnis 2021: TTF: NLD BEL LUX LTU LVA EST FIN POL TUR HRV ROU BGR SRB
  MKD; THE: DEU CZE SVK DNK SWE CHE; CEGH: AUT HUN SVN (GRC); PSV: ITA;
  PEG: FRA; NBP: GBR IRL; PVB: ESP PRT. CYP, MNE, XKX ohne Gasnetz.
  2017-19 abweichend nur HRV ROU BGR SRB MKD (-> CEGH).
- Offen: GRC (2021 CEGH nur über 4-%-Kette BGR > ROU > HUN > AUT):
  Mindestanteil je Schritt (-> TTF) oder PSV über TAP. BIH, NOR fehlen in
  den Paarflüssen (Vorschlag BIH wie SRB -> TTF, NOR -> TTF).
  Schwächen für den Text: Bruttoflüsse enthalten Transit; Anteile beziehen
  sich nur auf europäische Importe.
- Entschieden (22. Dez, Nutzer): Mindestanteil 10 % je Kettenschritt
  (Anteil an den europäischen Importen). Ergebnis: nur GRC ändert sich
  (CEGH -> TTF über LNG 43 %); alle anderen Zuordnungen 2021 unverändert
  (LVA/EST bleiben TTF, Kette über den Rückfall). GRC = PSV (über TAP) als
  Robustheit. BIH -> TTF (wie SRB), NOR -> TTF (Vorschlag, fehlen in den
  Paarflüssen).

## Iberische Ausnahme (RDL 10/2022) geprüft (22. Dez 2026)
- Recherche des Nutzers (KI-Zusammenfassung, Quellen dort: RDL 10/2022
  BOE-A-2022-7843, Art. 2.1 b und 3.1; DL 33/2022 PT; RDL 3/2023;
  RDL 17/2022): Kohlekraftwerke sind anspruchsberechtigt; ein einheitlicher
  Betrag Y = max(0, (P_GN - P_RGN)/0,55) je MWh_el für alle berechtigten
  Anlagen (Gas und Kohle). Damit hebt sich Y in der Differenz
  MC_gas - MC_kohle auf: Schalter und Spread unverändert, nur Niveaus
  verzerrt. Kraft-Wärme-Kopplung erst ab RDL 17/2022 (Sep 2022) einbezogen.
  Deckel: 40 EUR/MWh Jun-Dez 2022, +5 je Monat (Jan 45, Feb 50), ab März
  2023 55 bis 65 im Dez 2023.
- Eigene Prüfung mit MIBGAS-Blatt PGN_RD_10_2022 (P_GN täglich, 15.6.2022-
  1.1.2024): P_GN über dem Deckel bis 26.2.2023; März-Dez 2023 max. 51,67
  < 55, also nie bindend. Mittleres Y: Jun 2022 130, Aug 222, Okt 39,
  Dez 113, Jan 2023 28, Feb 5 EUR/MWh_el.
- Vorschlag: Hauptspezifikation ohne Anpassung (Schalter/Spread exakt
  unverändert, solange MC nicht bei 0 abgeschnitten wird); im Text
  erwähnen; Robustheit ohne ESP/PRT 15.6.2022-26.2.2023. Nicht entschieden.
- Primärquelle (BOE-Text Art. 2-3) vor dem Zitieren selbst prüfen.
- Krisenfenster für Version 2: vom Nutzer vertagt (22. Dez). Hubpreise
  werden über die volle verfügbare Periode gebaut; das Fenster wird erst in
  der Schätzung gesetzt.

## Hub-Preise in die Pipeline gebaut (22. Dez 2026)
- Neu: 2_build/24a_hub_settlements.py (Databento-Settlements -> data/
  processed/hub_settlements.csv; finaler Settlement-Wert je Handelstag),
  2_build/24b_hub_prices.R (hub_prices_daily.rds: TTF investing.com,
  THE/PSV/CEGH/PEG/NBP Databento, PVB MIBGAS GMAES Last Price ab 2018;
  Vortrag <= 7 Tage, längere Lücken NA), 2_build/24c_hub_assignment.R
  (hub_assignment.rds, Flussregel Basis 2021, 10 %).
- 25_marginal_costs.R: neue Spalten hub, p_gas_hub, mc_gas_hub,
  spread_hub, gas_dearer_hub, hub_ttf_fallback, the_pre_merger,
  iberian_cap_binding. Ohne Hubpreis -> TTF (Flag).
- 2022, Anteil Tage Gas teurer (TTF -> Hub): NBP-Länder 0,92 -> 0,74,
  PVB-Länder 0,96 -> 0,81, PEG 0,89 -> 0,86 (47 % TTF-Rückfall), übrige ~1.
- 29_daily_panel (119.936 x 85), 37 und 39 neu gerechnet (enthält auch die
  CO2-Preis-Änderungen vom 21. Dez).
- Vorläufig gesetzt, vom Nutzer noch zu bestätigen: Vortrag max. 7 Tage,
  PVB-Start 2018, TTF-Rückfall bei fehlendem Hubpreis, THE vor Okt 2021
  behalten (Flag), keine Anpassung für die Iberische Ausnahme (Flag).
- Deskriptive (22. Dez): 3_describe/41_hub_prices.R -> Abbildungen
  hub_minus_ttf, mc_gas_diff_2022; Tabelle tab_hub_mc_diff (+ NOTES.md);
  checks/hub_mc_diff_country_year.csv. 2022 MC-Gas Hub minus TTF:
  ESP -56, PRT -50, IRL -50, GBR -49, FRA -36 (nur PEG-Tage), ITA 0,
  THE-Länder +2, CEGH-Länder +3 EUR/MWh_el. Einzelne Tagesspitzen (z. B.
  PVB Jan 2022, THE Okt 2022) vermutlich Rollierungsunterschiede.

## Nachfrage GBR und TUR, LUX-Grenzflüsse (22./29. Dez 2026)
- Neu: 1_download/24_gbr_tur_demand.py. GBR: NESO Historic Demand Data
  2015-2025 (roh: 08. ENTSO-E/neso_demand), Last = ND + Embedded Wind +
  Embedded Solar (vorläufig; gleiche Basis wie NESO-Erzeugung inkl.
  dezentraler Einspeisung; nur Großbritannien). TUR: EPİAŞ rt-cons (ab
  1.1.2016) -> load/TUR_YYYY.csv; uecm (Abrechnungsverbrauch, auch 2015) nur
  roh zum Vergleich (Wahl offen). TUR 2015: keine Nachfrage.
- 17_entsoe_load_flows.py: Option --borders (mit --extra). DE<->LU
  2017-2024 vollständig (2015-16 keine ENTSO-E-Daten). BE<->LU, FR<->LU
  nicht geladen (Download am 22. Dez wegen Schlafmodus/Speichermangel
  abgebrochen; optional, kleine Flüsse).
- 28, 29 neu gerechnet. Vergleich mit Ember (TWh): GBR Nachfrage 0,85-0,90
  von Ember (UK inkl. NI; wie GBR-Erzeugung ~0,88); TUR 0,96-0,97 (2018-20),
  1,00 (2021-24); LUX Nettoimporte 2021-24 ca. 0,7-0,8 von Ember (fehlende
  BE/FR-Grenzen).
- Auffällig, älter, offen: LUX-Last 2018 3,9 vs 5,1 TWh (ENTSO-E
  unvollständig); GBR-Nettoimporte 2021-24 über Ember (z. B. 2023 26,7 vs
  16,9), vermutlich Behandlung NI/IE-Flüsse (GB vs UK).

## Entscheidungen Preise/Nachfrage bestätigt (29. Dez 2026)
- Vom Nutzer bestätigt (vorläufige Werte vom 22. Dez gelten): (1) Vortrag
  Hubpreise max. 7 Tage, sonst TTF mit Flag; (2) PVB ab 2018; (3) THE vor
  Okt 2021 behalten (Flag the_pre_merger); (4) siehe unten; (5) GBR-Nachfrage
  = ND + Embedded Wind + Embedded Solar (NESO-Schätzwerte, gleiche Basis wie
  NESO-Erzeugung); (6) TUR 2015 ohne Nachfrage (rt-cons ab 2016);
  (7) GBR-CO2-Preis im Hauptdesign = (EUA bis 18.5.2021, dann UKA) + CPS,
  wie in der UK-Literatur (z. B. Abrell, Kosch & Rausch 2022, JEEM);
  EUA für alle (L&K) als Robustheit.
- Iberische Ausnahme (Nutzer: kontrollieren): Haupt = Dummy
  iberian_cap_binding (ESP, PRT, 15.6.2022-26.2.2023) als Kontrolle;
  Robustheit = (b) stetige Kompensation iberian_comp_eur_mwh =
  max(0, (P_GN - P_RGN)/0,55), neu in 24b_hub_prices.R Abschnitt 6 /
  25_marginal_costs.R (Mittel 106 EUR/MWh_el an 242 Tagen; 30 Tage im
  Zeitraum mit 0), (c) ESP/PRT im Zeitraum weglassen. Preise selbst nicht
  angepasst. Panel 119.936 x 86.
- Hinweis: NESO-Datei enthält Flüsse je Interkonnektor (IFA, IFA2, BritNed,
  Moyle, East-West, Nemo, NSL, ElecLink, Viking, Greenlink): Option, GBR-
  Nettoimporte direkt aus NESO zu bilden (Abweichung zu Ember 2021-24).
- GBR-Nettoimporte geprüft (29. Dez): Summe der NESO-Interkonnektorflüsse
  (halbstündlich, MW x 0,5 h, positiv = Import nach GB) vs. ENTSO-E-Version
  im Panel vs. Ember (TWh): 2021 24,9 / 25,7 / 18,8; 2022 -4,2 / -3,8 / 2,2;
  2023 23,4 / 26,7 / 16,9; 2024 33,3 / 33,1 / 23,4. NESO und ENTSO-E
  stimmen überein; Ember (UK) weicht ab. 2022 Nettoexport passt zur bekannten
  Lage (GB 2022 Nettoexporteur, v. a. nach Frankreich). Ember-UK-Werte daher
  nicht als Maßstab; Moyle (GB-NI) gehört für GB zu den Grenzflüssen.
  Vorschlag: GBR-Nettoimporte aus NESO (gleiche Quelle wie Nachfrage und
  Erzeugung), ENTSO-E als Prüfung. Nicht entschieden.

## Datenteil abgeschlossen bis auf CYP (29. Dez 2026)
- CHE: kein Gaskraftwerkseinsatz -> G = 0 und E = 0 korrekt (Nutzer).
- GBR-Nettoimporte aus NESO (Nutzer): 28_daily_load_flows.R Abschnitt 3b
  ersetzt alle Grenzflüsse mit GBR durch die NESO-Interkonnektorflüsse
  (IFA, IFA2, ElecLink -> FRA; BritNed -> NLD; Nemo -> BEL; NSL -> NOR;
  Viking -> DNK; Moyle, East-West, Greenlink -> IRL). Damit auch die Flüsse
  der Nachbarn mit GB und der konsumbasierte CI aus derselben Quelle.
- Krisenfenster: Schätzentscheidung, nicht Datenteil (Nutzer) -> später.
- JKM/Newcastle als Instrumente: außerhalb des Rahmens, gestrichen (Nutzer).
- CYP: Nutzer sucht eine Datenbank.
- GBR-Nettoimporte aus NESO umgesetzt und geprüft (29. Dez): 2015-2024
  vollständig (NESO-Datumsformat 2023 "01-Jan-23" korrigiert, Prüfung je
  Jahr eingebaut). 2023: NESO 23,4 vs ENTSO-E 26,6 TWh, übrige Jahre <= 1,4.
- CYP (Entscheidung des Nutzers, 29. Dez): ENTSO-E meldet für Zypern nur Öl
  und Wind an Land (kein Solar, keine Biomasse), 24.7.2015-9.6.2022, danach
  keine Erzeugung (API am 29. Dez geprüft; Last weiter vorhanden). Daher
  Ember-Monatswerte als Rückfall: 29_daily_panel.R setzt für CYP jeden Tag
  2015-2024 auf den Ember-Monats-CI (Erzeugung = Monatssumme / Tage im Monat,
  Emissionen = CI x Erzeugung), Flag ci_ember_monthly. Robustheit:
  Leave-one-out ohne CYP. Im Text nur die Fakten zur Meldelage nennen (keine
  Vermutung über Gründe). Panel 121.169 x 87.
