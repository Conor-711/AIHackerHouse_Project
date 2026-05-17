import AppKit
import Foundation

@MainActor
final class InputMonitor {
    var onCaptureTrigger: (() -> Void)?
    var onThreeFingerDoubleTap: (() -> Void)?

    private var keyMonitor: Any?
    private var touchObserver: NSObjectProtocol?
    private var lastOptionTapAt: Date?
    private var lastThreeFingerTapAt: Date?
    private var threeFingerTouchBeganAt: Date?
    private let doubleTapThreshold: TimeInterval = 0.35
    private let tapMaxDuration: TimeInterval = 0.25

    func start() {
        stop()
        keyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged]) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleFlagsChanged(event)
            }
        }
        touchObserver = NotificationCenter.default.addObserver(
            forName: .multitouchRawTouchCountChanged,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let count = notification.userInfo?["fingerCount"] as? Int else { return }
            Task { @MainActor [weak self] in
                self?.handleTouchCount(count)
            }
        }
        let multitouchStarted = MultitouchBridge.shared.start()
        AppLogger.info("Input monitor started. Three-finger bridge active: \(multitouchStarted). Double Option remains enabled as fallback.")
    }

    func stop() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
        if let touchObserver {
            NotificationCenter.default.removeObserver(touchObserver)
            self.touchObserver = nil
        }
    }

    private func handleFlagsChanged(_ event: NSEvent) {
        guard event.modifierFlags.intersection(.deviceIndependentFlagsMask).contains(.option) else { return }
        let now = Date()
        if let lastOptionTapAt, now.timeIntervalSince(lastOptionTapAt) <= doubleTapThreshold {
            self.lastOptionTapAt = nil
            onCaptureTrigger?()
        } else {
            lastOptionTapAt = now
        }
    }

    private func handleTouchCount(_ count: Int) {
        let now = Date()
        if count >= 3, threeFingerTouchBeganAt == nil {
            threeFingerTouchBeganAt = now
        }
        if count == 0, let beganAt = threeFingerTouchBeganAt {
            let duration = now.timeIntervalSince(beganAt)
            threeFingerTouchBeganAt = nil
            guard duration <= tapMaxDuration else { return }
            if let lastThreeFingerTapAt, now.timeIntervalSince(lastThreeFingerTapAt) <= doubleTapThreshold {
                self.lastThreeFingerTapAt = nil
                onThreeFingerDoubleTap?()
                onCaptureTrigger?()
            } else {
                lastThreeFingerTapAt = now
            }
        }
    }
}
