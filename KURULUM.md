# TV Kumanda – iPhone (Wi‑Fi)

iPhone, Bluetooth kumanda taklidine izin vermediği için bu uygulama Samsung TV'nin
**Wi‑Fi uzaktan kumanda bağlantısını** kullanır (Samsung SmartThings uygulamasının da kullandığı yol).
Telefon ve TV **aynı Wi‑Fi ağında** olmalı. 2016 ve sonrası Samsung Smart TV'lerde çalışır.

## BLE'ye göre farkı
- Eşleştirme yok; bunun yerine TV'nin IP adresini bir kez girersiniz.
- İlk bağlanışta TV ekranında "İzin ver" sorusu çıkar, bir kez onaylarsınız.
- TV tamamen kapalıyken (bekleme) Wi‑Fi'dan açılamaz; Güç tuşu TV'yi kapatır.
- Tuşlar basıldığında bir kez gönderilir (basılı tutma ile tekrar yok).

## Kurulum – Windows (Mac olmadan)
1. GitHub deposunda *Actions* > "IPA derle" > son çalıştırma > *Artifacts* > **TVKumanda-ipa**'yı indirin, zip'i açın: `TVKumanda.ipa`.
2. Windows'a **iTunes** (Apple sitesindeki sürüm, Microsoft Store değil) ve **Sideloadly** (sideloadly.io) kurun.
3. iPhone'u kabloyla bağlayın, telefonda "Bu bilgisayara güven" deyin.
4. Sideloadly'yi açın, `TVKumanda.ipa`'yı pencereye sürükleyin, Apple ID e‑postanızı yazın, **Start**'a basın, şifrenizi girin.
5. iPhone'da: *Ayarlar > Genel > VPN ve Cihaz Yönetimi* > Apple ID'niz > **Güven**.
   iOS 16+ ise *Ayarlar > Gizlilik ve Güvenlik > Geliştirici Modu*'nu açıp telefonu yeniden başlatın.
6. Ücretsiz Apple ID ile uygulama 7 gün çalışır; sonra Sideloadly ile 4. adımı tekrarlayın.

## Kurulum (Mac + Xcode ile)
1. Mac'te **Xcode**'u açın: *File > New > Project > iOS > App*.
   Ad: `TVKumanda`, Interface: **SwiftUI**, Language: **Swift**.
2. Xcode'un oluşturduğu `ContentView.swift` ve `TVKumandaApp.swift` dosyalarını silin,
   bu klasördeki üç `.swift` dosyasını projeye sürükleyin.
3. Proje ayarlarında *Info* sekmesine şu iki satırı ekleyin:
   - `Privacy - Local Network Usage Description` = `TV'ye bağlanmak için yerel ağ kullanılır.`
   - `App Transport Security Settings` > `Allow Local Networking` = `YES`
4. *Signing & Capabilities* > Team: kendi Apple hesabınızı seçin.
5. iPhone'u kabloyla bağlayın, üstten iPhone'u seçip ▶ (Run) basın.
6. iPhone'da: *Ayarlar > Genel > VPN ve Cihaz Yönetimi* > geliştirici hesabınıza **Güven** deyin.
   iOS 16+ ise ayrıca *Ayarlar > Gizlilik ve Güvenlik > Geliştirici Modu*'nu açın.

Not: Ücretsiz Apple hesabıyla kurulan uygulama 7 günde bir Xcode'dan yeniden yüklenmelidir
(yıllık ücretli geliştirici hesabında 1 yıl).

## TV'nin IP adresi
TV'de: *Ayarlar > Genel > Ağ > Ağ Durumu* (veya *IP Ayarları*). Örn. `192.168.1.40`.
Modeme bu IP'yi sabitlemek, adresin değişmemesi için iyi olur.

## Bağlanmazsa
- TV'de *Ayarlar > Genel > Harici Cihaz Yöneticisi > Cihaz Bağlantı Yöneticisi*'nde
  "Erişim bildirimi" açık olsun ve listede "TV Kumanda" engellenmiş olmasın.
- iPhone'da *Ayarlar > TV Kumanda > Yerel Ağ* açık olsun.
