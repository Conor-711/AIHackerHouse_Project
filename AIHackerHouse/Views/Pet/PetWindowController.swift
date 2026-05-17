import AppKit
import SwiftUI

@MainActor
final class PetWindowController {
    static let shared = PetWindowController()

    private var window: NSPanel?

    private init() {}

    func show() {
        if let window {
            window.orderFrontRegardless()
            return
        }
        let panel = NSPanel(
            contentRect: NSRect(x: 1200, y: 420, width: 220, height: 210),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = PetHostingView(rootView: PetView(state: PetStateManager.shared))
        panel.orderFront(nil)
        window = panel
        attachToRightEdgeIfNeeded()
    }

    func attachToRightEdgeIfNeeded() {
        guard let window, let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let frame = window.frame
        let x = visible.maxX - frame.width - 24
        let y = min(max(frame.minY, visible.minY + 24), visible.maxY - frame.height - 24)
        window.setFrameOrigin(NSPoint(x: x, y: y))
    }

    func snapToNearestEdge() {
        guard let window, let screen = window.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let frame = window.frame
        let distances: [(CGFloat, NSPoint)] = [
            (abs(frame.minX - visible.minX), NSPoint(x: visible.minX + 12, y: frame.minY)),
            (abs(visible.maxX - frame.maxX), NSPoint(x: visible.maxX - frame.width - 12, y: frame.minY)),
            (abs(visible.maxY - frame.maxY), NSPoint(x: frame.minX, y: visible.maxY - frame.height - 12)),
            (abs(frame.minY - visible.minY), NSPoint(x: frame.minX, y: visible.minY + 12))
        ]
        guard let target = distances.min(by: { $0.0 < $1.0 })?.1 else { return }
        let clamped = NSPoint(
            x: min(max(target.x, visible.minX + 12), visible.maxX - frame.width - 12),
            y: min(max(target.y, visible.minY + 12), visible.maxY - frame.height - 12)
        )
        window.setFrameOrigin(clamped)
    }
}

private final class PetHostingView: NSHostingView<PetView> {
    private var dragStartLocation: NSPoint?
    private var dragStartOrigin: NSPoint?

    override func mouseDown(with event: NSEvent) {
        dragStartLocation = NSEvent.mouseLocation
        dragStartOrigin = window?.frame.origin
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window, let dragStartLocation, let dragStartOrigin else { return }
        let current = NSEvent.mouseLocation
        let delta = NSPoint(x: current.x - dragStartLocation.x, y: current.y - dragStartLocation.y)
        window.setFrameOrigin(NSPoint(x: dragStartOrigin.x + delta.x, y: dragStartOrigin.y + delta.y))
    }

    override func mouseUp(with event: NSEvent) {
        dragStartLocation = nil
        dragStartOrigin = nil
        PetWindowController.shared.snapToNearestEdge()
    }
}
