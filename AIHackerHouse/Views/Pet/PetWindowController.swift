import AppKit
import Combine
import WebKit

// MARK: - Passthrough WKWebView
// Routes mouse events to the parent PetWebView so dragging is handled at the AppKit layer
// regardless of what the inline SVG / HTML does.
final class PetPassthroughWebView: WKWebView {
    override func mouseDown(with event: NSEvent) {
        superview?.mouseDown(with: event)
    }
    override func mouseDragged(with event: NSEvent) {
        superview?.mouseDragged(with: event)
    }
    override func mouseUp(with event: NSEvent) {
        superview?.mouseUp(with: event)
    }
    override func rightMouseDown(with event: NSEvent) {
        superview?.rightMouseDown(with: event)
    }
    override var acceptsFirstResponder: Bool { false }
}

// MARK: - Pet WebView
// Hosts a WKWebView that renders the inline SVG with a transparent background.
// Handles drag-to-move and forwards state changes from PetStateManager.
final class PetWebView: NSView, WKNavigationDelegate {
    private var webView: PetPassthroughWebView!
    private var currentSVGName: String = ""
    private var dragStartLocation: NSPoint = .zero
    private var dragStartOrigin: NSPoint = .zero
    private var isDragging: Bool = false

    override var isOpaque: Bool { false }
    override var mouseDownCanMoveWindow: Bool { false }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configureLayer()
        configureWebView()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configureLayer()
        configureWebView()
    }

    private func configureLayer() {
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.isOpaque = false
    }

    private func configureWebView() {
        let config = WKWebViewConfiguration()
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")

        webView = PetPassthroughWebView(frame: bounds, configuration: config)
        webView.navigationDelegate = self
        webView.autoresizingMask = [.width, .height]
        webView.setValue(false, forKey: "drawsBackground")
        webView.wantsLayer = true
        webView.layer?.backgroundColor = NSColor.clear.cgColor
        webView.layer?.isOpaque = false
        webView.enclosingScrollView?.hasVerticalScroller = false
        webView.enclosingScrollView?.hasHorizontalScroller = false
        addSubview(webView)
    }

    func loadSprite(named name: String) {
        guard name != currentSVGName else { return }
        currentSVGName = name

        guard let svg = PetSVGLoader.contents(for: name) else {
            webView.loadHTMLString(emptyHTML, baseURL: nil)
            return
        }
        webView.loadHTMLString(generateHTML(svg: svg), baseURL: nil)
    }

    private var emptyHTML: String {
        "<html><body style=\"margin:0;background:transparent;\"></body></html>"
    }

    private func generateHTML(svg: String) -> String {
        return """
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset=\"UTF-8\">
            <style>
                * { margin: 0; padding: 0; box-sizing: border-box; -webkit-user-select: none; user-select: none; }
                html, body { width: 100%; height: 100%; overflow: hidden; background: transparent; }
                #pet-container { width: 100%; height: 100%; display: flex; align-items: center; justify-content: center; position: relative; overflow: visible; }
                #pet-container svg { width: 100%; height: 100%; }
            </style>
        </head>
        <body>
            <div id=\"pet-container\">\(svg)</div>
        </body>
        </html>
        """
    }

    // MARK: - Drag handling

    override func mouseDown(with event: NSEvent) {
        guard PetStateManager.shared.displayMode != .silent else {
            // Click in silent mode wakes the pet up.
            PetWindowController.shared.requestExitSilent()
            return
        }
        isDragging = false
        dragStartLocation = NSEvent.mouseLocation
        dragStartOrigin = window?.frame.origin ?? .zero
    }

    override func mouseDragged(with event: NSEvent) {
        guard let window else { return }
        guard PetStateManager.shared.displayMode != .silent else { return }
        isDragging = true
        let current = NSEvent.mouseLocation
        let dx = current.x - dragStartLocation.x
        let dy = current.y - dragStartLocation.y
        window.setFrameOrigin(NSPoint(
            x: dragStartOrigin.x + dx,
            y: dragStartOrigin.y + dy
        ))
    }

    override func mouseUp(with event: NSEvent) {
        guard isDragging else { return }
        isDragging = false
        PetWindowController.shared.handleDragEnd()
    }
}

// MARK: - Pet Window
// NSPanel subclass — borderless, transparent, floating across all Spaces.
final class PetWindow: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true
        isMovableByWindowBackground = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.maximumWindow)))
        collectionBehavior = [
            .canJoinAllSpaces,
            .stationary,
            .ignoresCycle,
            .fullScreenAuxiliary,
            .fullScreenDisallowsTiling
        ]
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func animateOrigin(to target: NSPoint, duration: TimeInterval = 0.3, completion: (() -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = duration
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            self.animator().setFrameOrigin(target)
        }, completionHandler: completion)
    }
}

// MARK: - Pet Window Controller

@MainActor
final class PetWindowController {
    static let shared = PetWindowController()

    private var window: PetWindow?
    private var petView: PetWebView?
    private var moodCancellable: AnyCancellable?
    private var modeCancellable: AnyCancellable?
    private var lastActiveOrigin: NSPoint?

    private let petSize = NSSize(width: 180, height: 180)
    private let miniOffsetRatio: CGFloat = 0.5

    private init() {}

    func show() {
        if let window {
            window.orderFrontRegardless()
            return
        }

        let initial = calculateInitialOrigin()
        let panel = PetWindow(contentRect: NSRect(origin: initial, size: petSize))
        let view = PetWebView(frame: NSRect(origin: .zero, size: petSize))
        panel.contentView = view
        panel.orderFrontRegardless()

        window = panel
        petView = view

        observeState()
        // Apply initial sprite + position for the current displayMode.
        applyState(animated: false)
    }

    // MARK: - State observers

    private func observeState() {
        let manager = PetStateManager.shared
        moodCancellable = manager.$mood
            .removeDuplicates()
            .sink { [weak self] _ in
                Task { @MainActor in self?.refreshSprite() }
            }
        modeCancellable = manager.$displayMode
            .removeDuplicates()
            .sink { [weak self] _ in
                Task { @MainActor in self?.applyState(animated: true) }
            }
    }

    private func refreshSprite() {
        guard let petView else { return }
        let manager = PetStateManager.shared
        petView.loadSprite(named: PetSpriteMapping.svgName(for: manager.displayMode, mood: manager.mood))
    }

    private func applyState(animated: Bool) {
        refreshSprite()
        moveWindowForCurrentMode(animated: animated)
    }

    // MARK: - Positioning

    private func calculateInitialOrigin() -> NSPoint {
        guard let screen = NSScreen.main else {
            return NSPoint(x: 200, y: 200)
        }
        let visible = screen.visibleFrame
        // Start parked at right edge, half-hidden.
        let x = visible.maxX - petSize.width + petSize.width * miniOffsetRatio
        let y = visible.midY - petSize.height / 2
        return NSPoint(x: x, y: y)
    }

    private func moveWindowForCurrentMode(animated: Bool) {
        guard let window, let screen = window.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let frame = window.frame
        let mode = PetStateManager.shared.displayMode
        let target: NSPoint

        switch mode {
        case .silent:
            let x = visible.maxX - frame.width + frame.width * miniOffsetRatio
            let y = clamp(frame.minY, lower: visible.minY + 24, upper: visible.maxY - frame.height - 24)
            target = NSPoint(x: x, y: y)
        case .transitioning:
            let x = visible.maxX - frame.width - 12
            let y = clamp(frame.minY, lower: visible.minY + 24, upper: visible.maxY - frame.height - 24)
            target = NSPoint(x: x, y: y)
        case .active:
            let saved = lastActiveOrigin ?? NSPoint(
                x: visible.maxX - frame.width - 96,
                y: visible.minY + 96
            )
            target = NSPoint(
                x: clamp(saved.x, lower: visible.minX + 24, upper: visible.maxX - frame.width - 24),
                y: clamp(saved.y, lower: visible.minY + 24, upper: visible.maxY - frame.height - 24)
            )
        }

        if animated {
            window.animateOrigin(to: target)
        } else {
            window.setFrameOrigin(target)
        }
    }

    private func clamp(_ value: CGFloat, lower: CGFloat, upper: CGFloat) -> CGFloat {
        min(max(value, lower), upper)
    }

    // MARK: - Drag callbacks

    func handleDragEnd() {
        guard let window else { return }
        guard PetStateManager.shared.displayMode != .silent else { return }
        snapToNearestEdge()
        lastActiveOrigin = window.frame.origin
    }

    func snapToNearestEdge() {
        guard let window, let screen = window.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let frame = window.frame
        let candidates: [(CGFloat, NSPoint)] = [
            (abs(frame.minX - visible.minX), NSPoint(x: visible.minX + 12, y: frame.minY)),
            (abs(visible.maxX - frame.maxX), NSPoint(x: visible.maxX - frame.width - 12, y: frame.minY)),
            (abs(visible.maxY - frame.maxY), NSPoint(x: frame.minX, y: visible.maxY - frame.height - 12)),
            (abs(frame.minY - visible.minY), NSPoint(x: frame.minX, y: visible.minY + 12))
        ]
        guard let target = candidates.min(by: { $0.0 < $1.0 })?.1 else { return }
        let clamped = NSPoint(
            x: clamp(target.x, lower: visible.minX + 12, upper: visible.maxX - frame.width - 12),
            y: clamp(target.y, lower: visible.minY + 12, upper: visible.maxY - frame.height - 12)
        )
        window.animateOrigin(to: clamped, duration: 0.2)
    }

    // MARK: - Silent-mode interactions

    /// Click in silent mode triggers a transient peek; the next pipeline event will move state.
    func requestExitSilent() {
        let manager = PetStateManager.shared
        guard manager.displayMode == .silent else { return }
        manager.transition(to: .active)
    }
}
