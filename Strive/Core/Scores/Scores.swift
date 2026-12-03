import Foundation

// Day scores computed on the phone from what the watch measured. WHOOP's own formulas are not public; these are
// documented, standard methods, named for what they are rather than borrowing WHOOP's names for its numbers:
//
//   Strain    0–21, from heart rate: Banister TRIMP (minutes × heart-rate reserve × 0.64·e^(1.92·HRR)), mapped
//             onto a 0–21 log-like scale so an easy day sits around 5–8 and a hard session pushes past 14.
//   Sleep     hours the watch staged as sleep last night, against an 8-hour need.
//   Readiness 0–100, from resting heart rate against your own 14-day baseline (a lower morning heart rate than
//             usual means better recovered) plus last night's sleep against the need. HRV joins once the watch
//             file transfer for it is ported (see README > Roadmap).
//
// A day's results are kept on the phone (DailyHistory) because the watch only hands out the recent past.

struct DayScores {
    var readiness: Int?
    var strain: Double?
    var sleepMinutes: Int?
    var deepMinutes: Int?
    var restingHR: Int?
    var baselineHR: Int?
    var averageHR: Int?
    var maxHR: Int?
    var spo2: Int?

    static let sleepNeedMinutes = 480.0
}

enum Metrics {
    /// Maximum heart rate: Tanaka (208 − 0.7 × age); 190 when the birth year is unknown.
    static func maxHeartRate(birthYear: Int?) -> Double {
        guard let birthYear else { return 190 }
        let age = Double(Calendar.current.component(.year, from: Date()) - birthYear)
        return 208 - 0.7 * age
    }

    static func strain(samples: [HealthData.Sample], resting: Double, maxHR: Double, since: Date) -> Double? {
        let beats = samples.filter { $0.time >= since }.compactMap { $0.heartRate.flatMap { $0 > 30 && $0 < 230 ? Double($0) : nil } }
        guard beats.count >= 10, maxHR > resting else { return nil }
        // Each sample stands for one minute (the watch stores per-minute records)
        let trimp = beats.reduce(0.0) { sum, hr in
            let reserve = min(max((hr - resting) / (maxHR - resting), 0), 1)
            return sum + reserve * 0.64 * exp(1.92 * reserve)
        }
        // 21 · (1 − e^(−TRIMP/120)): ~60 TRIMP (an hour of steady training) → ~8, ~250 → ~18.4
        return 21 * (1 - exp(-trimp / 120))
    }

    /// Sleep segments that belong to last night: started in the 18 hours before now and sane in length.
    static func lastNight(_ segments: [HealthData.SleepSegment], now: Date = Date()) -> [HealthData.SleepSegment] {
        segments.filter { segment in
            let length = segment.end.timeIntervalSince(segment.start)
            return length > 0 && length < 14 * 3600 && segment.start > now.addingTimeInterval(-18 * 3600) && segment.start < now
        }
    }

    static func readiness(restingHR: Int?, baseline: Int?, sleepMinutes: Int?) -> Int? {
        guard restingHR != nil || sleepMinutes != nil else { return nil }
        var score = 60.0
        if let restingHR, let baseline {
            // Each beat below baseline adds 6 points, each beat above takes 6 away
            score += Double(baseline - restingHR) * 6
        }
        if let sleepMinutes {
            let ratio = Double(sleepMinutes) / DayScores.sleepNeedMinutes
            score += (min(ratio, 1.1) - 0.85) * 100       // 85% of the need is neutral
        }
        return Int(min(max(score, 1), 99).rounded())
    }
}

/// Turns the watch's raw readings into the day's scores and records them.
@MainActor
enum ScoreBuilder {
    static func build(link: WatchLink, history: DailyHistory, birthYear: Int?) -> DayScores {
        var scores = DayScores()
        let samples = link.healthSamples
        let today = DailyHistory.dayKey(Date())

        scores.restingHR = samples.last { ($0.restingHeartRate ?? 0) > 0 }?.restingHeartRate
        let todayBeats = samples.filter { Calendar.current.isDateInToday($0.time) }.compactMap(\.heartRate).filter { $0 > 30 && $0 < 230 }
        if !todayBeats.isEmpty {
            scores.averageHR = todayBeats.reduce(0, +) / todayBeats.count
            scores.maxHR = todayBeats.max()
        }
        scores.spo2 = samples.last { ($0.spo2 ?? 0) >= 70 }?.spo2

        let night = Metrics.lastNight(link.sleepSegments)
        if !night.isEmpty {
            scores.sleepMinutes = Int(night.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } / 60)
            scores.deepMinutes = Int(night.filter { $0.type == 0x07 }.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } / 60)
        }

        let resting = Double(scores.restingHR ?? 60)
        scores.strain = Metrics.strain(samples: samples, resting: resting,
                                       maxHR: Metrics.maxHeartRate(birthYear: birthYear),
                                       since: Calendar.current.startOfDay(for: Date()))
        scores.baselineHR = history.baselineRestingHR(before: today)
        scores.readiness = Metrics.readiness(restingHR: scores.restingHR, baseline: scores.baselineHR,
                                             sleepMinutes: scores.sleepMinutes)

        if link.healthUpdated != nil {
            history.save(DayRecord(day: today, restingHR: scores.restingHR, sleepMinutes: scores.sleepMinutes,
                                   strain: scores.strain, readiness: scores.readiness, steps: link.healthTotals?.steps))
        }
        return scores
    }
}
