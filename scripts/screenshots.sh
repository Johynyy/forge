#!/bin/bash
# Fotografiert jeden Bildschirm im Simulator (mit Beispieldaten).
# Aufruf: scripts/screenshots.sh <Simulator-UDID> <Forge.app> <Zielordner> <dunkel|hell1|hell2>
set -uo pipefail
UDID=$1; APP=$2; OUT=$3; SET=$4
mkdir -p "$OUT"
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 || true
xcrun simctl install "$UDID" "$APP"
BID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP/Info.plist")
FOOD="forge://essen?titel=Pasta%20Bolognese&mahlzeit=abend&sicher=mittel&item=Spaghetti;440;15;86;3;150&item=Bolognese-Sauce;260;16;9;18;180&item=Parmesan;40;4;0;3;10"

shot() { # Name, Startargumente …
  local name=$1; shift
  for attempt in 1 2 3; do
    xcrun simctl terminate "$UDID" "$BID" 2>/dev/null || true
    sleep 1
    xcrun simctl launch "$UDID" "$BID" -demoData YES "$@" >/dev/null
    sleep "${PAUSE:-7}"
    # Erst alles lesen, dann suchen: „grep -q“ in der Pipe bricht simctl ab, und pipefail meldet das als Fehler.
    local running; running=$(xcrun simctl spawn "$UDID" launchctl list)
    if [[ "$running" == *"UIKitApplication:$BID"* ]]; then
      xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null 2>&1 && echo "ok $name" && return
    fi
    echo "App lief nicht: $name (Versuch $attempt)"
  done
}

if [ "$SET" = dunkel ]; then
xcrun simctl ui "$UDID" appearance dark; sleep 3
PAUSE=15 shot d01-heute -startTab 0
shot d02-heute-unten -startTab 0 -demoScroll 720
shot d03-training -startTab 1
shot d04-ernaehrung -startTab 2
shot d05-fortschritt -startTab 3
shot d06-fortschritt-2 -startTab 3 -demoScroll 720
shot d07-profil -startTab 4
shot d10-check-in -demoCheckIn YES
shot d11-satz -demoWorkout YES
shot d12-satz-mitte -demoWorkout YES -demoSets 1
shot d13-pause -demoWorkout YES -demoSets 1 -demoRest YES
shot d14-supersatz -demoWorkout YES -demoSuperset YES -demoSets 1
shot d15-uebersicht -demoWorkout YES -demoSets 5 -demoOverview YES
shot d16-fertig -demoWorkout YES -demoSets 40 -demoSummary YES
shot d17-alle-saetze -demoWorkout YES -demoSets 40
shot d18-offen -demoUnfinished YES
fi

[ "$SET" = dunkel ] || { xcrun simctl ui "$UDID" appearance light; sleep 3; }
if [ "$SET" = hell1 ]; then
PAUSE=15 shot h01-heute -startTab 0
shot h02-heute-unten -startTab 0 -demoScroll 720
shot h03-training -startTab 1
shot h03-training-unten -startTab 1 -demoScroll 600
shot h04-plan -startTab 1 -demoPlan YES
shot h05-plan-unten -startTab 1 -demoPlan YES -demoScroll 700
shot h06-plan-bearbeiten -startTab 1 -demoEditor YES
shot h07-bibliothek -startTab 1 -demoLibrary YES
shot h08-info -startTab 1 -demoInfo YES
shot h09-info-unten -startTab 1 -demoInfo YES -demoScroll 600
shot h10-satz -demoWorkout YES -demoSets 1
shot h11-pause -demoWorkout YES -demoSets 1 -demoRest YES
shot h12-fertig -demoWorkout YES -demoSets 40 -demoSummary YES
shot h20-ernaehrung -startTab 2
shot h21-ernaehrung-2 -startTab 2 -demoScroll 620
shot h22-ernaehrung-3 -startTab 2 -demoScroll 1300
shot h23-essen -startTab 2 -demoAddFood YES
shot h24-essen-unten -startTab 2 -demoAddFood YES -demoScroll 500
shot h25-essen-link -startTab 2 -demoFoodLink "$FOOD"
shot h26-essen-aendern -startTab 2 -demoEditFood YES
fi
if [ "$SET" = hell2 ]; then
PAUSE=15 shot h30-fortschritt -startTab 3
shot h31-fortschritt-2 -startTab 3 -demoScroll 720
shot h32-fortschritt-3 -startTab 3 -demoScroll 1440
shot h33-fortschritt-4 -startTab 3 -demoScroll 2160
shot h34-muskeln -startTab 3 -demoStats muscles
shot h35-bestwerte -startTab 3 -demoStats records
shot h36-alle-trainings -startTab 3 -demoStats workouts
shot h37-uebung -startTab 3 -demoStats exercise
shot h38-ein-training -startTab 3 -demoStats workout
shot h39-bericht -demoReport YES
shot h40-bericht-unten -demoReport YES -demoScroll 620
shot h50-profil -startTab 4
shot h51-profil-unten -startTab 4 -demoScroll 420
shot h52-gewicht -startTab 4 -demoBodyEntry YES
shot h53-eintraege -startTab 4 -demoProfile entries
shot h54-koerper -startTab 4 -demoProfile scans
shot h55-koerper-neu -startTab 4 -demoProfile scans -demoNewScan YES
shot h56-einst-training -startTab 4 -demoProfile training
shot h57-einst-essen -startTab 4 -demoProfile food
shot h58-einst-health -startTab 4 -demoProfile health
shot h59-einst-backup -startTab 4 -demoProfile backup
shot h60-einst-app -startTab 4 -demoProfile app
shot h70-leer-heute -demoEmpty YES -startTab 0
shot h71-leer-fortschritt -demoEmpty YES -startTab 3

# Grosse Schrift aus den iPhone-Einstellungen
xcrun simctl ui "$UDID" content_size extra-extra-extra-large; sleep 3
shot g01-heute -startTab 0
shot g02-satz -demoWorkout YES -demoSets 1
shot g03-pause -demoWorkout YES -demoSets 1 -demoRest YES
shot g04-ernaehrung -startTab 2
xcrun simctl ui "$UDID" content_size large
fi
ls "$OUT" | wc -l
