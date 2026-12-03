import Foundation

// Rows of Strive's database (supabase/schema.sql). Names follow the columns; the client converts
// snake_case. Only what the app shows or writes is decoded.

struct Profile: Decodable {
    var name: String?
    var heightCm: Double?
    var birthYear: Int?
    var sex: String?
    var goal: String?
    var kcalTarget: Int?
    var proteinGTarget: Int?
    var carbsGTarget: Int?
    var fatGTarget: Int?
}

struct Exercise: Decodable, Identifiable, Hashable {
    let id: Int
    let name: String
    let primaryMuscle: String
    let equipment: String?
}

struct ProgramDay: Decodable, Identifiable, Hashable {
    let id: Int
    let programId: Int
    let dayOrder: Int
    let name: String
}

struct ProgramExercise: Decodable, Identifiable, Hashable {
    let id: Int
    let programDayId: Int
    let exerciseId: Int
    let position: Int
    let sets: Int
    let repMin: Int
    let repMax: Int
    let targetRir: Int
    let restSeconds: Int
    let notes: String?
}

struct Program: Decodable, Identifiable {
    let id: Int
    let name: String
    let description: String?
    let isActive: Bool
}

struct Workout: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    let programDayId: Int?
    let startedAt: Date
    let endedAt: Date?
    let source: String
    var duration: TimeInterval? { endedAt.map { $0.timeIntervalSince(startedAt) } }
}

struct WorkoutSet: Decodable, Identifiable, Hashable {
    let id: Int
    let workoutId: String
    let exerciseId: Int
    let exerciseOrder: Int
    let setOrder: Int
    let setType: String
    let weightKg: Double?
    let reps: Int?
    let rir: Double?
}

struct Meal: Decodable, Identifiable {
    let id: Int
    let eatenAt: Date
    let mealType: String?
    let description: String
    let calories: Double
    let proteinG: Double
    let carbsG: Double
    let fatG: Double
    let estimateSource: String
}

struct Supplement: Decodable, Identifiable {
    let id: Int
    let takenAt: Date
    let name: String
    let doseAmount: Double?
    let doseUnit: String?
    let calories: Double
    let proteinG: Double
    let carbsG: Double
    let fatG: Double
}

struct BodyMetric: Decodable, Identifiable {
    let id: Int
    let measuredAt: Date
    let weightKg: Double?
    let waistCm: Double?
    let bodyFatPct: Double?
}

// MARK: Rows written by the app

struct NewWorkout: Encodable {
    let title: String
    let programDayId: Int?
    let startedAt: Date
    let endedAt: Date
    let source = "app"
    let notes: String?
}

struct NewSet: Encodable {
    let workoutId: String
    let exerciseId: Int
    let exerciseOrder: Int
    let setOrder: Int
    let setType: String
    let weightKg: Double?
    let reps: Int?
    let rir: Double?
}

struct NewMeal: Encodable {
    var eatenAt = Date()
    var mealType: String?
    var description: String
    var calories: Double
    var proteinG: Double
    var carbsG: Double
    var fatG: Double
    var estimateSource = "manual"
}

struct NewSupplement: Encodable {
    var takenAt = Date()
    var name: String
    var doseAmount: Double?
    var doseUnit: String?
    var calories: Double
    var proteinG: Double
    var carbsG: Double
    var fatG: Double
}

struct NewBodyMetric: Encodable {
    var measuredAt = Date()
    var weightKg: Double?
    var waistCm: Double?
}

struct Macros {
    var calories = 0.0, protein = 0.0, carbs = 0.0, fat = 0.0

    static func + (a: Macros, b: Macros) -> Macros {
        Macros(calories: a.calories + b.calories, protein: a.protein + b.protein,
               carbs: a.carbs + b.carbs, fat: a.fat + b.fat)
    }
}
