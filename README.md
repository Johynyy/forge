# FORGE – Training & Ernährung auf iPhone und Apple Watch

Eigene Fitness-App für Muskelaufbau: Trainingsplan A/B/C, 280 Übungen, automatische Steigerung,
Bestwerte, Muskel-Übersicht, Ernährung, Körper-Check. Die Watch-App misst
Puls und Kalorien und funktioniert ohne Handy.

## Neue Version holen (Update)

1. Terminal: `cd ~/Developer/forge && git checkout -- . && git pull`
2. Xcode öffnen, iPhone anschliessen → **▶︎**. Deine Daten in der App bleiben erhalten.

## Einmalige Einrichtung

1. **Xcode** aus dem Mac App Store installieren.
2. In Xcode: **Clone…** → `https://github.com/Johynyy/forge.git`.
3. Xcode → Einstellungen → **Accounts** → Apple-ID hinzufügen.
4. Links oben auf das blaue **Forge** klicken.
5. Das Team ist im Projekt fest eingetragen. Nur wer FORGE mit einer **anderen** Apple-ID baut,
   muss unter TARGETS bei allen Targets **Signing & Capabilities → Team** ändern und `FORGE_BUNDLE_ID` anpassen.
6. iPhone per Kabel verbinden, auf iPhone und Uhr den **Entwicklermodus** einschalten
   (Einstellungen → Datenschutz & Sicherheit → Entwicklermodus).
7. Oben dein iPhone als Ziel wählen → **▶︎**.
8. iPhone: Einstellungen → Allgemein → **VPN & Geräteverwaltung** → deiner Apple-ID **vertrauen**.
9. In FORGE: Apple Health erlauben.

## Trainingsplan und Steigerung

- Montag Tag A, Mittwoch Tag B, Freitag Tag C. Fällt ein Tag aus, kommt einfach der nächste Buchstabe.
- Schaffst du in allen Sätzen die obere Wiederholungszahl, schlägt FORGE nächstes Mal mehr Gewicht vor.
- Der Plan steht in `Shared/SamplePlans.swift`. Ändert er sich dort, muss `AppData.currentPlanVersion` um 1 steigen.

## Daten und Sicherung

- Alles liegt in `forge-data.json` auf dem iPhone. Vor einer Planumstellung legt FORGE eine Kopie an, die nie überschrieben wird,
  dazu jeden Tag eine automatische Kopie. Beides steht unter **Profil → Datensicherung**.

## Alle 7 Tage erneuern (ca. 1 Minute)

Mit einer gratis Apple-ID läuft die App 7 Tage. FORGE erinnert dich einen Tag vorher.
Mac öffnen → iPhone verbinden → in Xcode **▶︎**. Daten bleiben erhalten.

## Apple Watch

Uhr zum ersten Mal mit dem Mac verbinden: [docs/uhr-verbinden.md](docs/uhr-verbinden.md)

- Training: Uhr → FORGE → Plan → **Start**. Gewicht/Wdh antippen und mit der **Krone** ändern → ✓.
- Pause startet automatisch, am Ende vibriert die Uhr.
- Übungsname antippen: Animation der Ausführung und Muskeln.
- Finger nach rechts wischen: Puls, Zeit, Kalorien, Beenden. Nach links: Übungsliste.
- **Zifferblatt:** Zifferblatt lange drücken → Bearbeiten → Komplikationen → **FORGE**.

## Essen mit Claude eintragen

Foto an Claude in der iPhone-App schicken: Claude legt eine Erinnerung an, FORGE trägt sie ein. Oder Link `forge://essen?...` antippen. Details: [docs/essen-mit-claude.md](docs/essen-mit-claude.md)

## Hinweise

- Übungsbilder: «Free Exercise DB» (github.com/yuhonas/free-exercise-db), gemeinfrei (Unlicense).
  Jede Zuordnung wurde einzeln geprüft.
- Von Claude geschätzte Kalorien sind ungefähre Werte.
- Körperfotos bleiben nur auf dem iPhone.
- Muskelformen: «react-native-body-highlighter» (github.com/HichamELBSI/react-native-body-highlighter), MIT License, © 2022 ELABBASSI Hicham.
- `scripts/gen_pbxproj.py` erzeugt die Xcode-Projektdatei.
- Bei jedem Push prüft GitHub die Logik (`Tests/`) und fotografiert jeden Bildschirm (`scripts/screenshots.sh`).
