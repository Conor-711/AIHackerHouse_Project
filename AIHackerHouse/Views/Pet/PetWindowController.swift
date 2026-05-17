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
    private var pendingPatAnimation: Bool = false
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

    func playPatAnimation() {
        pendingPatAnimation = true
        webView.evaluateJavaScript("window.playPetPatAnimation && window.playPetPatAnimation();")
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(1200))
            self?.pendingPatAnimation = false
        }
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
                #pat-layer {
                    position: absolute;
                    inset: 0;
                    pointer-events: none;
                    overflow: visible;
                    z-index: 10;
                }
                #pat-hand {
                    position: absolute;
                    width: 58px;
                    height: 58px;
                    left: 92px;
                    top: 18px;
                    opacity: 0;
                    transform-origin: 34% 82%;
                    filter: drop-shadow(0 6px 8px rgba(0,0,0,0.18));
                }
                #pat-hand.patting {
                    animation: pat-hand-motion 980ms cubic-bezier(.2,.9,.22,1) both;
                }
                #pat-impact {
                    position: absolute;
                    left: 75px;
                    top: 84px;
                    width: 46px;
                    height: 16px;
                    opacity: 0;
                }
                #pat-impact.patting {
                    animation: pat-impact-motion 980ms ease-out both;
                }
                @keyframes pat-hand-motion {
                    0% { opacity: 0; transform: translate(34px, -38px) rotate(24deg) scale(0.78); }
                    14% { opacity: 1; transform: translate(16px, -18px) rotate(16deg) scale(0.94); }
                    31% { opacity: 1; transform: translate(-12px, 38px) rotate(-12deg) scale(1.04); }
                    43% { opacity: 1; transform: translate(-7px, 20px) rotate(5deg) scale(0.98); }
                    59% { opacity: 1; transform: translate(-15px, 42px) rotate(-13deg) scale(1.05); }
                    73% { opacity: 1; transform: translate(-6px, 18px) rotate(6deg) scale(0.99); }
                    100% { opacity: 0; transform: translate(27px, -35px) rotate(22deg) scale(0.78); }
                }
                @keyframes pat-impact-motion {
                    0%, 24% { opacity: 0; transform: translateY(0) scale(0.7); }
                    34% { opacity: 1; transform: translateY(-2px) scale(1.08); }
                    45% { opacity: 0; transform: translateY(2px) scale(0.92); }
                    58% { opacity: 0; transform: translateY(0) scale(0.7); }
                    64% { opacity: 1; transform: translateY(-1px) scale(1); }
                    82%, 100% { opacity: 0; transform: translateY(3px) scale(0.88); }
                }
            </style>
        </head>
        <body>
            <div id=\"pet-container\">\(svg)</div>
            <div id=\"pat-layer\" aria-hidden=\"true\">
                <svg id=\"pat-hand\" viewBox=\"0 0 120 120\">
                    <defs>
                        <linearGradient id=\"handSkin\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\">
                            <stop offset=\"0\" stop-color=\"#FFF1E4\"/>
                            <stop offset=\"0.46\" stop-color=\"#FFD2B8\"/>
                            <stop offset=\"1\" stop-color=\"#F6A789\"/>
                        </linearGradient>
                        <linearGradient id=\"handSleeve\" x1=\"0\" y1=\"0\" x2=\"1\" y2=\"1\">
                            <stop offset=\"0\" stop-color=\"#EAF1FF\"/>
                            <stop offset=\"1\" stop-color=\"#AFC7FF\"/>
                        </linearGradient>
                        <radialGradient id=\"palmGlow\" cx=\"42%\" cy=\"36%\" r=\"55%\">
                            <stop offset=\"0\" stop-color=\"#FFFFFF\" stop-opacity=\"0.58\"/>
                            <stop offset=\"1\" stop-color=\"#FFFFFF\" stop-opacity=\"0\"/>
                        </radialGradient>
                    </defs>
                    <path d=\"M22 77 C13 67 14 53 25 47 C33 43 40 48 42 58 L43 31 C44 22 56 21 58 30 L59 55 L62 24 C63 15 76 16 76 25 L76 56 L81 34 C83 25 96 27 94 37 L90 62 L97 50 C102 42 112 48 108 57 L96 83 C88 101 67 108 49 99 C39 94 30 86 22 77 Z\" fill=\"url(#handSkin)\"/>
                    <path d=\"M22 77 C13 67 14 53 25 47 C33 43 40 48 42 58 L43 31 C44 22 56 21 58 30 L59 55 L62 24 C63 15 76 16 76 25 L76 56 L81 34 C83 25 96 27 94 37 L90 62 L97 50 C102 42 112 48 108 57 L96 83 C88 101 67 108 49 99 C39 94 30 86 22 77 Z\" fill=\"url(#palmGlow)\"/>
                    <path d=\"M19 83 C28 102 48 113 68 111 L54 120 L7 99 Z\" fill=\"url(#handSleeve)\"/>
                    <path d=\"M19 83 C28 102 48 113 68 111\" fill=\"none\" stroke=\"#4F6496\" stroke-opacity=\"0.26\" stroke-width=\"3\" stroke-linecap=\"round\"/>
                    <path d=\"M42 60 C47 56 53 56 58 60\" fill=\"none\" stroke=\"#915748\" stroke-opacity=\"0.36\" stroke-width=\"2.2\" stroke-linecap=\"round\"/>
                    <path d=\"M59 57 C64 53 71 54 76 59\" fill=\"none\" stroke=\"#915748\" stroke-opacity=\"0.34\" stroke-width=\"2.2\" stroke-linecap=\"round\"/>
                    <path d=\"M77 58 C82 56 88 58 91 64\" fill=\"none\" stroke=\"#915748\" stroke-opacity=\"0.32\" stroke-width=\"2.2\" stroke-linecap=\"round\"/>
                </svg>
                <svg id=\"pat-impact\" viewBox=\"0 0 120 40\">
                    <path d=\"M10 28 C21 5 34 5 44 28\" fill=\"none\" stroke=\"#FFE56E\" stroke-width=\"7\" stroke-linecap=\"round\"/>
                    <path d=\"M47 28 C58 4 72 4 83 28\" fill=\"none\" stroke=\"#FFD35C\" stroke-width=\"7\" stroke-linecap=\"round\"/>
                    <path d=\"M86 28 C95 10 107 9 114 28\" fill=\"none\" stroke=\"#FFEFA4\" stroke-width=\"7\" stroke-linecap=\"round\"/>
                </svg>
            </div>
            <script>
                window.playPetPatAnimation = function() {
                    const hand = document.getElementById('pat-hand');
                    const impact = document.getElementById('pat-impact');
                    if (!hand || !impact) return;
                    hand.classList.remove('patting');
                    impact.classList.remove('patting');
                    void hand.offsetWidth;
                    hand.classList.add('patting');
                    impact.classList.add('patting');
                };
            </script>
        </body>
        </html>
        """
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard pendingPatAnimation else { return }
        playPatAnimation()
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
    private var textDragAnimator: PetTextDragAnimator?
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
        textDragAnimator = PetTextDragAnimator(petWindow: panel)
        textDragAnimator?.onSequenceComplete = { [weak self] in
            PetStateManager.shared.transition(to: .silent)
            self?.moveWindowForCurrentMode(animated: true)
        }
        textDragAnimator?.onWindowDismissed = { [weak self] in
            PetStateManager.shared.transition(to: .silent)
            self?.moveWindowForCurrentMode(animated: true)
        }

        observeState()
        // Apply initial sprite + position for the current displayMode.
        applyState(animated: false)
    }

    func playPatAnimation() {
        show()
        petView?.playPatAnimation()
    }

    func dragTextWindowFromEdge(text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        show()
        textDragAnimator?.startDragSequence(text: trimmed)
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
