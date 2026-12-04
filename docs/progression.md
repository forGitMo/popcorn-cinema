# Fortschritt und Werte

Alle Zahlen stehen in `scripts/upgrades.gd` (Upgrades), `scripts/machines.gd`
(Stationen) und `scripts/laundry.gd` (Wäsche). Hier die Übersicht zum Balancing.

## Wäsche

Preis an der Ausgabe = Grundpreis (Kundschaft) × Art × Zustand.

| Zustand | Faktor |
|---|---|
| schmutzig | wird nicht angenommen |
| nass (gewaschen) | ×1 |
| trocken | ×2 |
| gebügelt | ×3 |
| gefaltet | ×5 |

| Art | Faktor | ab Kundschaft |
|---|---|---|
| Socke | ×1 | Start |
| T-Shirt | ×1,5 | Start |
| Hose | ×2 | Zeitungsanzeige |
| Hemd | ×3 | Radiowerbung |
| Abendkleid | ×5 | Weltweite Kampagne |

## Stationen (Bau-Modus, Taste B)

| Station | Preis | nimmt | Zeit pro Stück | gleichzeitig | Strom |
|---|---|---|---|---|---|
| Förderband | 10 $ | alles | 1 Feld/s (Upgrade) | 3 | – |
| Waschbecken | 60 $ | schmutzig | 3 s Handarbeit | 1 | – |
| Wäscheleine | 50 $ | nass | 18 s | 4 | – |
| Waschmaschine | 250 $ | schmutzig | 8 s | 2 | 2 kW |
| Trockner | 500 $ | nass | 8 s | 2 | 3 kW |
| Bügelbrett | 120 $ | trocken | 2,5 s Handarbeit | 1 | – |
| Bügelpresse | 1.500 $ | trocken | 6 s | 2 | 2 kW |
| Falttisch | 250 $ | gebügelt | 2 s Handarbeit | 1 | – |
| Faltmaschine | 4.000 $ | gebügelt | 5 s | 2 | 2 kW |
| Annahme (weitere) | 1.500 $ | – | Kundschaft | 8 warten | – |
| Ausgabe (weitere) | 500 $ | alles außer schmutzig | sofort | – | – |

Strom zählt nur für Maschinen, die gerade etwas zu tun haben. Ist der Bedarf größer als
der Anschluss, laufen alle Maschinen im selben Verhältnis langsamer; ohne Anschluss
stehen sie. Abreißen gibt den halben Preis zurück. Annahme und Ausgabe vom Start lassen
sich nicht abreißen.

## Upgrades (Büro)

| Linie | Stufen (Preis) |
|---|---|
| Tragen | Zwei Arme 2 → Wäschekorb 5 (40 $) → Wäschewagen 10 (600 $) → Rollcontainer 20 (5.000 $) |
| Handarbeit | Kernseife ×1 → Waschbrett ×1,8 (60 $) → Wurzelbürste ×3 (500 $) → Turbo-Schrubber ×5 (4.000 $) |
| Kundschaft | Nachbarschaft alle 6 s, 5 $ → Flyer 4 s, 8 $ (100 $) → Zeitungsanzeige 2,5 s, 14 $ (900 $) → Radiowerbung 1,5 s, 25 $ (7.000 $) → TV-Spot 0,8 s, 40 $ (45.000 $) → Weltweite Kampagne 0,4 s, 70 $ (300.000 $) |
| Strom | 0 kW → Hausanschluss 5 kW (150 $) → Starkstrom 15 kW (1.500 $) → Dieselgenerator 40 kW (12.000 $) → Solardach 100 kW (80.000 $) → Mini-Kraftwerk 300 kW (300.000 $) |
| Förderbänder | ×1 → ×1,8 (400 $) → ×3 (3.500 $) → ×5 (25.000 $) |
| Maschinen | ×1 → ×1,5 (1.000 $) → ×2,2 (8.000 $) → ×3,5 (50.000 $) → ×6 (250.000 $) |
| Gebäude | Waschsalon 12 × 10 → Hinterhof-Anbau 16 × 12 (800 $) → Lagerhalle 22 × 16 (6.000 $) → Großwäscherei 30 × 20 (40.000 $) → Wäscherei-Imperium 40 × 26 (250.000 $) |

Alles zusammen kostet rund 1,4 Mio. $. Die Leiste oben im Bild („Saubere Klamotten für
die Welt“) zeigt den Anteil gekaufter Stufen. Bei 100 % läuft das Abschluss-Video
(`scripts/cutscene.gd`), danach der Abspann mit Statistik; man kann weiterspielen.
