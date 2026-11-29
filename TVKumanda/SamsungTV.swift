import Foundation

/// Samsung Smart TV (2016+) Wi‑Fi uzaktan kumanda API'si.
/// TV ile telefon aynı Wi‑Fi ağında olmalı.
/// İlk bağlantıda TV ekranında "İzin ver" sorusu çıkar; onaylanınca verilen anahtar (token) saklanır.
final class SamsungTV: NSObject, ObservableObject, URLSessionWebSocketDelegate {
    @Published var status = "TV'nin IP adresini girip Bağlan'a basın."
    @Published var connected = false
    @Published var ip: String = UserDefaults.standard.string(forKey: "tv_ip") ?? ""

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

    func send(_ key: String) {
        guard let task, connected else { status = "Önce TV'ye bağlanın."; return }
        let msg: [String: Any] = [
            "method": "ms.remote.control",
            "params": ["Cmd": "Click", "DataOfCmd": key, "Option": "false", "TypeOfRemote": "SendRemoteKey"]
        ]
        let data = try! JSONSerialization.data(withJSONObject: msg)
        task.send(.string(String(data: data, encoding: .utf8)!)) { [weak self] err in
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
