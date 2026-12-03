# FORGE – Training auf iPhone & Apple Watch

Eigene Fitness-App: Trainingspläne, über 280 Übungen, Sätze/Gewicht/Pausen, Progression,
Rekorde, Muskel-Übersicht. Die Watch-App misst Puls und Kalorien und funktioniert ohne Handy.

## Einmalige Einrichtung (ca. 20–30 Minuten)

1. **Xcode installieren**: Mac App Store → „Xcode“ → Laden (gratis, gross: ca. 10 GB).

2. **Code herunterladen**: Auf der GitHub-Seite dieses Projekts → grüner Knopf **Code** → **Download ZIP** → entpacken.

3. **Projekt öffnen**: Doppelklick auf `Forge.xcodeproj`.

4. **Apple-ID hinzufügen**: Xcode → Einstellungen (⌘,) → **Accounts** → **+** → Apple ID → anmelden.

5. **Team wählen** (für beide Teile der App):
   - Links oben auf das blaue Projekt „Forge“ klicken.
   - Unter TARGETS **Forge** wählen → Reiter **Signing & Capabilities** → bei **Team** deinen Namen „(Personal Team)“ wählen.
   - Dasselbe für **ForgeWatch**.
   - Falls rot steht „Bundle Identifier nicht verfügbar“: Im Reiter **Build Settings** nach `FORGE_BUNDLE_ID` suchen und die Endung ändern (z. B. `ch.forgefit.app.k7q3` → `ch.forgefit.app.jk42`).

6. **Entwicklermodus einschalten**:
   - iPhone per Kabel an den Mac anschliessen, „Vertrauen“ tippen.
   - iPhone: Einstellungen → Datenschutz & Sicherheit → **Entwicklermodus** → ein → Neustart.
   - Apple Watch: Einstellungen → Datenschutz & Sicherheit → **Entwicklermodus** → ein (erscheint erst, nachdem das iPhone einmal mit Xcode verbunden war).

7. **Installieren**: Oben in Xcode als Ziel **Forge** und dein iPhone wählen → ▶︎ drücken.

8. **Entwickler vertrauen** (nur beim ersten Mal): iPhone → Einstellungen → Allgemein → **VPN & Geräteverwaltung** → deine Apple-ID → **Vertrauen**.

9. **Watch-App**: Sie wird normalerweise automatisch mitinstalliert. Falls nicht: Watch-App auf dem iPhone → ganz unten bei „Verfügbare Apps“ → FORGE → **Installieren**.

10. **Apple Health erlauben**: Beim ersten Öffnen (iPhone und Uhr) alles erlauben, damit Puls und Kalorien funktionieren.

## Alle 7 Tage erneuern (ca. 1 Minute)

Mit einer gratis Apple-ID läuft die App 7 Tage. FORGE erinnert dich einen Tag vorher.

1. Mac öffnen, iPhone per Kabel verbinden.

2. Xcode → `Forge.xcodeproj` → ▶︎ drücken.

Deine Daten bleiben dabei erhalten.

## Training ohne Handy

1. Auf der Uhr FORGE öffnen → Plan antippen → **Start**.

2. Gewicht oder Wdh. antippen → mit der **Krone** einstellen → ✓.

3. Die Pause startet automatisch, am Ende vibriert die Uhr.

4. Finger nach rechts wischen: Puls, Zeit, Kalorien, Beenden. Finger nach links wischen: Übungsliste.

5. Das Training landet in Apple Health und wird ans iPhone geschickt, sobald es wieder in der Nähe ist.
