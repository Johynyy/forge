import Foundation

// Wird zusammen mit dem Code der ALTEN App-Version (vor dem neuen Plan) übersetzt.
// Schreibt genau die Datei, die auf dem iPhone liegt, bevor das Update kommt.

let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
// Nie echte Daten überschreiben: nur in einem leeren Test-Ordner starten.
guard !FileManager.default.fileExists(atPath: folder.appendingPathComponent("forge-data.json").path) else {
    print("Abbruch: In \(folder.path) liegen schon FORGE-Daten.")
    exit(2)
}
try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

let store = AppStore()
let day = 86400.0
func sets(_ kg: Double, _ reps: [Int]) -> [LoggedSet] { reps.map { LoggedSet(weight: kg, reps: $0) } }

for n in 0..<9 {
    let plan = store.plans[n % store.plans.count]
    let start = Date().addingTimeInterval(-Double(30 - n * 3) * day)
    var exercises = plan.exercises.prefix(4).map { LoggedExercise(exerciseId: $0.exerciseId, sets: sets(20 + Double(n), [10, 9, 8])) }
    if n == 8 {
        exercises.append(LoggedExercise(exerciseId: "beinpresse", sets: sets(120, [12, 12, 12])))
        exercises.append(LoggedExercise(exerciseId: "butterfly-maschine", sets: sets(35, [15, 14, 12])))
    }
    store.logs.append(WorkoutLog(planId: plan.id, planName: plan.name, start: start, end: start.addingTimeInterval(3600),
                                 exercises: exercises, avgHeartRate: 121, maxHeartRate: 160, activeEnergy: 350, source: "phone"))
}
store.body = [BodyEntry(date: Date().addingTimeInterval(-20 * day), weight: 66.5, arm: 31, waist: nil), BodyEntry(date: Date(), weight: 67.2, arm: nil, waist: nil)]
store.foods = [FoodEntry(date: Date(), meal: .mittag, title: "Pasta", items: [FoodItem(name: "Pasta", grams: 300, macros: Macros(kcal: 500, protein: 18, carbs: 90, fat: 6))])]
store.water["2026-12-01"] = 1750
store.settings.surplus = 550
store.settings.birthYear = 2000
// Eigene Notiz an einer Übung, die auch im neuen Plan vorkommt.
var noted = false
for p in store.plans.indices {
    for e in store.plans[p].exercises.indices where store.plans[p].exercises[e].exerciseId == "brustpresse-maschine" {
        store.plans[p].exercises[e].note = "Sitz 5"
        noted = true
    }
}
if !noted { store.plans[0].exercises[0].exerciseId = "brustpresse-maschine"; store.plans[0].exercises[0].note = "Sitz 5" }
RunLoop.main.run(until: Date().addingTimeInterval(3))
let size = (try? Data(contentsOf: folder.appendingPathComponent("forge-data.json")))?.count ?? 0
print("Alte Datei: \(size) Bytes, \(store.logs.count) Trainings, Pläne: \(store.plans.map(\.name))")
exit(size > 1000 ? 0 : 1)
