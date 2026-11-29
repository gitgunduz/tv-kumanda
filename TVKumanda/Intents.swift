import AppIntents
import Foundation

// MARK: - TV tuşları (Siri: "TV Kumanda sessiz", "TV Kumanda sesi aç")

enum TVKey: String, AppEnum {
    case volUp = "KEY_VOLUP", volDown = "KEY_VOLDOWN", mute = "KEY_MUTE"
    case chUp = "KEY_CHUP", chDown = "KEY_CHDOWN", power = "KEY_POWER"
    case home = "KEY_HOME", back = "KEY_RETURN", ok = "KEY_ENTER"
    case play = "KEY_PLAY", pause = "KEY_PAUSE", source = "KEY_SOURCE"

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "TV Tuşu"
    static var caseDisplayRepresentations: [TVKey: DisplayRepresentation] = [
        .volUp: "sesi aç", .volDown: "sesi kıs", .mute: "sessiz",
        .chUp: "kanal yukarı", .chDown: "kanal aşağı", .power: "kapat",
        .home: "ana sayfa", .back: "geri", .ok: "tamam",
        .play: "oynat", .pause: "duraklat", .source: "kaynak",
    ]
}

struct PressKeyIntent: AppIntent {
    static var title: LocalizedStringResource = "TV tuşuna bas"
    static var description = IntentDescription("Samsung TV'ye bir kumanda tuşu gönderir.")

    @Parameter(title: "Tuş") var key: TVKey
    @Parameter(title: "Kaç kez", default: 1, inclusiveRange: (1, 50)) var count: Int

    static var parameterSummary: some ParameterSummary { Summary("\(\.$key) tuşuna \(\.$count) kez bas") }

    func perform() async throws -> some IntentResult {
        let n = (key == .volUp || key == .volDown || key == .chUp || key == .chDown) ? count : 1
        try await TVQuick.keys(Array(repeating: key.rawValue, count: n))
        return .result()
    }
}

// MARK: - Ses seviyesi (Siri: "TV Kumanda ses ayarla" → "Kaç?" → "20")

struct SetVolumeIntent: AppIntent {
    static var title: LocalizedStringResource = "TV ses seviyesini ayarla"

    @Parameter(title: "Ses seviyesi", inclusiveRange: (0, 100),
               requestValueDialog: IntentDialog("Ses kaç olsun?"))
    var level: Int

    static var parameterSummary: some ParameterSummary { Summary("Sesi \(\.$level) yap") }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await TVQuick.setVolume(level)
        return .result(dialog: "Ses \(level) yapıldı.")
    }
}

// MARK: - Uygulama aç (Siri: "TV Kumanda ile YouTube aç")

struct TVAppEntity: AppEntity {
    let id: String
    let name: String
    let type: Int

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "TV Uygulaması"
    static var defaultQuery = TVAppQuery()
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    static func all() -> [TVAppEntity] {
        let list = UserDefaults.standard.array(forKey: "tv_apps") as? [[String: Any]] ?? []
        return list.compactMap { d in
            guard let id = d["id"] as? String, let name = d["name"] as? String else { return nil }
            return TVAppEntity(id: id, name: name, type: d["type"] as? Int ?? 2)
        }
    }
}

struct TVAppQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [TVAppEntity] {
        TVAppEntity.all().filter { identifiers.contains($0.id) }
    }
    func entities(matching string: String) async throws -> [TVAppEntity] {
        let q = string.lowercased()
        return TVAppEntity.all().filter { $0.name.lowercased().contains(q) }
    }
    func suggestedEntities() async throws -> [TVAppEntity] { TVAppEntity.all() }
}

struct OpenTVAppIntent: AppIntent {
    static var title: LocalizedStringResource = "TV'de uygulama aç"

    @Parameter(title: "Uygulama") var app: TVAppEntity

    static var parameterSummary: some ParameterSummary { Summary("TV'de \(\.$app) aç") }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        try await TVQuick.run([(TVQuick.appMessage(id: app.id, type: app.type), 0)])
        return .result(dialog: "\(app.name) açılıyor.")
    }
}

// MARK: - Hızlı buton (Siri: "TV Kumanda TRT 1")

struct QuickButtonEntity: AppEntity {
    let id: UUID
    let name: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Hızlı Buton"
    static var defaultQuery = QuickButtonQuery()
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct QuickButtonQuery: EntityStringQuery {
    private func all() -> [QuickButtonEntity] { Macros.load().map { QuickButtonEntity(id: $0.id, name: $0.name) } }
    func entities(for identifiers: [UUID]) async throws -> [QuickButtonEntity] { all().filter { identifiers.contains($0.id) } }
    func entities(matching string: String) async throws -> [QuickButtonEntity] {
        all().filter { $0.name.lowercased().contains(string.lowercased()) }
    }
    func suggestedEntities() async throws -> [QuickButtonEntity] { all() }
}

struct RunQuickButtonIntent: AppIntent {
    static var title: LocalizedStringResource = "Hızlı butonu çalıştır"

    @Parameter(title: "Hızlı buton") var button: QuickButtonEntity

    static var parameterSummary: some ParameterSummary { Summary("\(\.$button) çalıştır") }

    func perform() async throws -> some IntentResult {
        guard let b = Macros.load().first(where: { $0.id == button.id }) else { return .result() }
        try await TVQuick.run(b.steps.map { ($0.step.message, $0.delay) })
        return .result()
    }
}

// MARK: - Siri cümleleri

struct TVKumandaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: OpenTVAppIntent(), phrases: [
            "\(.applicationName) ile \(\.$app) aç",
            "\(.applicationName) \(\.$app) aç",
            "\(.applicationName) ile uygulama aç",
        ], shortTitle: "Uygulama aç", systemImageName: "tv")
        AppShortcut(intent: SetVolumeIntent(), phrases: [
            "\(.applicationName) ses ayarla",
            "\(.applicationName) ile sesi ayarla",
        ], shortTitle: "Ses seviyesi", systemImageName: "speaker.wave.2")
        AppShortcut(intent: PressKeyIntent(), phrases: [
            "\(.applicationName) \(\.$key)",
            "\(.applicationName) ile \(\.$key)",
        ], shortTitle: "Tuşa bas", systemImageName: "av.remote")
        AppShortcut(intent: RunQuickButtonIntent(), phrases: [
            "\(.applicationName) \(\.$button)",
            "\(.applicationName) ile \(\.$button) aç",
        ], shortTitle: "Hızlı buton", systemImageName: "bolt.fill")
    }
}
