import AppKit
import ApplicationServices

/// All calls are on the same main queue as the Xiaomi HID and audio callbacks.
final class SkydiveRoute {
    private(set) var selected = false
    private var tap: DispatchWorkItem?
    private var panel: NSPanel?
    private var previous: AudioDeviceInfo?
    private var target: NSRunningApplication?
    private var timer: Timer?
    private var started = Date()
    private let uid = "MiRemoteV2ch_UID"
    var busy: Bool { target != nil }

    func tv(_ phase: RemoteButtonPhase, blocked: Bool) {
        guard phase == .release else { return }
        if let pending = tap {
            pending.cancel()
            tap = nil
            _ = KeyboardInjector.send(.appSwitcher)
            return
        }
        guard !busy, !blocked else { show("请先结束当前语音"); return }
        let item = DispatchWorkItem { [weak self] in
            guard let self, !self.busy else { return }
            self.tap = nil
            self.selected.toggle()
            self.show(self.selected ? "Skydive · 语音操控" : "网易叭哥说 · 语音输入",
                      symbol: self.selected ? "waveform" : "mic.fill")
        }
        tap = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.30, execute: item)
    }

    static func modeBanner(_ message: String, symbol: String) -> NSView {
        let label = NSTextField(labelWithString: message)
        label.font = .systemFont(ofSize: 60, weight: .semibold)
        label.textColor = .white
        label.sizeToFit()
        let icon = NSImageView()
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 56, weight: .medium))
        icon.contentTintColor = .white
        icon.imageScaling = .scaleProportionallyDown
        let height: CGFloat = 156
        let textX: CGFloat = icon.image == nil ? 52 : 150
        let width = ceil(textX + label.frame.width + 52)
        let banner = NSView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        banner.wantsLayer = true
        banner.layer?.cornerRadius = 44
        banner.layer?.cornerCurve = .continuous
        banner.layer?.backgroundColor = NSColor(srgbRed: 0.055, green: 0.065, blue: 0.09, alpha: 0.80).cgColor
        banner.layer?.borderWidth = 1
        banner.layer?.borderColor = NSColor.white.withAlphaComponent(0.16).cgColor
        icon.frame = NSRect(x: 50, y: 40, width: 76, height: 76)
        label.setFrameOrigin(NSPoint(x: textX, y: floor((height - label.frame.height) / 2)))
        banner.addSubview(icon)
        banner.addSubview(label)
        return banner
    }

    func show(_ message: String, symbol: String? = nil) {
        panel?.orderOut(nil)
        let banner = symbol.map { Self.modeBanner(message, symbol: $0) }
        let size = banner?.frame.size ?? NSSize(width: 420, height: 56)
        let window = NSPanel(contentRect: NSRect(origin: .zero, size: size),
                             styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.level = .floating
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        if let banner {
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = true
            window.contentView = banner
        } else {
            let label = NSTextField(labelWithString: message)
            label.font = .systemFont(ofSize: 16, weight: .medium)
            label.alignment = .center
            label.frame = NSRect(x: 4, y: 16, width: 412, height: 24)
            window.contentView?.addSubview(label)
        }
        window.center()
        window.orderFrontRegardless()
        panel = window
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak window] in window?.orderOut(nil) }
    }

    private func attribute(_ node: AXUIElement, _ key: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(node, key as CFString, &value) == .success else { return nil }
        return value
    }

    private func children(_ node: AXUIElement, _ key: String = "AXChildren") -> [AXUIElement] {
        attribute(node, key) as? [AXUIElement] ?? []
    }

    private func button(_ names: [String], menu: Bool = false) -> AXUIElement? {
        guard let target, !target.isTerminated else { return nil }
        let app = AXUIElementCreateApplication(target.processIdentifier)
        AXUIElementSetMessagingTimeout(app, 0.15)
        var nodes: [AXUIElement]
        if menu {
            guard let bar = attribute(app, "AXMenuBar"), CFGetTypeID(bar) == AXUIElementGetTypeID(),
                  let session = children(bar as! AXUIElement).first(where: {
                      attribute($0, "AXTitle") as? String == "Session"
                  }) else { return nil }
            nodes = children(session).flatMap { children($0) }
        } else {
            nodes = children(app, "AXWindows")
        }
        var index = 0
        while index < min(nodes.count, 160) {
            let node = nodes[index]
            index += 1
            if menu || attribute(node, "AXRole") as? String == "AXButton" {
                if ["AXTitle", "AXDescription", "AXHelp"].contains(where: {
                    names.contains(attribute(node, $0) as? String ?? "")
                }), attribute(node, "AXEnabled") as? Bool != false { return node }
            }
            if !menu { nodes += children(node) }
        }
        return nil
    }

    private func press(_ button: AXUIElement?) -> Bool {
        guard let button else { return false }
        return AXUIElementPerformAction(button, kAXPressAction as CFString) == .success
    }

    private let unmute = ["Unmute microphone", "Unmute", "取消静音"]
    private let mute = ["Mute microphone", "Mute", "麦克风静音", "静音"]
    private var ending = false
    func begin() -> Bool {
        guard !busy, AXIsProcessTrusted(),
              let app = NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.sky.dive").first,
              let device = CoreAudioDeviceCatalog.inputDevices().first(where: { $0.uid == uid }),
              let current = CoreAudioDeviceCatalog.defaultInputDevice() else {
            show("请打开 Skydive 并检查辅助功能和 MiRemoteV")
            return false
        }
        target = app
        let action = button(unmute) ?? button(["Start Voice"], menu: true)
        guard let action else {
            target = nil
            show("请先在 Skydive 静音或结束当前语音")
            return false
        }
        previous = current
        guard CoreAudioDeviceCatalog.setDefaultInputDevice(device) == 0,
              CoreAudioDeviceCatalog.defaultInputDevice()?.uid == uid else {
            restore()
            show("无法切换至遥控器麦克风")
            return false
        }
        started = Date()
        ending = false
        AppLogger.shared.write("SKYDIVE voice phase=start")
        timer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { [weak self] _ in
            self?.check()
        }
        guard press(action) else { end(); return false }
        return true
    }

    private func check() {
        if target?.isTerminated == true { restore(); return }
        if ending { silence(); return }
        if CoreAudioDeviceCatalog.defaultInputDevice()?.uid != uid || Date().timeIntervalSince(started) > 120 {
            end()
        }
    }

    func end() {
        guard busy, !ending else { return }
        ending = true
        started = Date()
        silence()
    }

    private func silence() {
        if button(unmute) != nil || target?.isTerminated == true {
            restore()
        } else if let control = button(mute) {
            let muted = press(control)
            AppLogger.shared.write("SKYDIVE mute requested success=\(muted)")
        } else if Date().timeIntervalSince(started) > 1.5 {
            if button(["Start Voice"], menu: true) != nil {
                restore()
            } else if Date().timeIntervalSince(started) > 6 {
                let stopped = press(button(["Stop Skydive"], menu: true))
                AppLogger.shared.write("SKYDIVE fallback_stop success=\(stopped)")
                if stopped { return }
                show("未确认静音，请检查 Skydive 麦克风")
            }
        }
    }

    private func restore() {
        timer?.invalidate()
        timer = nil
        if let previous, CoreAudioDeviceCatalog.defaultInputDevice()?.uid == uid,
           CoreAudioDeviceCatalog.setDefaultInputDevice(previous) != 0 {
            show("请检查系统默认麦克风")
        }
        previous = nil
        target = nil
        AppLogger.shared.write("SKYDIVE voice phase=closed")
    }
}
