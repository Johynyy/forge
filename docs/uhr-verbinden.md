# Apple Watch mit Xcode 27 verbinden

Ab Xcode 27 und watchOS 27 koppelt man die Uhr **direkt** mit dem Mac. Von selbst taucht sie in Xcode nicht auf.
Der **Entwicklermodus** erscheint auf der Uhr erst, wenn man das Koppeln gestartet hat.

## Koppeln

1. Mac, iPhone und Uhr im selben WLAN, Uhr am Handgelenk und entsperrt, Xcode offen.

2. Device Hub öffnen: Xcode → Open Developer Tool → Device Hub (oder im Ziel-Menü «Manage Devices…»).

3. Oben links **+** → **Pair Nearby Device…** → oben **Apple Watch** wählen. Fenster offen lassen.
   Fragt der Mac, ob er Geräte im Netzwerk suchen darf: **Erlauben**.

4. Auf der Uhr erscheint der Mac. Wenn nicht: Einstellungen → Datenschutz & Sicherheit → Entwicklermodus
   → mit dem Mac koppeln.

5. Mac auswählen, koppeln, Code eingeben (er steht auf dem Mac oder auf der Uhr).

6. Entwicklermodus auf der Uhr einschalten → Neustart → bestätigen.

## App installieren

1. In Xcode oben **ForgeWatch** und als Ziel die Uhr wählen → ▶. Die Uhr dabei wach und entsperrt lassen;
   das erste Mal kann es lange dauern.

2. Nach einem watchOS-Update die Uhr neu koppeln.

## Wenn es nicht klappt (der Reihe nach)

1. Uhr neu starten und das Koppeln wiederholen.

2. iPhone **ganz ausschalten**, nur Uhr und Mac anlassen, nochmals koppeln. Danach iPhone wieder einschalten.

3. Bluetooth am iPhone in den **Einstellungen** ausschalten (nicht im Kontrollzentrum), nochmals koppeln.

4. Alle drei Geräte in einen persönlichen Hotspot oder ein 2,4-GHz-WLAN nehmen.

5. iPhone und Uhr auf denselben Stand (z. B. beide 27.2.1) bringen.

6. Bildschirmzeit-Beschränkungen der Uhr durch die Person, die sie verwaltet, kurz ausschalten lassen (Vermutung, nicht belegt).

7. Letzter Ausweg: Uhr vom iPhone trennen und neu koppeln.

Sobald die Uhr in der Liste steht: **nicht** auf «Unpair» drücken.

## Quellen

- Apple: [Device Hub](https://developer.apple.com/documentation/xcode/managing-your-simulated-and-physical-devices-in-device-hub),
  [Entwicklermodus](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device),
  [Xcode 27 Release Notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes),
  [WWDC26-Video](https://developer.apple.com/videos/play/wwdc2026/260/)
- Erfahrungsberichte (nicht von Apple): [watchos27-pairing-bug](https://github.com/kisnner26/watchos27-pairing-bug/blob/main/docs/community-findings.md)
