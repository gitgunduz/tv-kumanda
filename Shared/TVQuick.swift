import Foundation

enum TVQuickError: LocalizedError {
    case noIP, unreachable, unauthorized, volume

    var errorDescription: String? {
        switch self {
        case .noIP: return "TV'nin IP adresi ayarlanmamış."
        case .unreachable: return "TV'ye ulaşılamadı. TV açık ve aynı Wi‑Fi'da mı?"
        case .unauthorized: return "TV izin vermedi. TV ekranındaki soruya İzin ver deyin."
        case .volume: return "Bu TV ses seviyesini doğrudan ayarlamayı desteklemiyor."
        }
    }
}

/// TV kendi imzaladığı sertifikayı kullanır; yalnızca girilen IP için kabul edilir.
final class LocalTrust: NSObject, URLSessionDelegate {
    let host: String
    init(host: String) { self.host = host }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        if challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           challenge.protectionSpace.host == host, let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

/// Uygulama açık olmadan (Siri, widget) TV'ye kısa bağlantı kurup komut gönderir.
enum TVQuick {
    static var defaults: UserDefaults { .standard }
    static var savedIP: String? {
        get { defaults.string(forKey: "tv_ip") }
        set { defaults.set(newValue, forKey: "tv_ip") }
    }

    static func keyMessage(_ key: String) -> [String: Any] {
        ["method": "ms.remote.control",
         "params": ["Cmd": "Click", "DataOfCmd": key, "Option": "false", "TypeOfRemote": "SendRemoteKey"]]
    }

    static func appMessage(id: String, type: Int) -> [String: Any] {
        ["method": "ms.channel.emit",
         "params": ["event": "ed.apps.launch", "to": "host",
                    "data": ["appId": id, "action_type": type == 2 ? "DEEP_LINK" : "NATIVE_LAUNCH"]]]
    }

    static func keys(_ keys: [String], ip: String? = nil) async throws {
        try await run(keys.map { (keyMessage($0), 0.15) }, ip: ip)
    }

    /// steps: (mesaj, bu mesajdan önce beklenecek süre)
    static func run(_ steps: [([String: Any], Double)], ip: String? = nil) async throws {
        guard let host = (ip ?? savedIP)?.trimmingCharacters(in: .whitespaces), !host.isEmpty else {
            throw TVQuickError.noIP
        }
        do {
            try await session(host: host, secure: true, steps)
        } catch TVQuickError.unauthorized {
            throw TVQuickError.unauthorized
        } catch {
            try await session(host: host, secure: false, steps)
        }
    }

    private static func session(host: String, secure: Bool, _ steps: [([String: Any], Double)]) async throws {
        let name = Data("TV Kumanda".utf8).base64EncodedString()
        var s = secure
            ? "wss://\(host):8002/api/v2/channels/samsung.remote.control?name=\(name)"
            : "ws://\(host):8001/api/v2/channels/samsung.remote.control?name=\(name)"
        if secure, let t = defaults.string(forKey: "token_\(host)") { s += "&token=\(t)" }
        guard let url = URL(string: s) else { throw TVQuickError.unreachable }

        let urlSession = URLSession(configuration: .ephemeral, delegate: LocalTrust(host: host), delegateQueue: nil)
        let task = urlSession.webSocketTask(with: url)
        task.resume()
        defer {
            task.cancel(with: .goingAway, reason: nil)
            urlSession.invalidateAndCancel()
        }

        // Bağlantıyı bekle (en fazla 8 sn)
        let timeout = Task {
            try await Task.sleep(nanoseconds: 8_000_000_000)
            task.cancel(with: .goingAway, reason: nil)
        }
        defer { timeout.cancel() }
        while true {
            let msg: URLSessionWebSocketTask.Message
            do { msg = try await task.receive() } catch { throw TVQuickError.unreachable }
            guard case .string(let text) = msg,
                  let obj = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
                  let event = obj["event"] as? String else { continue }
            if event == "ms.channel.connect" {
                if let data = obj["data"] as? [String: Any], let t = data["token"] as? String {
                    defaults.set(t, forKey: "token_\(host)")
                }
                break
            }
            if event == "ms.channel.unauthorized" || event == "ms.channel.timeOut" { throw TVQuickError.unauthorized }
        }
        timeout.cancel()

        for (message, delay) in steps {
            if delay > 0 { try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000)) }
            let data = try JSONSerialization.data(withJSONObject: message)
            try await task.send(.string(String(decoding: data, as: UTF8.self)))
        }
        try await Task.sleep(nanoseconds: 400_000_000)
    }

    /// Ses seviyesini doğrudan ayarlar (TV'nin UPnP servisi, port 9197).
    static func setVolume(_ level: Int, ip: String? = nil) async throws {
        guard let host = (ip ?? savedIP)?.trimmingCharacters(in: .whitespaces), !host.isEmpty else {
            throw TVQuickError.noIP
        }
        let v = max(0, min(100, level))
        guard let url = URL(string: "http://\(host):9197/upnp/control/RenderingControl1") else { throw TVQuickError.noIP }
        var req = URLRequest(url: url, timeoutInterval: 5)
        req.httpMethod = "POST"
        req.setValue("text/xml; charset=\"utf-8\"", forHTTPHeaderField: "Content-Type")
        req.setValue("\"urn:schemas-upnp-org:service:RenderingControl:1#SetVolume\"", forHTTPHeaderField: "SOAPACTION")
        req.httpBody = Data("""
        <?xml version="1.0" encoding="utf-8"?>
        <s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/" s:encodingStyle="http://schemas.xmlsoap.org/soap/encoding/">
        <s:Body><u:SetVolume xmlns:u="urn:schemas-upnp-org:service:RenderingControl:1">
        <InstanceID>0</InstanceID><Channel>Master</Channel><DesiredVolume>\(v)</DesiredVolume>
        </u:SetVolume></s:Body></s:Envelope>
        """.utf8)
        let (_, resp) = try await URLSession.shared.data(for: req)
        guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw TVQuickError.volume }
    }
}
