import AppKit
import Combine
import SwiftUI

@MainActor
final class PetWindowController {
    static let shared = PetWindowController()

    private var window: NSPanel?
    private var modeCancellable: AnyCancellable?
    private var lastActiveOrigin: NSPoint?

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
        panel.ignoresMouseEvents = false
        panel.acceptsMouseMovedEvents = true
        let hosting = PetHostingView(rootView: PetView(state: PetStateManager.shared))
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        hosting.layer?.isOpaque = false
        panel.contentView = hosting
        panel.orderFront(nil)
        window = panel
        observeDisplayMode()
        applyDisplayMode(PetStateManager.shared.displayMode, animated: false)
    }

    func attachToRightEdgeIfNeeded() {
        guard let window, let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let frame = window.frame
        let x = visible.maxX - frame.width * 0.46
        let y = min(max(frame.minY, visible.minY + 24), visible.maxY - frame.height - 24)
        animateWindow(to: NSPoint(x: x, y: y), animated: true)
    }

    func snapToNearestEdge() {
        guard let window, let screen = window.screen ?? NSScreen.main else { return }
        guard PetStateManager.shared.displayMode != .silent else {
            attachToRightEdgeIfNeeded()
            return
        }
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
        lastActiveOrigin = clamped
        animateWindow(to: clamped, animated: true)
    }

    private func observeDisplayMode() {
        modeCancellable = PetStateManager.shared.$displayMode
            .removeDuplicates()
            .sink { [weak self] mode in
                Task { @MainActor in
                    self?.applyDisplayMode(mode, animated: true)
                }
            }
    }

    private func applyDisplayMode(_ mode: PetDisplayMode, animated: Bool) {
        guard let window, let screen = window.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let frame = window.frame
        let target: NSPoint

        switch mode {
        case .silent:
            target = NSPoint(
                x: visible.maxX - frame.width * 0.46,
                y: min(max(frame.minY, visible.minY + 24), visible.maxY - frame.height - 24)
            )
        case .transitioning:
            let currentY = min(max(frame.minY, visible.minY + 24), visible.maxY - frame.height - 24)
            target = NSPoint(x: visible.maxX - frame.width - 18, y: currentY)
        case .active:
            let saved = lastActiveOrigin ?? NSPoint(
                x: visible.maxX - frame.width - 96,
                y: visible.minY + 96
            )
            target = NSPoint(
                x: min(max(saved.x, visible.minX + 24), visible.maxX - frame.width - 24),
                y: min(max(saved.y, visible.minY + 24), visible.maxY - frame.height - 24)
            )
        }

        animateWindow(to: target, animated: animated)
    }

    private func animateWindow(to origin: NSPoint, animated: Bool) {
        guard let window else { return }
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.32
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                window.animator().setFrameOrigin(origin)
            }
        } else {
            window.setFrameOrigin(origin)
        }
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
        guard PetStateManager.shared.displayMode != .silent else { return }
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
