import AppIntents
import SwiftUI
import WidgetKit

// MARK: - Widget tuşlarının gönderdiği komut

struct WidgetKeyIntent: AppIntent {
    static var title: LocalizedStringResource = "TV tuşu"
    static var isDiscoverable = false

    @Parameter(title: "Tuş") var key: String
    @Parameter(title: "IP") var ip: String?

    init() {}
    init(_ key: String, ip: String?) {
        self.key = key
        self.ip = ip
    }

    func perform() async throws -> some IntentResult {
        if let ip, !ip.isEmpty { TVQuick.savedIP = ip }
        try await TVQuick.keys([key], ip: ip)
        return .result()
    }
}

// MARK: - Widget ayarı (widget'a basılı tutup "Widget'ı Düzenle")

struct RemoteConfig: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "TV Kumanda"
    static var description = IntentDescription("TV'nin IP adresini yazın (uygulamadaki ile aynı).")

    @Parameter(title: "TV IP adresi") var ip: String?
}

struct Entry: TimelineEntry {
    let date: Date
    let ip: String?
}

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry(date: .now, ip: "192.168.1.40") }
    func snapshot(for configuration: RemoteConfig, in context: Context) async -> Entry { entry(configuration) }
    func timeline(for configuration: RemoteConfig, in context: Context) async -> Timeline<Entry> {
        Timeline(entries: [entry(configuration)], policy: .never)
    }
    private func entry(_ c: RemoteConfig) -> Entry {
        let ip = (c.ip?.isEmpty == false) ? c.ip : TVQuick.savedIP
        if let ip = c.ip, !ip.isEmpty { TVQuick.savedIP = ip }
        return Entry(date: .now, ip: ip)
    }
}

// MARK: - Görünüm

struct RemoteWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry

    var body: some View {
        Group {
            if entry.ip == nil {
                VStack(spacing: 6) {
                    Image(systemName: "tv").font(.title2)
                    Text("Basılı tutup Düzenle'den TV IP adresini yazın")
                        .font(.caption2).multilineTextAlignment(.center)
                }
            } else if family == .systemSmall {
                Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                    GridRow { key("plus", "KEY_VOLUP", "Ses"); key("chevron.up", "KEY_CHUP", "Kanal") }
                    GridRow { key("minus", "KEY_VOLDOWN", nil); key("chevron.down", "KEY_CHDOWN", nil) }
                }
            } else {
                HStack(spacing: 8) {
                    VStack(spacing: 8) { key("plus", "KEY_VOLUP", "Ses"); key("minus", "KEY_VOLDOWN", nil) }
                    VStack(spacing: 8) { key("speaker.slash.fill", "KEY_MUTE", "Sessiz"); key("house.fill", "KEY_HOME", "Ana") }
                    VStack(spacing: 8) { key("chevron.up", "KEY_CHUP", "Kanal"); key("chevron.down", "KEY_CHDOWN", nil) }
                }
            }
        }
        .foregroundColor(.white)
        .containerBackground(for: .widget) { Color(red: 0.07, green: 0.07, blue: 0.09) }
    }

    private func key(_ symbol: String, _ code: String, _ label: String?) -> some View {
        Button(intent: WidgetKeyIntent(code, ip: entry.ip)) {
            VStack(spacing: 2) {
                Image(systemName: symbol).font(.title3.bold())
                if let label { Text(label).font(.system(size: 9)) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(white: 0.18))
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

struct TVRemoteWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "TVRemoteWidget", intent: RemoteConfig.self, provider: Provider()) { entry in
            RemoteWidgetView(entry: entry)
        }
        .configurationDisplayName("TV Kumanda")
        .description("Uygulamayı açmadan ses ve kanal.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Kilit ekranı / Denetim Merkezi düğmeleri (iOS 18+)

@available(iOS 18.0, *)
struct KeyControl: ControlWidget {
    let kind: String
    let key: String
    let title: String
    let symbol: String

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: kind) {
            ControlWidgetButton(action: WidgetKeyIntent(key, ip: nil)) {
                Label(title, systemImage: symbol)
            }
        }
        .displayName(LocalizedStringResource(stringLiteral: title))
    }
}

@available(iOS 18.0, *)
struct VolUpControl: ControlWidget {
    var body: some ControlWidgetConfiguration { KeyControl(kind: "tv.volup", key: "KEY_VOLUP", title: "TV Ses +", symbol: "speaker.plus.fill").body }
}
@available(iOS 18.0, *)
struct VolDownControl: ControlWidget {
    var body: some ControlWidgetConfiguration { KeyControl(kind: "tv.voldown", key: "KEY_VOLDOWN", title: "TV Ses −", symbol: "speaker.minus.fill").body }
}
@available(iOS 18.0, *)
struct ChUpControl: ControlWidget {
    var body: some ControlWidgetConfiguration { KeyControl(kind: "tv.chup", key: "KEY_CHUP", title: "TV Kanal +", symbol: "chevron.up.circle.fill").body }
}
@available(iOS 18.0, *)
struct ChDownControl: ControlWidget {
    var body: some ControlWidgetConfiguration { KeyControl(kind: "tv.chdown", key: "KEY_CHDOWN", title: "TV Kanal −", symbol: "chevron.down.circle.fill").body }
}
@available(iOS 18.0, *)
struct MuteControl: ControlWidget {
    var body: some ControlWidgetConfiguration { KeyControl(kind: "tv.mute", key: "KEY_MUTE", title: "TV Sessiz", symbol: "speaker.slash.fill").body }
}

@main
struct TVWidgets: WidgetBundle {
    var body: some Widget {
        TVRemoteWidget()
        if #available(iOS 18.0, *) {
            VolUpControl()
            VolDownControl()
            ChUpControl()
            ChDownControl()
            MuteControl()
        }
    }
}
