import Foundation
import UIKit

/// Samsung Smart TV (2016+) Wi‑Fi uzaktan kumanda API'si.
/// TV ile telefon aynı Wi‑Fi ağında olmalı.
/// İlk bağlantıda TV ekranında "İzin ver" sorusu çıkar; onaylanınca verilen anahtar (token) saklanır.
final class SamsungTV: NSObject, ObservableObject, URLSessionWebSocketDelegate {
    @Published var status = "TV'nin IP adresini girip Bağlan'a basın."
    @Published var connected = false
    @Published var ip: String = UserDefaults.standard.string(forKey: "tv_ip") ?? ""
    @Published var apps: [TVApp] = []
    @Published var imeActive = false
    @Published var icons: [String: Data] = [:]

    private var iconQueue: [TVApp] = []
    private var iconPending: TVApp?
    private var iconTimer: Timer?

    /// Kayıt sırasında her komut buraya bildirilir (hızlı buton kaydı).
    var onAction: ((Step) -> Void)?

    private var task: URLSessionWebSocketTask?
    private lazy var session = URLSession(configuration: .default, delegate: self, delegateQueue: .main)
    private let appName = Data("TV Kumanda".utf8).base64EncodedString()
    private var useSecure = true

    private var token: String? {
        get { UserDefaults.standard.string(forKey: "token_\(ip)") }
        set { UserDefaults.standard.set(newValue, forKey: "token_\(ip)") }
    }

    func connect() {
        let host = ip.trimmingCharacters(in: .whitespaces)
        guard !host.isEmpty else { status = "Önce TV'nin IP adresini girin."; return }
        ip = host
        UserDefaults.standard.set(host, forKey: "tv_ip")
        disconnect()

        var s = useSecure
            ? "wss://\(host):8002/api/v2/channels/samsung.remote.control?name=\(appName)"
            : "ws://\(host):8001/api/v2/channels/samsung.remote.control?name=\(appName)"
        if useSecure, let t = token { s += "&token=\(t)" }
        guard let url = URL(string: s) else { status = "IP adresi geçersiz."; return }

        status = "Bağlanıyor… TV'de izin sorusu çıkarsa kumandayla \"İzin ver\"i seçin."
        task = session.webSocketTask(with: url)
        task?.resume()
        receive()
    }

    func disconnect() {
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        connected = false
    }

    func send(_ key: String) { perform(.key(key)) }

    /// Komutu TV'ye gönderir; record=true ise kayda da eklenir.
    func perform(_ step: Step, record: Bool = true) {
        if record { Haptics.tap() }
        guard connected else { status = "Önce TV'ye bağlanın."; return }
        emit(step.message)
        if record { onAction?(step) }
    }

    func fetchApps() {
        guard connected else { status = "Önce TV'ye bağlanın."; return }
        emit(["method": "ms.channel.emit", "params": ["event": "ed.installedApp.get", "to": "host"]])
    }

    // ---- Uygulama logoları: TV'den tek tek istenir, telefonda saklanır ----
    private func loadIcons() {
        iconQueue = []
        for app in apps {
            if let d = try? Data(contentsOf: Self.iconURL(app.id)) { icons[app.id] = d }
            else if app.icon != nil { iconQueue.append(app) }
        }
        if iconPending == nil { requestNextIcon() }
    }

    private func requestNextIcon() {
        iconTimer?.invalidate()
        iconPending = nil
        guard connected, !iconQueue.isEmpty else { return }
        let app = iconQueue.removeFirst()
        iconPending = app
        emit(["method": "ms.channel.emit",
              "params": ["event": "ed.apps.icon", "to": "host", "data": ["iconPath": app.icon ?? ""]]])
        iconTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: false) { [weak self] _ in
            self?.requestNextIcon()
        }
    }

    private func saveAppsForShortcuts() {
        let list = apps.map { ["id": $0.id, "name": $0.name, "type": $0.type] as [String: Any] }
        UserDefaults.standard.set(list, forKey: "tv_apps")
        TVKumandaShortcuts.updateAppShortcutParameters()
    }

    static func iconURL(_ appId: String) -> URL {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let safe = appId.replacingOccurrences(of: "/", with: "_")
        return dir.appendingPathComponent("icon_\(safe).png")
    }

    private func emit(_ obj: [String: Any]) {
        guard let task, let data = try? JSONSerialization.data(withJSONObject: obj),
              let text = String(data: data, encoding: .utf8) else { return }
        task.send(.string(text)) { [weak self] err in
            if err != nil { DispatchQueue.main.async { self?.lost() } }
        }
    }

    private func receive() {
        task?.receive { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                switch result {
                case .failure:
                    self.lost()
                case .success(let message):
                    if case .string(let text) = message { self.handle(text) }
                    self.receive()
                }
            }
        }
    }

    private func handle(_ text: String) {
        guard let obj = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              let event = obj["event"] as? String else { return }
        switch event {
        case "ms.channel.connect":
            if let data = obj["data"] as? [String: Any], let t = data["token"] as? String { token = t }
            connected = true
            status = "Bağlandı: \(ip)"
            fetchApps()
        case "ed.installedApp.get":
            if let data = obj["data"] as? [String: Any], let list = data["data"] as? [[String: Any]] {
                apps = list.compactMap { a in
                    guard let id = a["appId"] as? String, let name = a["name"] as? String else { return nil }
                    return TVApp(id: id, name: name, type: (a["app_type"] as? Int) ?? 2, icon: a["icon"] as? String)
                }
                loadIcons()
                saveAppsForShortcuts()
            }
        case "ed.apps.icon":
            if let app = iconPending, let data = obj["data"] as? [String: Any],
               let b64 = data["imageBase64"] as? String, let img = Data(base64Encoded: b64) {
                icons[app.id] = img
                try? img.write(to: Self.iconURL(app.id))
            }
            requestNextIcon()
        case "ms.remote.imeStart":
            imeActive = true
        case "ms.remote.imeEnd":
            imeActive = false
        case "ms.channel.unauthorized":
            connected = false
            status = "TV izin vermedi. TV'de Ayarlar > Genel > Harici Cihaz Yöneticisi > Cihaz Bağlantı Yöneticisi'nden izin verin."
        case "ms.channel.timeOut":
            connected = false
            status = "TV'de izin sorusu zaman aşımına uğradı. Tekrar Bağlan'a basın."
        default: break
        }
    }

    private func lost() {
        let wasConnected = connected
        connected = false
        task = nil
        if !wasConnected && useSecure {
            // Eski modeller (2016-2017) şifresiz 8001 portunu kullanır.
            useSecure = false
            connect()
            return
        }
        useSecure = true
        status = wasConnected ? "Bağlantı koptu. Tekrar Bağlan'a basın."
                              : "TV'ye ulaşılamadı. IP adresini ve aynı Wi‑Fi'da olduğunuzu kontrol edin."
    }

    // TV kendi imzaladığı sertifikayı kullanır; yalnızca yerel ağdaki TV için kabul ediyoruz.
    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           challenge.protectionSpace.host == ip, let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

struct TVApp: Identifiable, Hashable {
    let id: String
    let name: String
    let type: Int
    var icon: String? = nil
}

/// Bir kumanda komutu: tuş, uygulama açma ya da yazı.
enum Step: Codable, Hashable {
    case key(String)
    case app(id: String, type: Int, name: String)
    case text(String)
    case textEnd
}

extension Step {
    var message: [String: Any] {
        switch self {
        case .key(let key):
            return TVQuick.keyMessage(key)
        case .text(let text):
            return ["method": "ms.remote.control",
                    "params": ["Cmd": Data(text.utf8).base64EncodedString(), "DataOfCmd": "base64",
                               "TypeOfRemote": "SendInputString"]]
        case .textEnd:
            return ["method": "ms.remote.control", "params": ["TypeOfRemote": "SendInputEnd"]]
        case .app(let id, let type, _):
            return TVQuick.appMessage(id: id, type: type)
        }
    }
}

enum Haptics {
    private static let gen = UIImpactFeedbackGenerator(style: .light)
    static func tap() { gen.impactOccurred() }
}
