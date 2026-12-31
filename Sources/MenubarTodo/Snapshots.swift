import AppKit
import ImageIO
import SwiftUI
import TodoCore
import UniformTypeIdentifiers

/// `make screenshots` runs the app with MENUBAR_TODO_SNAPSHOTS=<dir>. Instead of
/// starting normally it renders the real panel, filled with sample to-dos, into
/// PNGs (2x) and a demo GIF, then quits. Nothing touches your real to-dos or the
/// screen, so the images are reproducible and safe to share.
@MainActor
enum Snapshots {
    static func run(into dir: URL) {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let r = Renderer()

        let list = Scene(items: Sample.list())
        r.still(list, "list", dir)

        let adding = Scene(items: Sample.list())
        adding.store.beginNew()
        r.still(adding, "adding", dir)

        let typing = Scene(items: Sample.list())
        typing.store.beginNew()
        typing.type("Call the dentist")
        typing.store.commit(typing.store.editingID!)
        r.still(typing, "enter-next-row", dir)

        let archive = Scene(items: Sample.list())
        archive.state.tab = .archive
        r.still(archive, "archive", dir)

        let long = Scene(items: Sample.long())
        r.still(long, "scrolling", dir)

        r.still(Scene(items: []), "empty", dir)

        let recording = Scene(items: Sample.list())
        recording.shortcut.isRecording = true
        r.still(recording, "change-shortcut", dir, height: 250)

        r.picker(Sample.list()[1].dueDate, "due-date", dir)

        r.demoGIF(to: dir.appendingPathComponent("demo.gif"))
        print("Wrote screenshots to \(dir.path)")
    }

    /// One panel's worth of models.
    @MainActor
    final class Scene {
        let store: TodoStore
        let state = PanelState()
        let shortcut = GlobalShortcut(register: false) {}

        init(items: [Todo]) { store = TodoStore(items: items) }

        func type(_ text: String) {
            guard let id = store.editingID else { return }
            store.setTitle(text, for: id)
        }
    }

    @MainActor
    final class Renderer {
        private let window: NSWindow

        init() {
            window = NSWindow(
                contentRect: NSRect(x: -4000, y: -4000, width: 760, height: 480),
                styleMask: [.borderless], backing: .buffered, defer: false
            )
            window.isOpaque = false
            window.backgroundColor = .clear
            window.appearance = NSAppearance(named: .darkAqua)
            window.orderFrontRegardless()
        }

        func still(_ scene: Scene, _ name: String, _ dir: URL, height: CGFloat? = nil) {
            let view = Showcase(height: height) { panel(scene) }
            if let png = render(view, scale: 2, settle: 0.6) {
                write(png, to: dir.appendingPathComponent("\(name).png"))
            }
        }

        func picker(_ due: Date?, _ name: String, _ dir: URL) {
            let view = DuePicker(current: due) { _ in }
                .fixedSize()
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.tile))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.edge, lineWidth: 0.5))
                .padding(24)
                .background(Color(hex: 0x161B20))
            if let png = render(view, scale: 2, settle: 0.6) {
                write(png, to: dir.appendingPathComponent("\(name).png"))
            }
        }

        /// ⌘N, type, Return, type, Return, Esc, then check one off and watch it archive.
        func demoGIF(to url: URL) {
            let scene = Scene(items: Sample.list())
            let height: CGFloat = 400
            var frames: [(CGImage, Double)] = []

            func frame(_ hold: Double, settle: Double = 0.3) {
                let view = Showcase(height: height) { panel(scene) }
                if let image = renderImage(view, scale: 2, settle: settle) { frames.append((image, hold)) }
            }
            func typeOut(_ text: String) {
                var typed = ""
                for (i, ch) in text.enumerated() {
                    typed.append(ch)
                    if i % 2 == 1 || i == text.count - 1 {
                        scene.type(typed)
                        frame(0.07, settle: 0.04)
                    }
                }
            }

            frame(1.4)
            scene.store.beginNew();                       frame(0.6)
            typeOut("Call the dentist");                  frame(0.35, settle: 0.05)
            scene.store.commit(scene.store.editingID!);   frame(0.45)
            typeOut("Pick up film from the lab");         frame(0.35, settle: 0.05)
            scene.store.commit(scene.store.editingID!);   frame(0.6)
            scene.store.endEditing();                     frame(0.9)
            let haircut = scene.store.items.first { $0.title == "Book a haircut" }!.id
            scene.store.toggle(haircut)
            scene.state.lingering.insert(haircut);        frame(0.9)
            scene.state.lingering.remove(haircut);        frame(2.0)

            guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, frames.count, nil) else { return }
            CGImageDestinationSetProperties(dest, [
                kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0],
            ] as CFDictionary)
            for (image, delay) in frames {
                CGImageDestinationAddImage(dest, image, [
                    kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: delay],
                ] as CFDictionary)
            }
            CGImageDestinationFinalize(dest)
        }

        private func panel(_ scene: Scene) -> some View {
            PanelView()
                .environmentObject(scene.store)
                .environmentObject(scene.state)
                .environmentObject(scene.shortcut)
        }

        private func render<V: View>(_ view: V, scale: CGFloat, settle: TimeInterval) -> Data? {
            guard let image = renderImage(view, scale: scale, settle: settle) else { return nil }
            return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        }

        /// Lays the view out in the off-screen window, lets SwiftUI settle
        /// (layout, scroll geometry, animations), then draws it at `scale`.
        private func renderImage<V: View>(_ view: V, scale: CGFloat, settle: TimeInterval) -> CGImage? {
            let host = NSHostingView(rootView: view)
            host.sizingOptions = [.intrinsicContentSize]
            window.contentView = host
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
            let size = host.intrinsicContentSize
            window.setContentSize(size)
            host.frame = NSRect(origin: .zero, size: size)
            RunLoop.current.run(until: Date().addingTimeInterval(settle))
            host.layoutSubtreeIfNeeded()

            guard let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
            ) else { return nil }
            rep.size = size
            host.cacheDisplay(in: host.bounds, to: rep)
            return rep.cgImage
        }

        private func write(_ data: Data, to url: URL) {
            do { try data.write(to: url) } catch { print("Could not write \(url.path): \(error)") }
        }
    }
}

// MARK: - Backdrop

private let showcaseClock: String = {
    let day = DateFormatter()
    day.setLocalizedDateFormatFromTemplate("EEEMMMd")
    let time = DateFormatter()
    time.timeStyle = .short
    return day.string(from: Date()) + "  " + time.string(from: Date())
}()

/// The panel hanging under a menu bar on a dark wallpaper, like on screen.
private struct Showcase<Content: View>: View {
    var height: CGFloat?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 6) {
            menuBar
            content.shadow(color: .black.opacity(0.55), radius: 22, y: 12)
            Spacer(minLength: 0)
        }
        .padding(.bottom, 44)
        .frame(width: 760, height: height, alignment: .top)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x3B4A57), Color(hex: 0x1E262E)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        )
    }

    private var menuBar: some View {
        ZStack {
            HStack(spacing: 18) {
                Text("Finder").fontWeight(.bold)
                Text("File")
                Text("Edit")
                Text("View")
                Spacer()
                Image(systemName: "wifi")
                Image(systemName: "battery.75percent")
                Text(showcaseClock)
            }
            // The app's icon, highlighted because the panel is open, centered over it.
            Image(systemName: "checkmark.square")
                .font(.system(size: 15))
                .frame(width: 28, height: 20)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.white.opacity(0.22)))
        }
        .font(.system(size: 13))
        .foregroundStyle(Color(hex: 0xF2F2F2))
        .padding(.horizontal, 14)
        .frame(height: 24)
        .background(Color(hex: 0x14161A).opacity(0.55))
    }
}

// MARK: - Sample data

private enum Sample {
    static let cal = Calendar.current
    static var now: Date { Date() }
    static func day(_ offset: Int) -> Date { cal.startOfDay(for: cal.date(byAdding: .day, value: offset, to: now)!) }
    static func ago(_ minutes: Double) -> Date { now.addingTimeInterval(-minutes * 60) }
    /// Today at a fixed morning time, so the sample reads the same on every run.
    static func at(_ hour: Int, _ minute: Int) -> Date {
        cal.date(bySettingHour: hour, minute: minute, second: 0, of: now)!
    }

    static func list() -> [Todo] {
        [
            Todo(title: "Renew passport before the March trip", createdAt: ago(60 * 50), dueDate: day(-1)),
            Todo(title: "Send Q4 invoices to Harbor & Pine", createdAt: ago(60 * 5), dueDate: day(0)),
            Todo(title: "Book a haircut", createdAt: at(8, 12)),
            Todo(title: "Water the fiddle-leaf fig", createdAt: at(9, 5)),
            Todo(title: "Pick up the new lens", createdAt: ago(60 * 26), dueDate: day(3)),
            Todo(title: "Call Mom back", isDone: true, createdAt: ago(380), completedAt: ago(60)),
            Todo(title: "Pay the electric bill", isDone: true, createdAt: ago(60 * 96), completedAt: ago(120), dueDate: day(1)),
            Todo(title: "Return library books", isDone: true, createdAt: ago(60 * 80), completedAt: ago(30), dueDate: day(-2)),
        ]
    }

    static func long() -> [Todo] {
        let titles = [
            "Renew passport", "Send Q4 invoices", "Book a haircut", "Pick up the new lens",
            "Call the dentist", "Order printer ink", "Return library books", "Email Sam the deck",
            "Fix the bike tyre", "Plan Saturday dinner", "Back up the laptop", "Cancel the old gym plan",
        ]
        return titles.enumerated().map { i, t in Todo(title: t, createdAt: at(8, 4 + i * 3)) }
    }
}
