import AnurjaKit
import SwiftUI

// Display text for AnurjaKit's enums lives here, so it is localised through
// the string catalog. Library content (sport, exercise and food names, cues)
// is English data for now (DECISIONS #22).

extension AppMode {
    var label: String {
        switch self {
        case .everyday: String(localized: "Everyday Fitness")
        case .athlete: String(localized: "Athlete")
        }
    }
}

extension FitnessGoal {
    var label: String {
        switch self {
        case .getFitter: String(localized: "Get fitter")
        case .loseFat: String(localized: "Lose fat")
        case .buildMuscle: String(localized: "Build muscle")
        case .getStronger: String(localized: "Get stronger")
        case .improveStamina: String(localized: "Improve stamina")
        case .moveBetter: String(localized: "Move better")
        case .stayHealthy: String(localized: "Stay healthy")
        }
    }
}

extension FitnessGoal {
    /// One line under the goal on the onboarding card.
    var detail: String {
        switch self {
        case .getFitter: String(localized: "Feel fitter day to day")
        case .loseFat: String(localized: "Burn fat steadily")
        case .buildMuscle: String(localized: "Add size and tone")
        case .getStronger: String(localized: "Lift more over time")
        case .improveStamina: String(localized: "Go longer, breathe easier")
        case .moveBetter: String(localized: "Mobility and balance")
        case .stayHealthy: String(localized: "Build a lasting habit")
        }
    }
}

extension Experience {
    var label: String {
        switch self {
        case .new: String(localized: "New to exercise")
        case .returning: String(localized: "Coming back after a break")
        case .regular: String(localized: "I train regularly")
        }
    }
}

extension TrainingLocation {
    var label: String {
        switch self {
        case .fullGym: String(localized: "Full gym")
        case .home: String(localized: "Home, no equipment")
        case .minimalEquipment: String(localized: "Home with a few pieces")
        }
    }

    var symbol: String {
        switch self {
        case .fullGym: "dumbbell.fill"
        case .home: "house.fill"
        case .minimalEquipment: "figure.strengthtraining.functional"
        }
    }
}

extension Sex {
    var label: String {
        switch self {
        case .female: String(localized: "Female")
        case .male: String(localized: "Male")
        case .notSaid: String(localized: "Prefer not to say")
        }
    }
}

extension HealthCondition {
    var label: String {
        switch self {
        case .highBloodPressure: String(localized: "High blood pressure")
        case .diabetes: String(localized: "Diabetes")
        case .heartCondition: String(localized: "A heart condition")
        case .pregnancy: String(localized: "Pregnancy")
        }
    }
}

extension ReadinessQuestion {
    /// The short form shown in the onboarding checklist. VoiceOver reads the
    /// full question as the hint.
    var shortLabel: String {
        switch self {
        case .heartOrBloodPressure: String(localized: "Heart problem or high blood pressure")
        case .chestPain: String(localized: "Chest pain at rest or when active")
        case .dizziness: String(localized: "Dizziness or fainting")
        case .boneOrJoint: String(localized: "Bone, joint or muscle problem")
        case .medication: String(localized: "Medicine for a long-term condition")
        case .supervisedOnly: String(localized: "Told to exercise only with supervision")
        }
    }

    /// A short readiness check in Anurja's own words (spec 3, "Health
    /// questionnaire"). A yes means "talk to a doctor first", never a block.
    var question: String {
        switch self {
        case .heartOrBloodPressure:
            String(localized: "Has a doctor ever told you that you have a heart problem or high blood pressure?")
        case .chestPain: String(localized: "Do you get chest pain at rest, during daily activity or when you exercise?")
        case .dizziness:
            String(localized: "Do you lose your balance from dizziness, or have you fainted in the last year?")
        case .boneOrJoint:
            String(localized: "Do you have a bone, joint or muscle problem that activity could make worse?")
        case .medication: String(localized: "Do you take medicine for a long-term condition?")
        case .supervisedOnly: String(localized: "Has a doctor said you should only exercise with medical supervision?")
        }
    }
}

extension ReadinessBand {
    var label: String {
        switch self {
        case .green: String(localized: "Good to go")
        case .amber: String(localized: "Normal day")
        case .red: String(localized: "Take it easier")
        }
    }

    var advice: String {
        switch self {
        case .green: String(localized: "Your body looks ready. Train as planned.")
        case .amber: String(localized: "Train as planned and listen to your body.")
        case .red: String(localized: "Consider a lighter session, mobility or rest today.")
        }
    }

    var color: Color {
        switch self {
        case .green: .forest
        case .amber: .amber
        case .red: .alert
        }
    }

    var symbol: String {
        switch self {
        case .green: "checkmark.circle.fill"
        case .amber: "minus.circle.fill"
        case .red: "exclamationmark.circle.fill"
        }
    }
}

extension ReadinessInput {
    var label: String {
        switch self {
        case .sleep: String(localized: "Sleep")
        case .hrv: String(localized: "Heart rate variability")
        case .restingHeartRate: String(localized: "Resting heart rate")
        case .trainingLoad: String(localized: "Recent training load")
        case .nutrition: String(localized: "Nutrition and hydration")
        case .environment: String(localized: "Room conditions")
        }
    }
}

extension VitalKind {
    var label: String {
        switch self {
        case .heartRate: String(localized: "Heart rate")
        case .restingHeartRate: String(localized: "Resting heart rate")
        case .heartRateVariability: String(localized: "Heart rate variability")
        case .bloodPressureSystolic: String(localized: "Blood pressure (upper)")
        case .bloodPressureDiastolic: String(localized: "Blood pressure (lower)")
        case .bloodGlucose: String(localized: "Blood glucose")
        case .sleep: String(localized: "Sleep")
        case .respiratoryRate: String(localized: "Breathing rate")
        case .vo2Max: String(localized: "Cardio fitness (VO2 max)")
        case .wristTemperature: String(localized: "Wrist temperature")
        case .bloodOxygen: String(localized: "Blood oxygen")
        case .bodyWeight: String(localized: "Body weight")
        case .steps: String(localized: "Steps")
        case .activeEnergy: String(localized: "Active energy")
        }
    }

    var symbol: String {
        switch self {
        case .heartRate, .restingHeartRate: "heart.fill"
        case .heartRateVariability: "waveform.path.ecg"
        case .bloodPressureSystolic, .bloodPressureDiastolic: "drop.fill"
        case .bloodGlucose: "drop.circle"
        case .sleep: "bed.double.fill"
        case .respiratoryRate: "lungs.fill"
        case .vo2Max: "figure.run"
        case .wristTemperature: "thermometer.medium"
        case .bloodOxygen: "o2.circle"
        case .bodyWeight: "scalemass.fill"
        case .steps: "shoeprints.fill"
        case .activeEnergy: "flame.fill"
        }
    }
}

extension MealSlot {
    var label: String {
        switch self {
        case .breakfast: String(localized: "Breakfast")
        case .lunch: String(localized: "Lunch")
        case .snack: String(localized: "Snack")
        case .dinner: String(localized: "Dinner")
        case .preWorkout: String(localized: "Before training")
        case .postWorkout: String(localized: "After training")
        }
    }
}

extension CoachRole {
    var label: String {
        switch self {
        case .coach: String(localized: "Coach")
        case .personalTrainer: String(localized: "Personal trainer")
        case .physio: String(localized: "Physio")
        case .nutritionist: String(localized: "Nutritionist")
        }
    }
}

extension DetectionMode {
    var label: String {
        switch self {
        case .auto: String(localized: "Auto")
        case .assisted: String(localized: "Assisted")
        case .watchOnly: String(localized: "Watch only")
        case .manual: String(localized: "Manual")
        }
    }

    var summary: String {
        switch self {
        case .auto: String(localized: "Anurja names the exercise and counts reps.")
        case .assisted: String(localized: "You pick the exercise; Anurja counts reps. More accurate.")
        case .watchOnly: String(localized: "Counts reps from your watch's motion, no camera.")
        case .manual: String(localized: "You enter everything yourself.")
        }
    }
}

extension Double {
    /// "1 h 05 m" or "12:30" style durations.
    var clock: String {
        let total = Int(self.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds) : String(format: "%d:%02d", minutes, seconds)
    }
}

extension TimeInterval {
    var minutesText: String {
        String(localized: "\(Int((self / 60).rounded())) min")
    }
}

extension ReadinessDriver {
    /// What the input measured today, in plain words.
    var detail: String {
        let direction =
            impact >= 0 ? String(localized: "helped today's score") : String(localized: "lowered today's score")
        guard let value else { return direction }
        switch input {
        case .sleep:
            let measured = Duration.seconds(value * 3600).formatted(
                .units(allowed: [.hours, .minutes], width: .abbreviated))
            return String(localized: "\(measured) asleep, which \(direction)")
        case .hrv, .restingHeartRate:
            let unit = input == .hrv ? "ms" : "bpm"
            guard let baseline else { return String(localized: "\(Int(value.rounded())) \(unit), which \(direction)") }
            return String(
                localized: "\(Int(value.rounded())) \(unit) against your usual \(Int(baseline.rounded())) \(unit)")
        case .trainingLoad:
            return String(
                localized:
                    "Last 7 days at \(value.formatted(.number.precision(.fractionLength(1)))) times your 4-week average"
            )
        case .nutrition:
            return String(
                localized:
                    "Yesterday's food and water targets \(value.formatted(.percent.precision(.fractionLength(0)))) met")
        case .environment:
            return String(
                localized: "Room at \(value.formatted(.number.precision(.fractionLength(0)))) °C, which \(direction)")
        }
    }
}

extension BaselineAlert {
    var title: String {
        switch self {
        case .restingHeartRateHigh: String(localized: "Worth a look: resting heart rate")
        case .hrvLow: String(localized: "Worth a look: heart rate variability")
        case .loadSpike: String(localized: "Worth a look: training load")
        }
    }

    /// Supportive, not medical (spec 11.6, 13).
    var body: String {
        switch self {
        case let .restingHeartRateHigh(value, baseline):
            String(
                localized:
                    """
                    Your resting heart rate is \(Int(value.rounded())) bpm, above your usual \
                    \(Int(baseline.rounded())). An easier day may help. If it stays high or you feel unwell, talk \
                    to your coach or a doctor.
                    """
            )
        case let .hrvLow(value, baseline):
            String(
                localized:
                    """
                    Your heart rate variability is \(Int(value.rounded())) ms, below your usual \
                    \(Int(baseline.rounded())). Rest, food and sleep usually bring it back. Consider a lighter \
                    session today.
                    """
            )
        case let .loadSpike(ratio):
            String(
                localized:
                    """
                    This week's training load is \(ratio.formatted(.number.precision(.fractionLength(1)))) times \
                    your 4-week average. Building up gradually is easier on the body, so consider a lighter session.
                    """
            )
        }
    }
}

extension FormCue {
    var text: String {
        switch self {
        case .depth:
            String(localized: "Most reps stopped above your usual depth. Go a little lower if it feels comfortable.")
        case .trunkLean:
            String(localized: "Your upper body leaned forward a lot. Try keeping your chest a little taller.")
        case .symmetry: String(localized: "One side moved further than the other. Try to move both sides evenly.")
        case .fastLowering:
            String(localized: "The lowering was quick. A slower, controlled lowering is easier on joints.")
        case .partialRange:
            String(localized: "Some reps were shorter than your best ones. Aim for the same range each rep.")
        }
    }
}
