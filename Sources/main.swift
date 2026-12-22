import AppKit
import ServiceManagement

// Pixel boyutları
let P: CGFloat = 6        // ağaç pikseli
let S: CGFloat = 3        // kar pikseli (daha ince, kabarık görünsün)
let WIN_W: CGFloat = 170
let WIN_H: CGFloat = 220

struct Flake {
    var x: CGFloat, y: CGFloat, vx: CGFloat, vy: CGFloat
    var life: CGFloat = 1
    var landed = false
    var size: CGFloat
}

// Ağacın satırları: (y, x başlangıç, x bitiş) — 20 piksellik ızgarada
let trunkRows: [(CGFloat, CGFloat, CGFloat)] = [(0, 9, 11), (1, 9, 11)]
let treeRows: [(CGFloat, CGFloat, CGFloat)] = [
    // alt kat
    (2, 2, 18), (3, 3, 17), (4, 4, 16), (5, 5, 15),
    // orta kat
    (6, 4, 16), (7, 5, 15), (8, 6, 14), (9, 7, 13),
    // üst kat
    (10, 6, 14), (11, 7, 13), (12, 8, 12), (13, 9, 11),
]
let TREE_H: CGFloat = 14

// Işık dizileri: sol uç, sağ uç, sarkma, ampul sayısı
let garlands: [(NSPoint, NSPoint, CGFloat, Int)] = [
    (NSPoint(x: 3.3, y: 3.4), NSPoint(x: 16.7, y: 4.6), 1.0, 6),
    (NSPoint(x: 5.3, y: 7.6), NSPoint(x: 14.7, y: 6.5), 0.8, 4),
    (NSPoint(x: 7.4, y: 10.5), NSPoint(x: 12.6, y: 11.5), 0.6, 3),
]

final class PetView: NSView {
    var ox: CGFloat { (bounds.width - 20 * P) / 2 }
    let oy: CGFloat = 4

    // Kar sütunları: x = 2P ... 18P
    let cols = Int(16 * P / S)
    var surf: [CGFloat] = []     // her sütunda ağacın üst yüzeyi (P biriminde)
    var snow: [Int] = []
    var maxSnow: [Int] = []

    var falling: [Flake] = []   // silkelenince dökülen karlar
    var ambient: [Flake] = []   // gökten yağan karlar
    var t: CGFloat = 0
    var shake: CGFloat = 0
    var spawnAcc: CGFloat = 0

    var dragStart: NSPoint = .zero
    var winStart: NSPoint = .zero
    var moved = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        for c in 0..<cols {
            let cx = 2 + (CGFloat(c) + 0.5) * S / P
            var top: CGFloat = 0
            for (y, x0, x1) in treeRows where cx >= x0 && cx < x1 { top = max(top, y + 1) }
            surf.append(top)
            maxSnow.append(top > 0 ? Int.random(in: 2...3) : 0)
        }
        snow = maxSnow
        schedule(fast: false)
        // Ekran uyuyunca tamamen dur
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.timer?.invalidate(); self?.timer = nil
        }
        nc.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.lastTick = CACurrentMediaTime(); self?.schedule(fast: false)
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    // Silkelenince ağaç tepeden sallanır: yükseklik arttıkça kayma artar
    var shakeAmp: CGFloat { shake > 0 ? sin(t * 45) * 4 * min(1, shake / 0.3) : 0 }
    func sway(_ yP: CGFloat) -> CGFloat { (shakeAmp * yP / TREE_H).rounded() }

    var snowX0: CGFloat { ox + 2 * P }
    func snowTop(_ c: Int) -> CGFloat { oy + surf[c] * P + CGFloat(snow[c]) * S }

    // MARK: - Güncelleme
    // Pil tasarrufu: bir şey hareket ederken saniyede 30 kare,
    // ağaç karla dolu ve sakinken sadece 4 kare (ışıklar için yeterli).
    var timer: Timer?
    var fastMode = false
    var lastTick = CACurrentMediaTime()

    func schedule(fast: Bool) {
        timer?.invalidate()
        fastMode = fast
        let interval = fast ? 1.0 / 30.0 : 1.0 / 4.0
        let tm = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.tick() }
        tm.tolerance = interval * 0.2
        RunLoop.main.add(tm, forMode: .common)
        timer = tm
    }

    var isBusy: Bool { shake > 0 || !falling.isEmpty || !ambient.isEmpty || snow != maxSnow }

    func tick() {
        let now = CACurrentMediaTime()
        let dt = CGFloat(min(0.1, now - lastTick))
        lastTick = now
        t += dt
        shake = max(0, shake - dt)

        // Kar sadece ağaç tekrar dolarken yağar
        if snow != maxSnow { spawnAcc += dt * 5 } else { spawnAcc = 0 }
        while spawnAcc >= 1 {
            spawnAcc -= 1
            let overTree = CGFloat.random(in: 0...1) < 0.7
            let x = overTree ? CGFloat.random(in: (snowX0 + 6)...(snowX0 + CGFloat(cols) * S - 6))
                             : CGFloat.random(in: 0...bounds.width)
            ambient.append(Flake(x: x, y: bounds.height + 4, vx: 0,
                                 vy: -CGFloat.random(in: 22...40), size: [2, 2, 3].randomElement()!))
        }

        for i in ambient.indices {
            var f = ambient[i]
            if f.landed {
                f.life -= dt * 0.8
            } else {
                f.x += sin(t * 1.7 + f.y * 0.05) * 0.25
                f.y += f.vy * dt
                let c = Int(((f.x - snowX0) / S).rounded(.down))
                if c >= 0 && c < cols && surf[c] > 0 {
                    let top = snowTop(c)
                    if f.y <= top && f.y > top - 8 {
                        if snow[c] < maxSnow[c] {
                            var target = c
                            for n in [c - 1, c + 1] where n >= 0 && n < cols && surf[n] == surf[c] {
                                if snow[n] < snow[target] - 1 && snow[n] < maxSnow[n] { target = n }
                            }
                            snow[target] += 1
                            f.life = 0
                        } else {
                            f.landed = true; f.y = top
                        }
                    }
                }
                if f.y <= oy { f.y = oy; f.landed = true }
            }
            ambient[i] = f
        }
        ambient.removeAll { $0.life <= 0 }

        for i in falling.indices {
            var f = falling[i]
            if f.landed {
                f.life -= dt * 0.7
            } else {
                f.vy -= 520 * dt
                f.x += f.vx * dt
                f.y += f.vy * dt
                f.vx *= 0.99
                if f.y <= oy { f.y = oy; f.landed = true }
            }
            falling[i] = f
        }
        falling.removeAll { $0.life <= 0 }

        needsDisplay = true
        if isBusy != fastMode { schedule(fast: isBusy) }
    }

    func shakeOff() {
        for c in 0..<cols {
            for h in 0..<snow[c] {
                let cx = snowX0 + CGFloat(c) * S
                let dir: CGFloat = cx < bounds.midX ? -1 : 1
                falling.append(Flake(x: cx, y: oy + surf[c] * P + CGFloat(h) * S,
                                     vx: dir * CGFloat.random(in: 15...100) + CGFloat.random(in: -20...20),
                                     vy: CGFloat.random(in: 40...170),
                                     size: S))
            }
            snow[c] = 0
        }
        shake = 0.6
        lastTick = CACurrentMediaTime()
        if !fastMode { schedule(fast: true) }
    }

    // MARK: - Çizim
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: NSColor) {
        color.setFill()
        NSRect(x: ox + x * P + sway(y), y: oy + y * P, width: w * P, height: h * P).fill()
    }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.shouldAntialias = false
        NSColor.clear.setFill()
        bounds.fill()

        let green = NSColor(red: 0.18, green: 0.55, blue: 0.27, alpha: 1)
        let light = NSColor(red: 0.29, green: 0.68, blue: 0.34, alpha: 1)
        let dark = NSColor(red: 0.11, green: 0.40, blue: 0.20, alpha: 1)
        let trunk = NSColor(red: 0.45, green: 0.28, blue: 0.16, alpha: 1)
        let trunkDark = NSColor(red: 0.33, green: 0.20, blue: 0.11, alpha: 1)

        // Yer gölgesi
        NSColor(white: 0, alpha: 0.15).setFill()
        NSBezierPath(ovalIn: NSRect(x: ox + 3 * P, y: oy - 3, width: 14 * P, height: 6)).fill()

        // Gövde
        for (y, x0, x1) in trunkRows {
            rect(x0, y, x1 - x0, 1, trunk)
            rect(x1 - 0.5, y, 0.5, 1, trunkDark)
        }
        // Yapraklar: her satırın alt kenarı koyu, sol ucu açık, sağ ucu gölgeli
        for (y, x0, x1) in treeRows {
            rect(x0, y, x1 - x0, 1, green)
            rect(x0, y + 0.5, 1, 0.5, light)
            rect(x1 - 1, y, 1, 1, dark)
            if [2, 6, 10].contains(y) { rect(x0, y, x1 - x0, 0.5, dark) }
        }

        drawLights()
        drawSnow()
        drawStar()

        for f in falling + ambient {
            NSColor(white: 1, alpha: max(0, min(1, f.life))).setFill()
            NSRect(x: f.x.rounded(), y: f.y.rounded(), width: f.size, height: f.size).fill()
        }
    }

    func garlandPoint(_ g: (NSPoint, NSPoint, CGFloat, Int), _ u: CGFloat) -> NSPoint {
        let (a, b, sag, _) = g
        let cx = (a.x + b.x) / 2, cy = (a.y + b.y) / 2 - sag * 2
        let x = (1 - u) * (1 - u) * a.x + 2 * (1 - u) * u * cx + u * u * b.x
        let y = (1 - u) * (1 - u) * a.y + 2 * (1 - u) * u * cy + u * u * b.y
        return NSPoint(x: ox + x * P + sway(y), y: oy + y * P)
    }

    func drawLights() {
        let wire = NSColor(red: 0.07, green: 0.22, blue: 0.11, alpha: 1)
        let colors: [NSColor] = [
            NSColor(red: 1.0, green: 0.25, blue: 0.25, alpha: 1),
            NSColor(red: 1.0, green: 0.85, blue: 0.20, alpha: 1),
            NSColor(red: 0.30, green: 0.65, blue: 1.0, alpha: 1),
            NSColor(red: 1.0, green: 0.50, blue: 0.85, alpha: 1),
            NSColor(red: 1.0, green: 0.60, blue: 0.15, alpha: 1),
        ]
        var idx = 0
        for g in garlands {
            wire.setStroke()
            let path = NSBezierPath()
            path.lineWidth = 1.5
            path.move(to: garlandPoint(g, 0))
            for k in 1...24 { path.line(to: garlandPoint(g, CGFloat(k) / 24)) }
            path.stroke()

            let n = g.3
            for k in 0..<n {
                let p = garlandPoint(g, (CGFloat(k) + 0.5) / CGFloat(n))
                let c = colors[idx % colors.count]
                let phase = sin(t * 2.6 + CGFloat(idx) * 2.1)
                let on = phase > -0.3 || shake > 0
                idx += 1
                if on {
                    c.withAlphaComponent(0.22 + 0.15 * max(0, phase)).setFill()
                    NSBezierPath(ovalIn: NSRect(x: p.x - 7, y: p.y - 9, width: 14, height: 14)).fill()
                }
                (on ? c : c.blended(withFraction: 0.6, of: .black)!).setFill()
                NSRect(x: (p.x - 2.5).rounded(), y: (p.y - 6).rounded(), width: 5, height: 6).fill()
                if on {
                    NSColor(white: 1, alpha: 0.7).setFill()
                    NSRect(x: (p.x - 1.5).rounded(), y: (p.y - 3).rounded(), width: 1.5, height: 2).fill()
                }
                wire.setFill()
                NSRect(x: (p.x - 1.5).rounded(), y: p.y.rounded() - 1, width: 3, height: 2).fill()
            }
        }
    }

    func drawStar() {
        let gold = NSColor(red: 1.0, green: 0.84, blue: 0.22, alpha: 1)
        let pattern = ["...X...", "..XXX..", "XXXXXXX", ".XXXXX.", "..XXX..", ".XX.XX.", ".X...X."]
        let cell: CGFloat = 3
        let sx = ox + 10 * P - 3.5 * cell + sway(15)
        let sy = oy + 14 * P - 2
        let pulse = 0.18 + 0.12 * sin(t * 3)
        NSColor(red: 1, green: 0.95, blue: 0.6, alpha: pulse).setFill()
        NSBezierPath(ovalIn: NSRect(x: sx - 6, y: sy - 6, width: 7 * cell + 12, height: 7 * cell + 12)).fill()
        for (r, row) in pattern.enumerated() {
            for (k, ch) in row.enumerated() where ch == "X" {
                gold.setFill()
                NSRect(x: sx + CGFloat(k) * cell, y: sy + CGFloat(6 - r) * cell, width: cell, height: cell).fill()
            }
        }
        NSColor(white: 1, alpha: 0.85).setFill()
        NSRect(x: sx + 3 * cell, y: sy + 4 * cell, width: cell, height: cell).fill()
    }

    func drawSnow() {
        let shadow = NSColor(red: 0.80, green: 0.87, blue: 0.95, alpha: 1)
        for c in 0..<cols where snow[c] > 0 {
            let yP = surf[c]
            let x = snowX0 + CGFloat(c) * S + sway(yP)
            let by = oy + yP * P
            shadow.setFill()
            NSRect(x: x, y: by, width: S, height: S).fill()
            if snow[c] > 1 {
                NSColor.white.setFill()
                NSRect(x: x, y: by + S, width: S, height: CGFloat(snow[c] - 1) * S).fill()
            } else {
                NSColor.white.setFill()
                NSRect(x: x, y: by + 1, width: S, height: S - 1).fill()
            }
            // ışıltı
            if snow[c] >= 3 && sin(t * 3 + CGFloat(c) * 1.3) > 0.93 {
                NSColor(red: 0.75, green: 0.9, blue: 1, alpha: 1).setFill()
                NSRect(x: x, y: by + 2 * S, width: S, height: S).fill()
            }
        }
    }

    // MARK: - Fare
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        dragStart = NSEvent.mouseLocation
        winStart = window?.frame.origin ?? .zero
        moved = false
    }

    override func mouseDragged(with event: NSEvent) {
        let p = NSEvent.mouseLocation
        let d = NSPoint(x: p.x - dragStart.x, y: p.y - dragStart.y)
        if abs(d.x) + abs(d.y) > 3 { moved = true }
        if moved { window?.setFrameOrigin(NSPoint(x: winStart.x + d.x, y: winStart.y + d.y)) }
    }

    override func mouseUp(with event: NSEvent) {
        if !moved { shakeOff() }
    }

    override func rightMouseDown(with event: NSEvent) {
        let menu = NSMenu()
        menu.addItem(withTitle: "Karı Silkele", action: #selector(menuShake), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Sağ Alta Geri Dön", action: #selector(menuReset), keyEquivalent: "").target = self
        if #available(macOS 13.0, *) {
            let item = NSMenuItem(title: "Açılışta Başlat", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
            item.target = self
            item.state = SMAppService.mainApp.status == .enabled ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Çıkış", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
    @objc func menuShake() { shakeOff() }
    // Mac açılınca ağacın kendiliğinden başlaması (Giriş Öğeleri)
    @objc func toggleLaunchAtLogin() {
        guard #available(macOS 13.0, *) else { return }
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            let alert = NSAlert(error: error)
            alert.informativeText = "Sistem Ayarları → Genel → Giriş Öğeleri'nden elle de ekleyebilirsin."
            alert.runModal()
        }
    }
    @objc func menuReset() { (NSApp.delegate as? AppDelegate)?.placeBottomRight() }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!

    func applicationDidFinishLaunching(_ n: Notification) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: WIN_W, height: WIN_H),
                          styleMask: [.borderless], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        window.contentView = PetView(frame: NSRect(x: 0, y: 0, width: WIN_W, height: WIN_H))
        placeBottomRight()
        window.orderFrontRegardless()
    }

    func placeBottomRight() {
        guard let screen = NSScreen.main else { return }
        let f = screen.visibleFrame
        window.setFrameOrigin(NSPoint(x: f.maxX - WIN_W - 16, y: f.minY))
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)   // Dock'ta görünmesin
app.run()
