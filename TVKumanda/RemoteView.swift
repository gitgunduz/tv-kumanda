import SwiftUI

struct RemoteView: View {
    @StateObject private var tv = SamsungTV()

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                HStack {
                    TextField("TV IP adresi (ör. 192.168.1.40)", text: $tv.ip)
                        .keyboardType(.decimalPad)
                        .padding(12)
                        .background(Color(white: 0.15)).cornerRadius(12)
                    Button(tv.connected ? "Yenile" : "Bağlan") { tv.connect() }
                        .padding(12).background(Color.blue).cornerRadius(12)
                }
                Text(tv.status).font(.footnote).foregroundColor(tv.connected ? .green : .gray)
                    .multilineTextAlignment(.center)

                HStack {
                    Key("power", color: .red) { tv.send("KEY_POWER") }
                    Spacer()
                    Key("speaker.slash.fill") { tv.send("KEY_MUTE") }
                }.padding(.horizontal, 30)

                VStack(spacing: 8) {
                    Key("chevron.up") { tv.send("KEY_UP") }
                    HStack(spacing: 8) {
                        Key("chevron.left") { tv.send("KEY_LEFT") }
                        Key(text: "OK", color: .blue) { tv.send("KEY_ENTER") }
                        Key("chevron.right") { tv.send("KEY_RIGHT") }
                    }
                    Key("chevron.down") { tv.send("KEY_DOWN") }
                }

                HStack(spacing: 8) {
                    Key("arrow.uturn.backward") { tv.send("KEY_RETURN") }
                    Key("house.fill") { tv.send("KEY_HOME") }
                    Key("line.3.horizontal") { tv.send("KEY_MENU") }
                }

                HStack(spacing: 24) {
                    VStack {
                        Key("plus") { tv.send("KEY_VOLUP") }
                        Text("SES").font(.caption).foregroundColor(.gray)
                        Key("minus") { tv.send("KEY_VOLDOWN") }
                    }
                    VStack {
                        Key("playpause.fill") { tv.send("KEY_PLAY") }
                        Key("pause.fill") { tv.send("KEY_PAUSE") }
                    }
                    VStack {
                        Key("chevron.up") { tv.send("KEY_CHUP") }
                        Text("KANAL").font(.caption).foregroundColor(.gray)
                        Key("chevron.down") { tv.send("KEY_CHDOWN") }
                    }
                }

                HStack(spacing: 8) {
                    Key(text: "Kaynak") { tv.send("KEY_SOURCE") }
                    Key(text: "Netflix") { tv.send("KEY_NETFLIX") }
                    Key(text: "Bilgi") { tv.send("KEY_INFO") }
                }
            }
            .padding()
        }
        .background(Color(red: 0.07, green: 0.07, blue: 0.09).ignoresSafeArea())
        .foregroundColor(.white)
        .onAppear { if !tv.ip.isEmpty { tv.connect() } }
    }
}

struct Key: View {
    var symbol: String? = nil
    var text: String? = nil
    var color: Color = Color(white: 0.17)
    let action: () -> Void

    init(_ symbol: String, color: Color = Color(white: 0.17), action: @escaping () -> Void) {
        self.symbol = symbol; self.color = color; self.action = action
    }
    init(text: String, color: Color = Color(white: 0.17), action: @escaping () -> Void) {
        self.text = text; self.color = color; self.action = action
    }

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            Group {
                if let symbol { Image(systemName: symbol).font(.title2) }
                else { Text(text ?? "").font(.headline) }
            }
            .frame(width: 74, height: 64)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: 20))
        }
    }
}
