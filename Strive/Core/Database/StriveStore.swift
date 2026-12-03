import Foundation

// Everything the app shows from the training/nutrition database, loaded together and kept in memory.
@MainActor
final class StriveStore: ObservableObject {
    @Published private(set) var profile: Profile?
    @Published private(set) var program: Program?
    @Published private(set) var days: [ProgramDay] = []
    @Published private(set) var plan: [ProgramExercise] = []
    @Published private(set) var exercises: [Int: Exercise] = [:]
    @Published private(set) var workouts: [Workout] = []
    @Published private(set) var sets: [WorkoutSet] = []
    @Published private(set) var meals: [Meal] = []
    @Published private(set) var supplements: [Supplement] = []
    @Published private(set) var body: [BodyMetric] = []
    @Published private(set) var loading = false
    @Published private(set) var error: String?
    @Published private(set) var updated: Date?

    let client = SupabaseClient.shared

    var available: Bool { StriveConfig.hasBackend }

    // MARK: Loading

    func refresh() async {
        guard available, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let since = ISO8601DateFormatter().string(from: Date().addingTimeInterval(-60 * 86_400))
            let dayStart = ISO8601DateFormatter().string(from: Calendar.current.startOfDay(for: Date()))

            async let profileRows: [Profile] = client.select("profile", ["select": "*"])
            async let programRows: [Program] = client.select("programs", ["is_active": "eq.true", "limit": "1"])
            async let exerciseRows: [Exercise] = client.select("exercises", ["select": "id,name,primary_muscle,equipment"])
            async let workoutRows: [Workout] = client.select("workouts", ["started_at": "gte.\(since)", "order": "started_at.desc"])
            async let mealRows: [Meal] = client.select("meals", ["eaten_at": "gte.\(dayStart)", "order": "eaten_at.asc"])
            async let supplementRows: [Supplement] = client.select("supplements", ["taken_at": "gte.\(dayStart)", "order": "taken_at.asc"])
            async let bodyRows: [BodyMetric] = client.select("body_metrics", ["order": "measured_at.asc"])

            profile = try await profileRows.first
            program = try await programRows.first
            exercises = Dictionary(uniqueKeysWithValues: try await exerciseRows.map { ($0.id, $0) })
            workouts = try await workoutRows
            meals = try await mealRows
            supplements = try await supplementRows
            body = try await bodyRows

            if let program {
                days = try await client.select("program_days", ["program_id": "eq.\(program.id)", "order": "day_order.asc"])
                let ids = days.map { String($0.id) }.joined(separator: ",")
                plan = ids.isEmpty ? [] : try await client.select("program_exercises",
                                                                   ["program_day_id": "in.(\(ids))", "order": "position.asc"])
            }
            let workoutIds = workouts.map(\.id).joined(separator: ",")
            sets = workoutIds.isEmpty ? [] : try await client.select("workout_sets",
                                                                     ["workout_id": "in.(\(workoutIds))", "order": "exercise_order.asc,set_order.asc"])
            error = nil
            updated = Date()
        } catch {
            self.error = Self.describe(error)
        }
    }

    static func describe(_ error: Error) -> String {
        if case SupabaseError.http(let code, _) = error, code == 401 || code == 403 {
            return "The database refused the key: check STRIVE_SUPABASE_KEY and the policies in supabase/schema.sql."
        }
        return (error as? LocalizedError)?.errorDescription ?? "\(error)"
    }

    // MARK: Derived

    var targets: Macros {
        Macros(calories: Double(profile?.kcalTarget ?? 2300), protein: Double(profile?.proteinGTarget ?? 170),
               carbs: Double(profile?.carbsGTarget ?? 250), fat: Double(profile?.fatGTarget ?? 70))
    }

    var eatenToday: Macros {
        let fromMeals = meals.reduce(Macros()) { $0 + Macros(calories: $1.calories, protein: $1.proteinG, carbs: $1.carbsG, fat: $1.fatG) }
        return supplements.reduce(fromMeals) { $0 + Macros(calories: $1.calories, protein: $1.proteinG, carbs: $1.carbsG, fat: $1.fatG) }
    }

    func plan(for day: ProgramDay) -> [ProgramExercise] {
        plan.filter { $0.programDayId == day.id }.sorted { $0.position < $1.position }
    }

    func sets(of workout: Workout) -> [WorkoutSet] { sets.filter { $0.workoutId == workout.id } }

    /// Working-set tonnage (kg × reps, warm-ups excluded).
    func volume(of workout: Workout) -> Double {
        sets(of: workout).filter { $0.setType != "warmup" }
            .reduce(0) { $0 + ($1.weightKg ?? 0) * Double($1.reps ?? 0) }
    }

    /// The program day after the last one trained; the first day when nothing in the program was trained yet.
    var nextDay: ProgramDay? {
        guard !days.isEmpty else { return nil }
        guard let last = workouts.first(where: { $0.programDayId != nil }),
              let index = days.firstIndex(where: { $0.id == last.programDayId }) else { return days.first }
        return days[(index + 1) % days.count]
    }

    var trainedToday: Workout? { workouts.first { Calendar.current.isDateInToday($0.startedAt) } }

    /// Most recent working set of an exercise: what to beat today.
    func lastSet(of exerciseId: Int) -> WorkoutSet? {
        for workout in workouts {   // newest first
            let candidates = sets(of: workout).filter { $0.exerciseId == exerciseId && $0.setType != "warmup" }
            if let best = candidates.max(by: { ($0.weightKg ?? 0) < ($1.weightKg ?? 0) }) { return best }
        }
        return nil
    }

    var latestWeight: BodyMetric? { body.last { $0.weightKg != nil } }

    /// Workouts per ISO week for the last few weeks (oldest first), for the consistency strip.
    func weeklyCounts(weeks: Int = 6) -> [(start: Date, count: Int)] {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: Date())!.start
        return (0..<weeks).reversed().map { back in
            let start = calendar.date(byAdding: .weekOfYear, value: -back, to: thisWeek)!
            let end = calendar.date(byAdding: .weekOfYear, value: 1, to: start)!
            return (start, workouts.filter { $0.startedAt >= start && $0.startedAt < end }.count)
        }
    }

    // MARK: Recording

    func saveWorkout(title: String, day: ProgramDay?, started: Date, sets newSets: [(exerciseId: Int, weight: Double?, reps: Int?, rir: Double?)]) async throws {
        let rows: [Workout] = try await client.insert("workouts", [NewWorkout(title: title, programDayId: day?.id,
                                                                            startedAt: started, endedAt: Date(), notes: nil)])
        guard let workout = rows.first else { return }
        var order: [Int: Int] = [:]          // exercise → its position in this workout
        var counts: [Int: Int] = [:]
        let payload: [NewSet] = newSets.map { item in
            if order[item.exerciseId] == nil { order[item.exerciseId] = order.count + 1 }
            counts[item.exerciseId, default: 0] += 1
            return NewSet(workoutId: workout.id, exerciseId: item.exerciseId, exerciseOrder: order[item.exerciseId]!,
                          setOrder: counts[item.exerciseId]!, setType: "normal",
                          weightKg: item.weight, reps: item.reps, rir: item.rir)
        }
        if !payload.isEmpty {
            let _: [WorkoutSet] = try await client.insert("workout_sets", payload)
        }
        await refresh()
    }

    func addMeal(_ meal: NewMeal) async throws {
        let _: [Meal] = try await client.insert("meals", [meal])
        await refresh()
    }

    func addSupplement(_ supplement: NewSupplement) async throws {
        let _: [Supplement] = try await client.insert("supplements", [supplement])
        await refresh()
    }

    func addWeight(_ kg: Double, waist: Double?) async throws {
        let _: [BodyMetric] = try await client.insert("body_metrics", [NewBodyMetric(weightKg: kg, waistCm: waist)])
        await refresh()
    }

    func deleteMeal(_ meal: Meal) async throws {
        try await client.delete("meals", ["id": "eq.\(meal.id)"])
        await refresh()
    }
}
