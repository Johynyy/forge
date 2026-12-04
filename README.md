# FORGE – Training & Ernährung auf iPhone und Apple Watch

Eigene Fitness-App für Muskelaufbau (Hardgainer): Trainingspläne, 280 Übungen, Progression,
Rekorde, Muskel-Übersicht, Ernährung mit KI (Foto/Text), Körper-Check. Die Watch-App misst
Puls und Kalorien und funktioniert ohne Handy.

## Neue Version holen (Update)

1. Xcode öffnen → Menü **Integrate → Pull…** → **Pull**.
   - Meldet Xcode, dass lokale Änderungen im Weg sind: zuerst **Integrate → Discard All Changes…**
     (verwirft nur deine Team-Auswahl, nicht deine App-Daten), dann Pull.
2. Falls nötig, bei allen Targets das Team wählen (siehe Einrichtung, Schritt 5).
3. iPhone anschliessen → **▶︎**. Deine Daten in der App bleiben erhalten.

## Einmalige Einrichtung

1. **Xcode** aus dem Mac App Store installieren.
2. In Xcode: **Clone…** → `https://github.com/Johynyy/forge.git`.
3. Xcode → Einstellungen → **Accounts** → Apple-ID hinzufügen.
4. Links oben auf das blaue **Forge** klicken.
5. Unter TARGETS bei **Forge**, **ForgeWatch** und **ForgeWatchWidget**: Reiter **Signing & Capabilities** →
   **Team** = dein Name (Personal Team).
6. iPhone per Kabel verbinden, auf iPhone und Uhr den **Entwicklermodus** einschalten
   (Einstellungen → Datenschutz & Sicherheit → Entwicklermodus).
7. Oben dein iPhone als Ziel wählen → **▶︎**.
8. iPhone: Einstellungen → Allgemein → **VPN & Geräteverwaltung** → deiner Apple-ID **vertrauen**.
9. In FORGE: Apple Health erlauben. Unter **Profil → Ernährung & KI** den Gemini-Schlüssel eintragen
   (gratis: aistudio.google.com/apikey) und **Speichern & testen**.

## Alle 7 Tage erneuern (ca. 1 Minute)

Mit einer gratis Apple-ID läuft die App 7 Tage. FORGE erinnert dich einen Tag vorher.
Mac öffnen → iPhone verbinden → in Xcode **▶︎**. Daten bleiben erhalten.

## Apple Watch

- Training: Uhr → FORGE → Plan → **Start**. Gewicht/Wdh antippen und mit der **Krone** ändern → ✓.
- Pause startet automatisch, am Ende vibriert die Uhr.
- Übungsname antippen: Animation der Ausführung und Muskeln.
- Finger nach rechts wischen: Puls, Zeit, Kalorien, Beenden. Nach links: Übungsliste.
- **Zifferblatt:** Zifferblatt lange drücken → Bearbeiten → Komplikationen → **FORGE**.

## Hinweise

- Übungsbilder: «Free Exercise DB» (github.com/yuhonas/free-exercise-db), gemeinfrei (Unlicense).
  Jede Zuordnung wurde einzeln geprüft.
- KI-Schätzungen von Kalorien und Körperfett sind ungefähre Werte.
- Körperfotos bleiben nur auf dem iPhone.
- `scripts/gen_pbxproj.py` erzeugt die Xcode-Projektdatei.
