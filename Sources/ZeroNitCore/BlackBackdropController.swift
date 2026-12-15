import AppKit
import CoreGraphics
import Foundation

private final class BackdropWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(frame: NSRect) {
        super.init(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        isOpaque = true
        backgroundColor = NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        isExcludedFromWindowsMenu = true
        animationBehavior = .none

        // Sits directly above the system wallpaper and strictly below desktop icons,
        // widgets, Dock, Menu Bar, and all application windows.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

        let view = NSView(frame: NSRect(origin: .zero, size: frame.size))
        view.wantsLayer = true
        view.layer?.backgroundColor = CGColor(red: 0, green: 0, blue: 0, alpha: 1)
        view.autoresizingMask = [.width, .height]
        contentView = view
    }
}

@MainActor
public protocol BlackBackdropControlling: AnyObject {
    var isVisible: Bool { get }
    func show(on displays: [DisplayDescriptor])
    func hideAll()
}

@MainActor
public final class BlackBackdropController: BlackBackdropControlling {
    private var windowsByDisplayID: [CGDirectDisplayID: BackdropWindow] = [:]

    public init() {}

    public var isVisible: Bool {
        !windowsByDisplayID.isEmpty
    }

    public func show(on displays: [DisplayDescriptor]) {
        let targetIDs = Set(displays.map(\.displayID))

        // Close windows for displays that are no longer targeted
        for id in Array(windowsByDisplayID.keys) where !targetIDs.contains(id) {
            if let window = windowsByDisplayID.removeValue(forKey: id) {
                window.orderOut(nil)
                window.close()
            }
        }

        // Create or reposition windows for each target display
        for display in displays {
            let targetFrame = display.frame
            if let existing = windowsByDisplayID[display.displayID] {
                if existing.frame != targetFrame {
                    existing.setFrame(targetFrame, display: true)
                }
                existing.orderFrontRegardless()
            } else {
                let window = BackdropWindow(frame: targetFrame)
                window.setFrame(targetFrame, display: true)
                window.orderFrontRegardless()
                windowsByDisplayID[display.displayID] = window
            }
        }
    }

    public func hideAll() {
        for window in windowsByDisplayID.values {
            window.orderOut(nil)
            window.close()
        }
        windowsByDisplayID.removeAll()
    }
}
