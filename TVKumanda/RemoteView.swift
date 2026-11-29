import SwiftUI

private let keyBG = Color(white: 0.16)
private let screenBG = Color(red: 0.06, green: 0.06, blue: 0.08)

struct RemoteView: View {
    @StateObject private var tv = SamsungTV()
    @StateObject private var macros = Macros()
    @State private var showExtra = false
    @State private var showKeyboard = false
    @State private var showConnection = false
    @State private var askName = false
    @State private var newName = ""

    var body: some View {
        VStack(spacing: 14) {
            topBar
            if macros.recording { recordingBanner }
            if !macros.buttons.isEmpty { quickRow }

            Spacer(minLength: 0)
            DPad(tv: tv)
            Spacer(minLength: 0)

            HStack(spacing: 14) {
                RoundKey(symbol: "arrow.uturn.backward", label: "Geri") { tv.send("KEY_RETURN") }
                RoundKey(symbol: "house.fill", label: "Ana Sayfa") { tv.send("KEY_HOME") }
                RoundKey(symbol: "keyboard", label: "Klavye") { showKeyboard = true }
            }

            HStack(alignment: .center) {
                Rocker(title: "SES", up: "KEY_VOLUP", down: "KEY_VOLDOWN", upSymbol: "plus", downSymbol: "minus", tv: tv)
                Spacer()
                VStack(spacing: 14) {
                    RoundKey(symbol: "speaker.slash.fill", label: "Sessiz") { tv.send("KEY_MUTE") }
                    RoundKey(symbol: "power", label: "Güç", color: Color(red: 0.75, green: 0.15, blue: 0.15)) { tv.send("KEY_POWER") }
                }
                Spacer()
                Rocker(title: "KANAL", up: "KEY_CHUP", down: "KEY_CHDOWN", upSymbol: "chevron.up", downSymbol: "chevron.down", tv: tv)
            }
            .padding(.horizontal, 8)

            if !tv.apps.isEmpty { AppStrip(tv: tv) }

            Button { showExtra = true } label: {
                Label("Ekstra", systemImage: "square.grid.2x2.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(keyBG)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 8)
        .background(screenBG.ignoresSafeArea())
        .foregroundColor(.white)
        .preferredColorScheme(.dark)
        .onAppear {
            tv.onAction = { [weak macros] step in macros?.record(step) }
            if tv.ip.isEmpty { showConnection = true } else { tv.connect() }
        }
        .onChange(of: tv.imeActive) { active in if active { showKeyboard = true } }
        .sheet(isPresented: $showExtra) { ExtraPanel(tv: tv, macros: macros) }
        .sheet(isPresented: $showKeyboard) { KeyboardSheet(tv: tv) }
        .sheet(isPresented: $showConnection) { ConnectionSheet(tv: tv) }
        .alert("Hızlı butonun adı", isPresented: $askName) {
            TextField("ör. TRT 1", text: $newName)
            Button("Kaydet") { macros.finishRecording(name: newName); newName = "" }
            Button("Vazgeç", role: .cancel) { macros.cancelRecording(); newName = "" }
        } message: {
            Text("\(macros.recordedCount) adım kaydedildi.")
        }
    }

    private var topBar: some View {
        Button { showConnection = true } label: {
            HStack(spacing: 8) {
                Circle().fill(tv.connected ? Color.green : Color.orange).frame(width: 10, height: 10)
                Text(tv.connected ? "Bağlı · \(tv.ip)" : tv.status)
                    .font(.footnote).lineLimit(1)
                Spacer()
                Image(systemName: "gearshape.fill").foregroundColor(.gray)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(keyBG.opacity(0.6))
            .clipShape(Capsule())
        }
    }

    private var recordingBanner: some View {
        HStack {
            Circle().fill(Color.red).frame(width: 10, height: 10)
            Text("Kaydediliyor · \(macros.recordedCount) adım").font(.subheadline.bold())
            Spacer()
            Button("İptal") { macros.cancelRecording() }.foregroundColor(.gray)
            Button("Bitir") { askName = true }
                .padding(.horizontal, 14).padding(.vertical, 6)
                .background(Color.red).clipShape(Capsule())
        }
        .padding(10)
        .background(Color.red.opacity(0.18))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var quickRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(macros.buttons) { b in
                    Button { macros.play(b, on: tv) } label: {
                        HStack(spacing: 6) {
                            Image(systemName: macros.playing == b.id ? "hourglass" : "bolt.fill")
                            Text(b.name).lineLimit(1)
                        }
                        .font(.subheadline.bold())
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Color(red: 0.10, green: 0.25, blue: 0.65))
                        .clipShape(Capsule())
                    }
                    .contextMenu {
                        Button(role: .destructive) { macros.delete(b) } label: { Label("Sil", systemImage: "trash") }
                    }
                }
            }
        }
    }
}

// MARK: - Uygulama şeridi

struct AppStrip: View {
    @ObservedObject var tv: SamsungTV

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(tv.apps) { app in
                    Button { tv.perform(.app(id: app.id, type: app.type, name: app.name)) } label: {
                        AppIcon(app: app, data: tv.icons[app.id])
                    }
                }
            }
            .padding(.horizontal, 2)
        }
        .frame(height: 62)
    }
}

struct AppIcon: View {
    let app: TVApp
    let data: Data?
    var size: CGFloat = 60

    var body: some View {
        Group {
            if let data, let img = UIImage(data: data) {
                Image(uiImage: img).resizable().scaledToFill()
            } else {
                ZStack {
                    Color(hue: Double(abs(app.name.hashValue % 360)) / 360, saturation: 0.55, brightness: 0.45)
                    Text(String(app.name.prefix(2))).font(.headline.bold())
                }
            }
        }
        .frame(width: size * 1.45, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .accessibilityLabel(app.name)
    }
}

// MARK: - Büyük yön tuşları

struct DPad: View {
    @ObservedObject var tv: SamsungTV
    private let size: CGFloat = 270

    var body: some View {
        ZStack {
            Circle().fill(keyBG)
            Circle().stroke(Color.white.opacity(0.06), lineWidth: 2)
            VStack(spacing: 0) {
                arrow("chevron.up", "KEY_UP")
                HStack(spacing: 0) {
                    arrow("chevron.left", "KEY_LEFT")
                    HoldButton(repeats: false, action: { tv.send("KEY_ENTER") }) { pressed in
                        Circle()
                            .fill(pressed ? Color(red: 0.2, green: 0.35, blue: 0.9) : Color(red: 0.08, green: 0.16, blue: 0.63))
                            .overlay(Text("OK").font(.system(size: 30, weight: .bold)))
                            .frame(width: size * 0.38, height: size * 0.38)
                    }
                    arrow("chevron.right", "KEY_RIGHT")
                }
                arrow("chevron.down", "KEY_DOWN")
            }
        }
        .frame(width: size, height: size)
    }

    private func arrow(_ symbol: String, _ key: String) -> some View {
        HoldButton(repeats: true, action: { tv.send(key) }) { pressed in
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(pressed ? .white : Color(white: 0.85))
                .frame(width: size * 0.31, height: size * 0.31)
                .background(Circle().fill(pressed ? Color.white.opacity(0.12) : Color.clear))
        }
    }
}

// MARK: - Büyük ses / kanal tuşları

struct Rocker: View {
    let title: String
    let up: String
    let down: String
    let upSymbol: String
    let downSymbol: String
    @ObservedObject var tv: SamsungTV

    var body: some View {
        VStack(spacing: 0) {
            half(upSymbol, up)
            Text(title).font(.caption.bold()).foregroundColor(.gray).padding(.vertical, 2)
            half(downSymbol, down)
        }
        .frame(width: 96)
        .background(keyBG)
        .clipShape(Capsule())
    }

    private func half(_ symbol: String, _ key: String) -> some View {
        HoldButton(repeats: true, action: { tv.send(key) }) { pressed in
            Image(systemName: symbol)
                .font(.system(size: 30, weight: .bold))
                .frame(width: 96, height: 76)
                .background(pressed ? Color.white.opacity(0.12) : Color.clear)
        }
    }
}

// MARK: - Yuvarlak tuş

struct RoundKey: View {
    let symbol: String
    var label: String? = nil
    var color: Color = keyBG
    let action: () -> Void

    var body: some View {
        HoldButton(repeats: false, action: action) { pressed in
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: 22, weight: .semibold))
                if let label { Text(label).font(.caption2) }
            }
            .frame(width: 84, height: 62)
            .background(color.opacity(pressed ? 0.6 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
    }
}

/// Basınca hemen çalışır; repeats=true ise basılı tutunca tekrar eder.
struct HoldButton<Content: View>: View {
    let repeats: Bool
    let action: () -> Void
    @ViewBuilder let content: (Bool) -> Content
    @State private var pressed = false
    @State private var timer: Timer?

    var body: some View {
        content(pressed)
            .scaleEffect(pressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.08), value: pressed)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !pressed else { return }
                        pressed = true
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        action()
                        if repeats {
                            timer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: false) { _ in
                                timer = Timer.scheduledTimer(withTimeInterval: 0.15, repeats: true) { _ in action() }
                            }
                        }
                    }
                    .onEnded { _ in
                        pressed = false
                        timer?.invalidate()
                        timer = nil
                    }
            )
    }
}

// MARK: - Ekstra paneli

struct ExtraPanel: View {
    @ObservedObject var tv: SamsungTV
    @ObservedObject var macros: Macros
    @Environment(\.dismiss) private var dismiss

    private let extras: [(String, String, String)] = [
        ("Menü", "line.3.horizontal", "KEY_MENU"),
        ("Kaynak", "rectangle.connected.to.line.below", "KEY_SOURCE"),
        ("Rehber", "list.bullet.rectangle", "KEY_GUIDE"),
        ("Kanal Listesi", "list.number", "KEY_CH_LIST"),
        ("Önceki Kanal", "arrow.left.arrow.right", "KEY_PRECH"),
        ("Bilgi", "info.circle", "KEY_INFO"),
        ("Araçlar", "slider.horizontal.3", "KEY_TOOLS"),
        ("Çıkış", "xmark.circle", "KEY_EXIT"),
        ("Geri Sar", "backward.fill", "KEY_REWIND"),
        ("Oynat", "play.fill", "KEY_PLAY"),
        ("Duraklat", "pause.fill", "KEY_PAUSE"),
        ("İleri Sar", "forward.fill", "KEY_FF"),
        ("Durdur", "stop.fill", "KEY_STOP"),
        ("Netflix", "n.square.fill", "KEY_NETFLIX"),
    ]
    private let cols = [GridItem(.adaptive(minimum: 78), spacing: 10)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    section("Hızlı Buton") {
                        if macros.recording {
                            Text("Kayıt sürüyor. Paneli kapatıp kumandada istediğiniz tuşlara basın, sonra üstteki Bitir'e dokunun.")
                                .font(.footnote).foregroundColor(.gray)
                        } else {
                            Button {
                                macros.startRecording()
                                dismiss()
                            } label: {
                                Label("Yeni hızlı buton kaydet", systemImage: "record.circle")
                                    .frame(maxWidth: .infinity, minHeight: 48)
                                    .background(Color.red.opacity(0.8))
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                            Text("Kayda başlayınca yaptığınız her şey (uygulama açma, tuşlar, aradaki bekleme) kaydedilir. Hızlı butona dokununca aynısı tekrarlanır. Silmek için butona basılı tutun.")
                                .font(.footnote).foregroundColor(.gray)
                        }
                    }

                    section("Uygulamalar") {
                        if tv.apps.isEmpty {
                            Button("TV'deki uygulamaları yenile") { tv.fetchApps() }
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(keyBG).clipShape(RoundedRectangle(cornerRadius: 12))
                        } else {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
                                ForEach(tv.apps) { app in
                                    Button { tv.perform(.app(id: app.id, type: app.type, name: app.name)) } label: {
                                        VStack(spacing: 4) {
                                            AppIcon(app: app, data: tv.icons[app.id], size: 54)
                                            Text(app.name).font(.caption2).lineLimit(1)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    section("Rakamlar") {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                            ForEach(["1","2","3","4","5","6","7","8","9"], id: \.self) { n in numKey(n) }
                            keyTile("-", "KEY_PLUS100")
                            numKey("0")
                            keyTile("OK", "KEY_ENTER")
                        }
                    }

                    section("Diğer Tuşlar") {
                        LazyVGrid(columns: cols, spacing: 10) {
                            ForEach(extras, id: \.2) { e in
                                Button { tv.send(e.2) } label: {
                                    VStack(spacing: 6) {
                                        Image(systemName: e.1).font(.title3)
                                        Text(e.0).font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 64)
                                    .background(keyBG).clipShape(RoundedRectangle(cornerRadius: 14))
                                }
                            }
                        }
                    }

                    section("Renkli Tuşlar") {
                        HStack(spacing: 10) {
                            color(.red, "KEY_RED"); color(.green, "KEY_GREEN")
                            color(.yellow, "KEY_YELLOW"); color(.blue, "KEY_CYAN")
                        }
                    }
                }
                .padding()
            }
            .background(screenBG.ignoresSafeArea())
            .navigationTitle("Ekstra")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Kapat") { dismiss() } }
        }
        .foregroundColor(.white)
        .preferredColorScheme(.dark)
        .presentationDetents([.medium, .large])
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline)
            content()
        }
    }

    private func numKey(_ n: String) -> some View { keyTile(n, "KEY_\(n)") }

    private func keyTile(_ title: String, _ key: String) -> some View {
        Button { tv.send(key) } label: {
            Text(title).font(.title2.bold())
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(keyBG).clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    private func color(_ c: Color, _ key: String) -> some View {
        Button { tv.send(key) } label: {
            RoundedRectangle(cornerRadius: 8).fill(c).frame(height: 30)
        }
    }
}

// MARK: - Klavye

struct KeyboardSheet: View {
    @ObservedObject var tv: SamsungTV
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("TV'de bir arama kutusu seçiliyken yazın, Gönder'e basın.")
                    .font(.footnote).foregroundColor(.gray)
                TextField("Aranacak şey…", text: $text)
                    .focused($focused)
                    .submitLabel(.send)
                    .onSubmit(sendText)
                    .padding(14)
                    .background(keyBG).clipShape(RoundedRectangle(cornerRadius: 12))
                HStack(spacing: 12) {
                    Button { text = ""; tv.perform(.text("")) } label: {
                        Text("Temizle").frame(maxWidth: .infinity, minHeight: 48)
                            .background(keyBG).clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    Button(action: sendText) {
                        Text("Gönder").bold().frame(maxWidth: .infinity, minHeight: 48)
                            .background(Color.blue).clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                Spacer()
            }
            .padding()
            .background(screenBG.ignoresSafeArea())
            .navigationTitle("Klavye")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Kapat") { dismiss() } }
        }
        .foregroundColor(.white)
        .preferredColorScheme(.dark)
        .presentationDetents([.medium])
        .onAppear { focused = true }
    }

    private func sendText() {
        tv.perform(.text(text))
        tv.perform(.textEnd)
        dismiss()
    }
}

// MARK: - Bağlantı

struct ConnectionSheet: View {
    @ObservedObject var tv: SamsungTV
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("TV'nin IP adresi").font(.headline)
                TextField("ör. 192.168.1.40", text: $tv.ip)
                    .keyboardType(.decimalPad)
                    .padding(14)
                    .background(keyBG).clipShape(RoundedRectangle(cornerRadius: 12))
                Button {
                    tv.connect()
                    dismiss()
                } label: {
                    Text(tv.connected ? "Yeniden bağlan" : "Bağlan").bold()
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Color.blue).clipShape(RoundedRectangle(cornerRadius: 12))
                }
                Text(tv.status).font(.footnote).foregroundColor(.gray)
                Text("IP adresi TV'de: Ayarlar > Genel > Ağ > Ağ Durumu.")
                    .font(.footnote).foregroundColor(.gray)
                Spacer()
            }
            .padding()
            .background(screenBG.ignoresSafeArea())
            .navigationTitle("Bağlantı")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Kapat") { dismiss() } }
        }
        .foregroundColor(.white)
        .preferredColorScheme(.dark)
        .presentationDetents([.medium])
    }
}
