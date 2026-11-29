import Foundation

struct RecordedStep: Codable, Hashable {
    var step: Step
    var delay: Double   // bir önceki adımdan sonra beklenecek süre (sn)
}

struct QuickButton: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var steps: [RecordedStep]
}

/// Hızlı butonlar: "Kaydet"e basınca kumandada yaptıklarınız (uygulama açma, tuşlar, bekleme süreleri)
/// kaydedilir; butona dokununca aynı sırayla tekrar oynatılır.
final class Macros: ObservableObject {
    @Published var buttons: [QuickButton] = []
    @Published var recording = false
    @Published var recordedCount = 0
    @Published var playing: UUID?

    private var current: [RecordedStep] = []
    private var lastTime = Date()
    private let storeKey = "quick_buttons"

    static func load() -> [QuickButton] {
        guard let data = UserDefaults.standard.data(forKey: "quick_buttons") else { return [] }
        return (try? JSONDecoder().decode([QuickButton].self, from: data)) ?? []
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: storeKey),
           let list = try? JSONDecoder().decode([QuickButton].self, from: data) {
            buttons = list
        }
    }

    func startRecording() {
        current = []
        recordedCount = 0
        lastTime = Date()
        recording = true
    }

    func record(_ step: Step) {
        guard recording else { return }
        let now = Date()
        let delay = current.isEmpty ? 0 : min(now.timeIntervalSince(lastTime), 15)
        lastTime = now
        current.append(RecordedStep(step: step, delay: delay))
        recordedCount = current.count
    }

    func cancelRecording() {
        recording = false
        current = []
        recordedCount = 0
    }

    func finishRecording(name: String) {
        recording = false
        let n = name.trimmingCharacters(in: .whitespaces)
        if !current.isEmpty {
            buttons.append(QuickButton(name: n.isEmpty ? "Hızlı \(buttons.count + 1)" : n, steps: current))
            save()
        }
        current = []
        recordedCount = 0
    }

    func delete(_ b: QuickButton) {
        buttons.removeAll { $0.id == b.id }
        save()
    }

    func play(_ b: QuickButton, on tv: SamsungTV) {
        guard playing == nil else { return }
        playing = b.id
        Task { @MainActor in
            for s in b.steps {
                let wait = s.delay == 0 ? 0 : max(s.delay, 0.2)
                if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
                tv.perform(s.step, record: false)
            }
            self.playing = nil
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(buttons) {
            UserDefaults.standard.set(data, forKey: storeKey)
        }
        TVKumandaShortcuts.updateAppShortcutParameters()
    }
}
