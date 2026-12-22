# 🎄 Christmas Tree

macOS masaüstünün sağ alt köşesinde duran, piksel art bir yılbaşı ağacı.
Dallarında kar, üstünde yanıp sönen ışıklar ve parlayan bir yıldız var.
Tıklayınca ağaç sallanır ve karlar yere dökülür; sonra yağan karla yeniden kaplanır.

*A tiny pixel-art Christmas tree that lives in the corner of your Mac's desktop. Click it to shake the snow off.*

<p align="center"><img src="docs/demo.gif" alt="Christmas Tree demo" width="300"></p>

## Özellikler

- Şeffaf, çerçevesiz ve her zaman üstte duran bir pencere; Dock'ta görünmez
- Tıklayınca kar tanecikleri yerçekimiyle düşer (basit parçacık fiziği)
- Gökten yağan kar, ağacın basamaklarında sütun sütun yeniden birikir (heightmap)
- Renkli ampuller ve yıldız yanıp söner
- Sürükleyerek taşınabilir; sağ tık menüsünde *Karı Silkele*, *Sağ Alta Geri Dön*, *Açılışta Başlat* ve *Çıkış* var
- Pil dostu: ağaç sakinken saniyede 4 kare, hareket varken 30 kare çizer; ekran uyuyunca durur (boştayken ~%1–2 CPU)

## Kurulum

Gereken: macOS 11 veya üstü, Xcode Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/Aylin-akagndz/ChristmasTree.git
cd ChristmasTree
./build.sh
ditto build/ChristmasTree.app ~/Applications/ChristmasTree.app
open ~/Applications/ChristmasTree.app
```

`build.sh`, uygulamayı hem Apple Silicon hem Intel Mac'lerde çalışacak şekilde (universal) derler.

> Uygulama Apple Developer ID ile imzalı olmadığı için başka bir Mac'e kopyalandığında macOS uyarı verebilir.
> Kendin derlediğinde bu sorun olmaz.

**Kaldırmak için:** ağaca sağ tıkla → *Çıkış*, sonra `~/Applications/ChristmasTree.app`'i sil.
**Açılışta başlasın istersen:** ağaca sağ tıkla → *Açılışta Başlat* (macOS 13+). Uygulamanın Applications klasöründe durması gerekir.

## Nasıl çalışıyor?

Tüm kod tek bir dosyada: [`Sources/main.swift`](Sources/main.swift). Harici kütüphane yok, sadece Swift ve AppKit.

| Parça | Yaklaşım |
|---|---|
| Pencere | `NSWindow`: `.borderless`, `isOpaque = false`, `backgroundColor = .clear`, `level = .floating` |
| Çizim | `NSView.draw(_:)` içinde `NSRect.fill()` ile piksel kareler; ağaç satır listesiyle tanımlı |
| Animasyon | `Timer` ile oyun döngüsü: durumu güncelle → `needsDisplay = true` → yeniden çiz |
| Fizik | Her tanecik için konum + hız; `vy -= g·dt`, `y += vy·dt` (Euler integrasyonu) |
| Kar birikmesi | Ağacın üst yüzeyi sütunlara bölünmüş; her sütunda kaç kat kar olduğu tutuluyor |
| Etkileşim | `mouseDown/Dragged/Up`: hareket yoksa tıklama (silkele), varsa pencereyi taşı |
| Enerji | Uyarlanabilir kare hızı (4 ↔ 30 FPS), `screensDidSleep` ile duraklatma |

## Proje yapısı

```
Sources/main.swift      Uygulamanın tamamı
Resources/Info.plist    Uygulama paketi ayarları (LSUIElement: Dock'ta gizli)
build.sh                Universal derleme + .app paketi
docs/                   Demo görselleri
```

## Lisans

[MIT](LICENSE)
