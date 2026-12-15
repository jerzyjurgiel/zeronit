import AppKit
import CoreGraphics
import Foundation

struct DisplayDescriptor: Equatable {
    let screen: NSScreen
    let displayID: CGDirectDisplayID
    let key: String
    let name: String
    let isBuiltin: Bool
    let width: Int
    let height: Int
}

@MainActor
final class DisplayMonitor {
    var onDisplaysChanged: (([DisplayDescriptor]) -> Void)?
    var onScreenParametersChanged: (([DisplayDescriptor]) -> Void)?

    private var debounceWorkItem: DispatchWorkItem?
    private var observers: [NSObjectProtocol] = []
    private var workspaceObservers: [NSObjectProtocol] = []

    func start() {
        let nc = NotificationCenter.default
        let wnc = NSWorkspace.shared.notificationCenter

        observers.append(
            nc.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    guard let self else { return }
                    self.onScreenParametersChanged?(self.currentDisplays())
                    self.scheduleDisplayChange(delay: 1.0)
                }
            }
        )

        workspaceObservers.append(
            wnc.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.scheduleDisplayChange(delay: 1.5)
                }
            }
        )

        workspaceObservers.append(
            wnc.addObserver(
                forName: NSWorkspace.screensDidWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor in
                    self?.scheduleDisplayChange(delay: 1.0)
                }
            }
        )
    }

    func stop() {
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        let nc = NotificationCenter.default
        observers.forEach { nc.removeObserver($0) }
        observers.removeAll()

        let wnc = NSWorkspace.shared.notificationCenter
        workspaceObservers.forEach { wnc.removeObserver($0) }
        workspaceObservers.removeAll()
    }

    func currentDisplays() -> [DisplayDescriptor] {
        NSScreen.screens.compactMap { screen in
            guard let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else {
                return nil
            }
            let isBuiltin = CGDisplayIsBuiltin(id) != 0
            let key: String
            if isBuiltin {
                key = "builtin"
            } else {
                let vendor = CGDisplayVendorNumber(id)
                let model = CGDisplayModelNumber(id)
                let serial = CGDisplaySerialNumber(id)
                if serial != 0 {
                    key = "ext:\(vendor):\(model):\(serial)"
                } else {
                    key = "ext:\(vendor):\(model)"
                }
            }
            let name = screen.localizedName.isEmpty ? "External Display" : screen.localizedName
            return DisplayDescriptor(
                screen: screen,
                displayID: id,
                key: key,
                name: name,
                isBuiltin: isBuiltin,
                width: Int(screen.frame.width),
                height: Int(screen.frame.height)
            )
        }
    }

    private func scheduleDisplayChange(delay: TimeInterval) {
        debounceWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self else { return }
                self.onDisplaysChanged?(self.currentDisplays())
            }
        }
        debounceWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }
}
