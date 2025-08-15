import SwiftUI
import AVFoundation
import Foundation

// MARK: - Data Models
struct Measurement: Identifiable, Codable {
    let id = UUID()
    let timestamp: Date
    let type: MeasurementType
    let rate: Int
    let tapCount: Int
    let duration: Double
}

enum MeasurementType: String, CaseIterable, Codable {
    case heart = "heart"
    case respiratory = "respiratory"
    
    var displayName: String {
        switch self {
        case .heart: return "Heart Rate"
        case .respiratory: return "Respiratory Rate"
        }
    }
    
    var unit: String {
        switch self {
        case .heart: return "BPM"
        case .respiratory: return "breaths/min"
        }
    }
    
    var defaultTapCount: Int {
        switch self {
        case .heart: return 20
        case .respiratory: return 5
        }
    }
    
    var icon: String {
        switch self {
        case .heart: return "heart.fill"
        case .respiratory: return "lungs.fill"
        }
    }
}

struct AgeRange {
    let ageGroup: String
    let heartRateRange: String
    let respiratoryRateRange: String
}

// MARK: - Audio Manager
class AudioManager {
    private var audioEngine: AVAudioEngine?
    
    func playCompletionSound() {
        do {
            audioEngine = AVAudioEngine()
            let mixer = audioEngine!.mainMixerNode
            let output = audioEngine!.outputNode
            
            // Create oscillator nodes
            let osc1 = AVAudioPlayerNode()
            let osc2 = AVAudioPlayerNode()
            
            audioEngine!.attach(osc1)
            audioEngine!.attach(osc2)
            
            audioEngine!.connect(osc1, to: mixer, format: nil)
            audioEngine!.connect(osc2, to: mixer, format: nil)
            audioEngine!.connect(mixer, to: output, format: nil)
            
            try audioEngine!.start()
            
            // Play system sound as alternative
            AudioServicesPlaySystemSound(1057) // Popcorn sound
            
        } catch {
            // Fallback to system sound
            AudioServicesPlaySystemSound(1057)
        }
    }
}

// MARK: - Measurement State
class MeasurementState: ObservableObject {
    @Published var isActive = false
    @Published var tapCount = 0
    @Published var targetCount = 20
    @Published var measurementType: MeasurementType = .heart
    @Published var tapTimes: [Date] = []
    @Published var currentResult: Measurement?
    @Published var isCompleted = false
    
    private let audioManager = AudioManager()
    
    func startMeasurement() {
        isActive = true
        tapCount = 1
        tapTimes = [Date()]
        currentResult = nil
        isCompleted = false
    }
    
    func addTap() {
        guard isActive && tapCount < targetCount else { return }
        
        tapCount += 1
        tapTimes.append(Date())
        
        if tapCount == targetCount {
            completeMeasurement()
        }
    }
    
    private func completeMeasurement() {
        guard tapTimes.count >= 2 else { return }
        
        isActive = false
        isCompleted = true
        
        // Calculate rate
        let totalTime = tapTimes.last!.timeIntervalSince(tapTimes.first!)
        let intervalsCount = Double(targetCount - 1)
        let rate = Int(round((intervalsCount / totalTime) * 60))
        
        // Create measurement
        currentResult = Measurement(
            timestamp: Date(),
            type: measurementType,
            rate: rate,
            tapCount: targetCount,
            duration: totalTime
        )
        
        // Play completion sound
        audioManager.playCompletionSound()
    }
    
    func reset() {
        isActive = false
        tapCount = 0
        tapTimes = []
        currentResult = nil
        isCompleted = false
        targetCount = measurementType.defaultTapCount
    }
    
    func setMeasurementType(_ type: MeasurementType) {
        measurementType = type
        targetCount = type.defaultTapCount
        reset()
    }
}

// MARK: - History Manager
class HistoryManager: ObservableObject {
    @Published var measurements: [Measurement] = []
    private let maxHistoryCount = 10
    
    init() {
        loadHistory()
    }
    
    func addMeasurement(_ measurement: Measurement) {
        measurements.insert(measurement, at: 0)
        if measurements.count > maxHistoryCount {
            measurements = Array(measurements.prefix(maxHistoryCount))
        }
        saveHistory()
    }
    
    func clearHistory() {
        measurements = []
        saveHistory()
    }
    
    private func saveHistory() {
        if let encoded = try? JSONEncoder().encode(measurements) {
            UserDefaults.standard.set(encoded, forKey: "MeasurementHistory")
        }
    }
    
    private func loadHistory() {
        if let data = UserDefaults.standard.data(forKey: "MeasurementHistory"),
           let decoded = try? JSONDecoder().decode([Measurement].self, from: data) {
            measurements = decoded
        }
    }
}

// MARK: - Reference Data
let ageRanges = [
    AgeRange(ageGroup: "Newborn (0-1 month)", heartRateRange: "70-190 BPM", respiratoryRateRange: "30-60 breaths/min"),
    AgeRange(ageGroup: "Infant (1-11 months)", heartRateRange: "80-160 BPM", respiratoryRateRange: "30-60 breaths/min"),
    AgeRange(ageGroup: "Toddler (1-2 years)", heartRateRange: "80-130 BPM", respiratoryRateRange: "24-40 breaths/min"),
    AgeRange(ageGroup: "Preschooler (3-5 years)", heartRateRange: "80-120 BPM", respiratoryRateRange: "22-34 breaths/min"),
    AgeRange(ageGroup: "School age (6-11 years)", heartRateRange: "70-110 BPM", respiratoryRateRange: "18-30 breaths/min"),
    AgeRange(ageGroup: "Adolescent (12+ years)", heartRateRange: "60-100 BPM", respiratoryRateRange: "12-16 breaths/min"),
    AgeRange(ageGroup: "Adult (18-64 years)", heartRateRange: "60-100 BPM", respiratoryRateRange: "12-20 breaths/min"),
    AgeRange(ageGroup: "Elderly (65+ years)", heartRateRange: "60-100 BPM", respiratoryRateRange: "12-28 breaths/min")
]



// MARK: - Measurement View
struct MeasurementView: View {
    @EnvironmentObject var measurementState: MeasurementState
    @EnvironmentObject var historyManager: HistoryManager
    
    var body: some View {
        NavigationView {
            VStack(spacing: 30) {
                // Header
                VStack(spacing: 10) {
                    Text("Medical Rate Monitor")
                        .font(.title)
                        .fontWeight(.bold)
                    Text("Professional heart rate & respiratory rate measurement")
                        .font(.subheadline)
                        .foregroundColor(.gray)
                        .multilineTextAlignment(.center)
                }
                .padding(.top)
                
                // Measurement Type Selection
                VStack(spacing: 15) {
                    HStack(spacing: 15) {
                        ForEach(MeasurementType.allCases, id: \.self) { type in
                            Button(action: {
                                measurementState.setMeasurementType(type)
                            }) {
                                HStack {
                                    Image(systemName: type.icon)
                                    Text(type.displayName)
                                }
                                .padding()
                                .frame(maxWidth: .infinity)
                                .background(measurementState.measurementType == type ? Color.blue : Color.gray.opacity(0.2))
                                .foregroundColor(measurementState.measurementType == type ? .white : .primary)
                                .cornerRadius(10)
                            }
                        }
                    }
                    
                    // Tap Count Input
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Number of beats/breaths to measure:")
                            .font(.headline)
                        
                        HStack {
                            Stepper(value: $measurementState.targetCount, in: 5...30) {
                                Text("\(measurementState.targetCount)")
                                    .font(.title2)
                                    .fontWeight(.semibold)
                                    .frame(minWidth: 50)
                            }
                        }
                    }
                }
                .padding(.horizontal)
                
                // Tap Button
                Button(action: {
                    if !measurementState.isActive {
                        measurementState.startMeasurement()
                    } else {
                        measurementState.addTap()
                    }
                }) {
                    VStack(spacing: 10) {
                        if !measurementState.isActive {
                            Text("TAP TO START")
                        } else if measurementState.isCompleted {
                            Text("MEASUREMENT COMPLETE")
                        } else {
                            Text("TAP ON EACH BEAT")
                        }
                    }
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.white)
                    .frame(width: 200, height: 200)
                    .background(
                        Circle()
                            .fill(buttonColor)
                            .scaleEffect(measurementState.isActive && !measurementState.isCompleted ? 1.05 : 1.0)
                            .animation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true), value: measurementState.isActive)
                    )
                }
                .disabled(measurementState.isCompleted)
                
                // Status and Counter
                VStack(spacing: 10) {
                    Text(statusText)
                        .font(.headline)
                        .foregroundColor(.gray)
                    
                    Text("\(measurementState.tapCount)")
                        .font(.system(size: 48, weight: .bold))
                        .foregroundColor(.blue)
                }
                
                // Result
                if let result = measurementState.currentResult {
                    VStack(spacing: 15) {
                        VStack(spacing: 8) {
                            Text("\(result.type.displayName): \(result.rate) \(result.type.unit)")
                                .font(.title2)
                                .fontWeight(.bold)
                            
                            Text("\(result.tapCount) \(result.type == .heart ? "beats" : "breaths") in \(String(format: "%.1f", result.duration)) seconds")
                                .font(.caption)
                                .foregroundColor(.gray)
                        }
                        .padding()
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(15)
                        
                        Button("New Measurement") {
                            if let result = measurementState.currentResult {
                                historyManager.addMeasurement(result)
                            }
                            measurementState.reset()
                        }
                        .buttonStyle(.borderedProminent)
                    }
                }
                
                Spacer()
                
                // Instructions
                VStack(alignment: .leading, spacing: 5) {
                    Text("Instructions:")
                        .fontWeight(.semibold)
                    Text("• Set the number of beats/breaths to count")
                    Text("• Choose measurement type (heart rate or respiratory)")
                    Text("• Tap the button on each beat/breath")
                    Text("• Results calculated automatically when complete")
                }
                .font(.caption)
                .foregroundColor(.gray)
                .padding()
                .background(Color.gray.opacity(0.1))
                .cornerRadius(10)
                .padding(.horizontal)
            }
            // .navigationBarHidden(true)
        }
    }
    
    private var buttonColor: Color {
        if measurementState.isCompleted {
            return .green
        } else if measurementState.isActive {
            return .red
        } else {
            return .blue
        }
    }
    
    private var statusText: String {
        if !measurementState.isActive && !measurementState.isCompleted {
            return "Enter count and tap to begin"
        } else if measurementState.isActive {
            return "Tap on each \(measurementState.measurementType == .heart ? "heartbeat" : "breath")"
        } else {
            return "Measurement completed!"
        }
    }
}

// MARK: - Reference Charts View
struct ReferenceChartsView: View {
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 30) {
                    // Heart Rate Chart
                    VStack(alignment: .leading, spacing: 15) {
                        HStack {
                            Image(systemName: "heart.fill")
                                .foregroundColor(.red)
                            Text("Normal Heart Rate Ranges by Age")
                                .font(.title2)
                                .fontWeight(.semibold)
                        }
                        
                        VStack(spacing: 10) {
                            ForEach(ageRanges, id: \.ageGroup) { range in
                                HStack {
                                    Text(range.ageGroup)
                                        .fontWeight(.medium)
                                    Spacer()
                                    Text(range.heartRateRange)
                                        .foregroundColor(.gray)
                                }
                                .padding(.vertical, 8)
                                .padding(.horizontal, 15)
                                .background(Color.blue.opacity(0.1))
                                .cornerRadius(8)
                            }
                        }
                    }
                    .padding()
                    .background(Color.gray.opacity(0.05))
                    .cornerRadius(15)
                    
                    // Respiratory Rate Chart
                    VStack(alignment: .leading, spacing: 15) {
                        HStack {
                            Image(systemName: "lungs.fill")
                                .foregroundColor(.blue)
                            Text("Normal Respiratory Rate Ranges by Age")
                                .font(.title2)
                                .fontWeight(.semibold)
                        }
                        
                        VStack(spacing: 10) {
                            ForEach(ageRanges, id: \.ageGroup) { range in
                                HStack {
                                    Text(range.ageGroup)
                                        .fontWeight(.medium)
                                    Spacer()
                                    Text(range.respiratoryRateRange)
                                        .foregroundColor(.gray)
                                }
                                .padding(.vertical, 8)
                                .padding(.horizontal, 15)
                                .background(Color.red.opacity(0.1))
                                .cornerRadius(8)
                            }
                        }
                    }
                    .padding()
                    .background(Color.gray.opacity(0.05))
                    .cornerRadius(15)
                }
                .padding()
            }
            .navigationTitle("Reference Charts")
        }
    }
}

// MARK: - History View
struct HistoryView: View {
    @EnvironmentObject var historyManager: HistoryManager
    
    var body: some View {
        NavigationView {
            VStack {
                if historyManager.measurements.isEmpty {
                    VStack(spacing: 20) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 50))
                            .foregroundColor(.gray)
                        Text("No measurements recorded yet")
                            .font(.headline)
                            .foregroundColor(.gray)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(historyManager.measurements) { measurement in
                            HStack {
                                // Icon and type
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Image(systemName: measurement.type.icon)
                                            .foregroundColor(measurement.type == .heart ? .red : .blue)
                                        Text("\(measurement.rate) \(measurement.type.unit)")
                                            .fontWeight(.bold)
                                    }
                                    
                                    Text("\(measurement.type.displayName) • \(measurement.tapCount) \(measurement.type == .heart ? "beats" : "breaths") in \(String(format: "%.1f", measurement.duration))s")
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                }
                                
                                Spacer()
                                
                                Text(formatTime(measurement.timestamp))
                                    .font(.caption)
                                    .foregroundColor(.gray)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    
                    Button("Clear History") {
                        historyManager.clearHistory()
                    }
                    .buttonStyle(.borderedProminent)
                    .foregroundColor(.white)
                    .padding()
                }
            }
            .navigationTitle("Recent Measurements")
        }
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
