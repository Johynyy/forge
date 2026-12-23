import Foundation

// Prüft die Logik der App im Simulator. Vorher hat `altdaten.swift` eine Datei der alten Version geschrieben.

var failures = 0, checks = 0
func check(_ ok: Bool, _ what: String) {
    checks += 1
    if ok { print("ok      \(what)") } else { failures += 1; print("FEHLER  \(what)") }
}
func equal<T: Equatable>(_ a: T, _ b: T, _ what: String) { check(a == b, a == b ? what : "\(what): \(a) statt \(b)") }
func wait(_ s: Double = 1) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }
func sets(_ kg: Double, _ reps: [Int]) -> [LoggedSet] { reps.map { LoggedSet(weight: kg, reps: $0) } }

// MARK: 1. Umstellung

let before = try! Data(contentsOf: Storage.main)
let old = AppData.read(Storage.main)!
equal(old.planVersion, 0, "alte Datei hat keine Planversion")
check(old.logs.count == 9, "alte Datei hat 9 Trainings")

var store = AppStore()
wait()
equal(store.plans.map(\.name), ["Tag A", "Tag B", "Tag C"], "neuer Plan ist aktiv")
equal(store.logs, old.logs, "alle Trainings unverändert")
equal(store.body, old.body, "Körpergewicht unverändert")
equal(store.foods, old.foods, "Ernährung unverändert")
equal(store.water, old.water, "Wasser unverändert")
equal(store.settings.surplus, 550, "eigene Einstellungen bleiben")
equal(store.settings.birthYear, 2000, "Geburtsjahr bleibt")
equal(store.settings.trainingDays, [2, 4, 6], "Trainingstage Mo, Mi, Fr")
equal(try? Data(contentsOf: Storage.beforeNewPlan), before, "Sicherung ist Byte für Byte die alte Datei")
check(Storage.backups().contains { $0.title == "Vor dem neuen Plan" && $0.workouts == 9 }, "Sicherung steht in der Liste")
equal(store.plans[0].exercises[2].note, "Sitz 5", "Notiz zur Brustpresse wandert mit")
equal(store.history(for: "beinpresse").last?.maxWeight, 120, "Rekord Beinpresse bleibt")
equal(AppData.read(Storage.main)?.planVersion, AppData.currentPlanVersion, "Umstellung ist gespeichert")

// Zweiter Start: nichts wird nochmals umgestellt.
store.plans[0].exercises[0].note = "Griff aussen"
store.flush()
store = AppStore()
wait()
equal(store.plans[0].exercises[0].note, "Griff aussen", "eigene Änderung bleibt nach Neustart")
equal(store.logs.count, 9, "Neustart: Trainings nicht doppelt")
equal(try? Data(contentsOf: Storage.beforeNewPlan), before, "Sicherung wird nicht überschrieben")

// MARK: 2. Planinhalt

let expected: [[(String, Int, Int, Int, Int?, Int)]] = [
    [("Latzug zur Brust (breit)", 3, 8, 12, 90, 120), ("Beinpresse", 3, 10, 12, 90, 120), ("Brustpresse (Maschine)", 3, 8, 12, 90, 120),
     ("Seitheben (Maschine)", 4, 12, 15, nil, 60), ("Trizeps-Pushdown (Kabel)", 3, 10, 12, nil, 60), ("Bizeps-Curls (Kabel)", 3, 10, 12, nil, 60),
     ("Wadenheben (Beinpresse)", 2, 12, 15, nil, 60)],
    [("Rudern (Maschine)", 3, 8, 12, 90, 120), ("Schrägbank-Brustpresse", 3, 8, 12, 90, 120), ("Beinbeuger-Maschine", 3, 10, 12, nil, 90),
     ("Seitheben Kabel (einarmig)", 3, 12, 15, nil, 60), ("Butterfly Reverse", 3, 12, 15, nil, 60), ("Hammer Curls (Seil)", 3, 10, 12, nil, 60),
     ("Rückenstrecker", 2, 12, 15, nil, 60)],
    [("Latzug eng (V-Griff)", 3, 8, 12, 90, 120), ("Dip-Maschine (sitzend)", 3, 8, 12, nil, 90), ("Beinstrecker-Maschine", 3, 10, 12, nil, 60),
     ("Seitheben (Maschine)", 3, 12, 15, nil, 60), ("Butterfly (Maschine)", 3, 10, 15, nil, 60), ("Beinbeuger-Maschine", 2, 10, 12, nil, 60),
     ("Bauch-Crunches (Maschine)", 2, 12, 15, nil, 60)]
]
for (plan, want) in zip(store.plans, expected) {
    equal(plan.exercises.count, want.count, "\(plan.name): \(want.count) Übungen")
    for (pe, w) in zip(plan.exercises, want) {
        let got = "\(store.exerciseName(pe.exerciseId)) \(pe.sets)x\(pe.repMin)-\(pe.repMax) \(pe.restMin.map { "\($0)-" } ?? "")\(pe.restSeconds)s"
        equal(got, "\(w.0) \(w.1)x\(w.2)-\(w.3) \(w.4.map { "\($0)-" } ?? "")\(w.5)s", "\(plan.name) \(w.0)")
    }
}
check(store.plans[1].exercises[3].perSide == true, "Seitheben Kabel zählt pro Seite")

// MARK: 3. Reihenfolge A, B, C

equal(store.nextPlan?.name, "Tag A", "nach dem alten Plan geht es mit A los")
func train(_ i: Int, daysAgo: Double, _ exercises: [LoggedExercise] = []) {
    let start = Date().addingTimeInterval(-daysAgo * 86400)
    store.addLog(WorkoutLog(planId: store.plans[i].id, planName: store.plans[i].name, start: start, end: start.addingTimeInterval(3000), exercises: exercises, source: "phone"))
}
train(0, daysAgo: 2.9); equal(store.nextPlan?.name, "Tag B", "nach A kommt B")
train(1, daysAgo: 2.8); equal(store.nextPlan?.name, "Tag C", "nach B kommt C")
train(2, daysAgo: 2.7); equal(store.nextPlan?.name, "Tag A", "nach C kommt A")
train(0, daysAgo: 2.6); equal(store.nextPlan?.name, "Tag B", "Tage ausgelassen: trotzdem B, kein Buchstabe übersprungen")

// MARK: 4. Mehr Gewicht

let latzug = store.plans[0].exercises[0], lat = store.exercise(latzug.exerciseId)
func suggest(_ s: [LoggedSet], planned: Int? = 3, feeling: String? = nil) -> SetSuggestion? {
    Progression.suggest(planExercise: latzug, exercise: lat, last: LoggedExercise(exerciseId: latzug.exerciseId, sets: s, plannedSets: planned), feeling: feeling)
}
let inc = latzug.increment ?? lat!.equipment.defaultIncrement
check(suggest(sets(50, [12, 12, 12])) == SetSuggestion(weight: 50 + inc, reps: 8, increased: true), "3x12 geschafft: +\(inc) kg, wieder ab 8")
check(suggest(sets(50, [12, 12, 12]), feeling: "schwer")?.increased == true, "gilt auch, wenn es schwer war")
check(suggest(sets(50, [12, 12, 11]))?.increased == false, "12, 12, 11: Gewicht bleibt")
check(suggest(sets(50, [12, 12]))?.increased == false, "nur 2 von 3 Sätzen: Gewicht bleibt")
check(suggest(sets(50, [15, 13, 12]))?.weight == 50 + inc, "mehr als die obere Zahl zählt auch")
equal(suggest(sets(50, [10, 9, 8]))?.reps, 9, "Ziel ist eine Wiederholung mehr")
check(store.suggestion(for: store.plans[0].exercises[1])?.weight == 125, "Beinpresse: aus dem alten Training 3x12 mit 120 kg werden 125 kg")
let curl2 = store.plans[2].exercises[5]
check(Progression.suggest(planExercise: curl2, exercise: store.exercise(curl2.exerciseId),
                          last: LoggedExercise(exerciseId: curl2.exerciseId, sets: sets(40, [12, 12]), plannedSets: 2))?.increased == true, "Tag C mit 2 Sätzen: 2x12 reicht")

// MARK: 5. Training durchspielen

let m = WorkoutSessionModel(plan: store.plans[0], custom: [], last: store.lastByExercise)
equal(m.totalSets, 21, "Tag A hat 21 Sätze")
m.setWeight(60, exercise: 0, set: 0)
equal(m.exercises[0].sets.map(\.weight), [60, 60, 60], "Gewicht gilt für alle folgenden Sätze")
m.setReps(12, exercise: 0, set: 0)
m.complete(exercise: 0, set: 0)
check(abs((m.restEnd?.timeIntervalSinceNow ?? 0) - 120) < 1, "Pause 120 s")
check(abs((m.restReady?.timeIntervalSinceNow ?? 0) - 90) < 1, "weiter ab 90 s")
equal(m.currentSet, 1, "nächster Satz ist dran")
m.setWeight(65, exercise: 0, set: 1)
equal(m.exercises[0].sets.map(\.weight), [60, 65, 65], "erledigter Satz bleibt, folgende ändern mit")
let saved = try! JSONDecoder.forge.decode(WorkoutSessionModel.Snapshot.self, from: JSONEncoder.forge.encode(m.snapshot))
let resumed = WorkoutSessionModel(snapshot: saved)
equal(resumed.exercises, m.exercises, "unterbrochenes Training geht am gleichen Ort weiter")
equal(resumed.currentSet, 1, "… beim gleichen Satz")
while !m.isFinished { m.complete(exercise: m.currentExercise, set: m.currentSet) }
check(m.exercises.allSatisfy(\.isDone), "alle Sätze erledigt")
let log = m.makeLog(end: Date(), avgHR: nil, maxHR: nil, energy: nil, source: "phone")
equal(log.workSetCount, 21, "gespeichert: 21 Sätze")
equal(log.exercises.first?.plannedSets, 3, "geplante Sätze werden mitgespeichert")
store.keepActiveWorkout(resumed.snapshot)
store.flush()
check(AppStore().activeWorkout?.doneSets == 1, "angefangenes Training überlebt einen Neustart der App")
let n = store.logs.count
check(store.saveUnfinishedWorkout() != nil && store.logs.count == n + 1 && store.activeWorkout == nil, "angefangenes Training kann gespeichert werden")

var ss = store.plans[0]; ss.exercises[4].supersetWithNext = true
let sm = WorkoutSessionModel(plan: ss, custom: [], last: [:])
sm.jump(toExercise: 4); sm.complete(exercise: 4, set: 0)
check(sm.currentExercise == 5 && sm.restEnd == nil, "Supersatz: ohne Pause zur Partnerübung")
sm.complete(exercise: 5, set: 0)
check(sm.currentExercise == 4 && sm.restEnd != nil, "Supersatz: Pause nach der Runde")

// Früheren Satz löschen: der gewählte Satz bleibt gewählt.
let del = WorkoutSessionModel(plan: SamplePlans.all[0], custom: [], last: [:])
del.addSet(to: 0); del.complete(exercise: 0, set: 0); del.currentSet = 2
let chosen = del.currentDraftSet?.id
del.removeSet(exercise: 0, set: 0)
equal(del.currentDraftSet?.id, chosen, "früheren Satz löschen: der gewählte Satz bleibt gewählt")

// MARK: 6. Backup und kaputte Datei

store.flush()
let count = store.logs.count
let file = store.makeBackupFile()!
store.logs = []
store.flush()
_ = try! store.restoreBackup(from: file)
equal(store.logs.count, count, "Backup laden bringt alle Trainings zurück")
_ = try! store.restoreBackup(from: Storage.beforeNewPlan)
check(store.logs.count == 9 && store.plans.map(\.name) == ["Tag A", "Tag B", "Tag C"], "alte Sicherung laden: Trainings zurück, neuer Plan bleibt")
let garbage = Storage.folder.appendingPathComponent("kaputt.json")
try! Data("x".utf8).write(to: garbage)
check((try? store.restoreBackup(from: garbage)) == nil && store.logs.count == 9, "kaputtes Backup ändert nichts")
check(!Storage.backups().contains { $0.id == Storage.main.lastPathComponent }, "Hauptdatei steht nicht als Sicherung in der Liste")

// Die Tageskopie ist von heute früh, danach kommt noch ein Training dazu.
var extra = store.logs[0]
extra.id = UUID()
store.logs.append(extra)
store.flush()
try! Data("{ kaputt".utf8).write(to: Storage.main)
let rescued = AppStore()
wait()
equal(rescued.logs.count, 10, "beschädigte Datei: alle Trainings aus der Tageskopie, auch das von heute")
rescued.flush()

// Datei ist genau beim Update beschädigt: gerettet wird der alte Stand, und in die Sicherung kommt kein Müll.
try! FileManager.default.removeItem(at: Storage.beforeNewPlan)
for b in Storage.backups() { try! FileManager.default.removeItem(at: b.url) }
try! before.write(to: Storage.folder.appendingPathComponent("forge-auto-1.json"))
try! Data("{ kaputt".utf8).write(to: Storage.main)
let updated = AppStore()
wait()
check(updated.logs == old.logs && updated.plans.map(\.name) == ["Tag A", "Tag B", "Tag C"], "beschädigt beim Update: Trainings gerettet, neuer Plan da")
equal(AppData.read(Storage.beforeNewPlan)?.logs.count, 9, "beschädigt beim Update: Sicherung vor dem Plan ist lesbar")
updated.flush()

// Datei noch gesperrt (nach einem Neustart des iPhones), und die Uhr schickt schon ein Training.
let parked = Storage.folder.appendingPathComponent("geparkt")
try! FileManager.default.moveItem(at: Storage.main, to: parked)
try! FileManager.default.createDirectory(at: Storage.main, withIntermediateDirectories: false) // da, aber nicht lesbar
let locked = AppStore()
var fromWatch = updated.logs[0]
fromWatch.id = UUID()
locked.addLog(fromWatch)
try! FileManager.default.removeItem(at: Storage.main)
try! FileManager.default.moveItem(at: parked, to: Storage.main)
locked.load(); locked.flush()
check(locked.logs.count == updated.logs.count + 1 && AppData.read(Storage.main)?.logs.contains(fromWatch) == true,
      "Training von der Uhr geht nicht verloren, wenn das iPhone noch gesperrt ist")

// MARK: 7. Kleinigkeiten

equal(Fmt.weight(52.5), "52.5", "Gewicht mit Komma"); equal(Fmt.weight(60), "60", "Gewicht ohne Komma")
check(FoodImport.parse(text: "Link: forge://essen?titel=Pasta&mahlzeit=abend&item=Spaghetti;440;15;86;3;150")?.total.kcal == 440, "Essen-Link wird gelesen")
let line = FoodImport.parse(reminder: "FORGE 650;35;25;70 Reis mit Rind", notes: nil)
check(line?.title == "Reis mit Rind" && line?.total == Macros(kcal: 650, protein: 35, carbs: 70, fat: 25), "Erinnerung von Claude: Zahlen in der richtigen Reihenfolge")
equal(FoodImport.parse(reminder: "Forge: Znüni 300; 12; 8,5; 40", notes: nil)?.title, "Znüni", "Erinnerung: Name davor, Leerzeichen und Komma sind erlaubt")
equal(FoodImport.parse(reminder: "FORGE Pasta", notes: "forge://essen?titel=Pasta&item=Spaghetti;440;15;86;3;150&item=Sauce;200;9;12;13")?.items.count, 2, "Erinnerung: Link in der Notiz mit einzelnen Lebensmitteln")
check(FoodImport.parse(reminder: "Milch kaufen 1;2;3;4", notes: nil) == nil && FoodImport.parse(reminder: "FORGE auf dem Mac erneuern", notes: nil) == nil, "Andere Erinnerungen bleiben unberührt")
let noon = Calendar.current.date(bySettingHour: 12, minute: 30, second: 0, of: Date().addingTimeInterval(-86400))!
let yesterday = line!.entry(due: noon, created: Date())
check(yesterday.date == noon && yesterday.meal == .mittag, "Erinnerung mit Zeitpunkt gestern Mittag landet dort")
let made = Date().addingTimeInterval(-60)
equal(line!.entry(due: Date().addingTimeInterval(3600), created: made).date, made, "Fälligkeit in der Zukunft: es zählt, wann sie entstand")
equal(FoodImport.parse(reminder: "FORGE 1'200;60;40;130 Raclette", notes: nil)?.total.kcal, 1200, "Erinnerung: 1'200 kcal werden nicht zu 200")
equal(FoodImport.parse(reminder: "FORGE 1.200;60;40;130 Raclette", notes: nil)?.total.kcal, 1200, "Erinnerung: 1.200 kcal werden nicht zu 1.2")
equal(FoodImport.parse(reminder: "FORGE 75;0;8;0 Butter zum Reis", notes: "Nachtrag, 10 g")?.total.fat, 8, "Erinnerung: Nachtrag mit Nullen wird gelesen")
let skillLink = FoodImport.parse(text: "forge://essen?titel=Reis%20mit%20Rind&item=Reis;260;5;57;1;200&item=Rind;270;30;0;16;120")
check(skillLink?.title == "Reis mit Rind" && skillLink?.items.count == 2 && skillLink?.total.kcal == 530 && skillLink?.total.fat == 17 && skillLink?.total.carbs == 57,
      "Link aus dem Essens-Skill: Fett und Kohlenhydrate nicht vertauscht")
var dayOnly = Calendar.current.dateComponents([.year, .month, .day], from: noon)
equal(FoodImport.mealTime(dayOnly, created: Date()).map { Calendar.current.component(.hour, from: $0) }, 12, "Fälligkeit gestern ohne Uhrzeit: Mittag statt Mitternacht")
dayOnly = Calendar.current.dateComponents([.year, .month, .day], from: made)
equal(FoodImport.mealTime(dayOnly, created: made), made, "Fälligkeit heute ohne Uhrzeit: es zählt, wann sie entstand")
let store2 = updated.foods.count
updated.saveFood(yesterday); updated.flush(); wait()
check(updated.foods.count == store2 + 1 && AppData.read(Storage.main)?.foods.contains(yesterday) == true, "Mahlzeit von Claude ist gespeichert")
equal(WorkoutPlan.letter("Tag C"), "C", "Buchstabe aus dem Namen")
let demo = DemoData.logs(for: SamplePlans.all)
check(!demo.isEmpty && demo.allSatisfy { !$0.exercises.isEmpty }, "Beispieldaten für Screenshots")

print("\n\(checks - failures) von \(checks) Prüfungen bestanden")
exit(failures == 0 ? 0 : 1)
