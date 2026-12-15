import AppKit
import CoreGraphics
import Foundation

public struct DisplayDescriptor: Equatable {
    public let frame: CGRect
    public let displayID: CGDirectDisplayID
    public let key: String
    public let name: String
    public let isBuiltin: Bool
    public let width: Int
    public let height: Int

    public init(
        frame: CGRect,
        displayID: CGDirectDisplayID,
        key: String,
        name: String,
        isBuiltin: Bool,
        width: Int? = nil,
        height: Int? = nil
    ) {
        self.frame = frame
        self.displayID = displayID
        self.key = key
        self.name = name
        self.isBuiltin = isBuiltin
        self.width = width ?? Int(frame.width)
        self.height = height ?? Int(frame.height)
    }
}

@MainActor
public protocol DisplayMonitoring: AnyObject {
    var onDisplaysChanged: (([DisplayDescriptor]) -> Void)? { get set }
    var onScreenParametersChanged: (([DisplayDescriptor]) -> Void)? { get set }
    func start()
    func stop()
    func currentDisplays() -> [DisplayDescriptor]
}

@MainActor
public final class DisplayMonitor: DisplayMonitoring {
    public var onDisplaysChanged: (([DisplayDescriptor]) -> Void)?
    public var onScreenParametersChanged: (([DisplayDescriptor]) -> Void)?

    private var debounceWorkItem: DispatchWorkItem?
    private var observers: [NSObjectProtocol] = []
    private var workspaceObservers: [NSObjectProtocol] = []

    public init() {}

    public func start() {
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

    public func stop() {
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        let nc = NotificationCenter.default
        observers.forEach { nc.removeObserver($0) }
        observers.removeAll()

        let wnc = NSWorkspace.shared.notificationCenter
        workspaceObservers.forEach { wnc.removeObserver($0) }
        workspaceObservers.removeAll()
    }

    public func currentDisplays() -> [DisplayDescriptor] {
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
                frame: screen.frame,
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
