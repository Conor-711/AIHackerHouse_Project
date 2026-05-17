import AppKit
import Foundation

final class PetTextDragWindow: NSPanel {
    var onCloseRequested: (() -> Void)?

    init(text: String) {
        let size = NSSize(width: 300, height: 210)
        super.init(
            contentRect: NSRect(x: -9999, y: -9999, width: size.width, height: size.height),
            styleMask: [.titled, .closable, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        title = "Pet Note"
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.maximumWindow)) - 1)
        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        backgroundColor = .white
        collectionBehavior = [
            .canJoinAllSpaces,
            .stationary,
            .ignoresCycle,
            .fullScreenAuxiliary,
            .fullScreenDisallowsTiling
        ]
        contentView = PetTextNoteView(text: text)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func close() {
        super.close()
        let callback = onCloseRequested
        onCloseRequested = nil
        DispatchQueue.main.async { callback?() }
    }

    func setPositionSafe(_ point: NSPoint) {
        if Thread.isMainThread {
            setFrameOrigin(point)
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.setFrameOrigin(point)
            }
        }
    }
}

final class PetTextNoteView: NSView {
    private static let defaultSize = NSSize(width: 300, height: 210)
    private let scrollView = NSScrollView()
    private let textView = NSTextView()

    init(text: String) {
        super.init(frame: NSRect(origin: .zero, size: Self.defaultSize))
        setup(text: text)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setup(text: String) {
        wantsLayer = true
        layer?.backgroundColor = NSColor.white.cgColor

        let header = NSTextField(labelWithString: "🐾 Pet Note")
        header.font = NSFont.systemFont(ofSize: 14, weight: .semibold)
        header.textColor = NSColor.labelColor
        header.frame = NSRect(x: 14, y: bounds.height - 34, width: bounds.width - 28, height: 22)
        header.autoresizingMask = [.width, .minYMargin]
        addSubview(header)

        scrollView.frame = NSRect(x: 12, y: 12, width: bounds.width - 24, height: bounds.height - 54)
        scrollView.autoresizingMask = [.width, .height]
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.borderType = .noBorder
        scrollView.drawsBackground = true
        scrollView.backgroundColor = NSColor(calibratedWhite: 0.98, alpha: 1)

        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 10, height: 10)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.widthTracksTextView = true
        textView.autoresizingMask = [.width]
        textView.font = NSFont.systemFont(ofSize: 13, weight: .regular)
        textView.textColor = NSColor.labelColor
        textView.string = text

        scrollView.documentView = textView
        addSubview(scrollView)
    }
}

@MainActor
final class PetTextDragAnimator {
    enum ScreenDirection {
        case left, top, right
    }

    enum DragStage {
        case idle
        case walkingOffscreen
        case waiting
        case draggingBack
    }

    private weak var petWindow: PetWindow?
    private var dragWindow: PetTextDragWindow?
    private var syncTimer: Timer?
    private var petAnimTimer: Timer?
    private var stage: DragStage = .idle
    private var screenDirection: ScreenDirection = .right
    private var windowAnchorOffset: NSPoint = .zero
    private var preDragPetOrigin: NSPoint = .zero

    var onSequenceComplete: (() -> Void)?
    var onWindowDismissed: (() -> Void)?

    init(petWindow: PetWindow?) {
        self.petWindow = petWindow
    }

    var isAnimating: Bool {
        stage != .idle
    }

    func startDragSequence(text: String) {
        guard let petWindow else { return }
        cancelSequence()
        preDragPetOrigin = petWindow.frame.origin
        dragWindow = PetTextDragWindow(text: text)
        dragWindow?.onCloseRequested = { [weak self] in
            self?.handleExternalWindowClose()
        }
        startWalkingOffscreen()
    }

    func cancelSequence() {
        syncTimer?.invalidate()
        syncTimer = nil
        petAnimTimer?.invalidate()
        petAnimTimer = nil
        dragWindow?.orderOut(nil)
        dragWindow = nil
        stage = .idle
    }

    func dismissDragWindow() {
        syncTimer?.invalidate()
        syncTimer = nil
        dragWindow?.orderOut(nil)
        dragWindow = nil
        stage = .idle
        onWindowDismissed?()
    }

    private func handleExternalWindowClose() {
        syncTimer?.invalidate()
        syncTimer = nil
        dragWindow = nil
        stage = .idle
        onWindowDismissed?()
    }

    private func startWalkingOffscreen() {
        guard let petWindow else { return }
        stage = .walkingOffscreen
        let origin = petWindow.frame.origin
        let size = petWindow.frame.size
        let center = NSPoint(x: origin.x + size.width / 2, y: origin.y + size.height / 2)
        screenDirection = calculateNearestEdge(petCenter: center)
        let target = calculateOffscreenTarget(direction: screenDirection, petWindow: petWindow)
        let distance = hypot(target.x - origin.x, target.y - origin.y)
        let duration = max(0.3, min(TimeInterval(distance / 220), 1.8))
        animatePet(to: target, duration: duration) { [weak self] in
            self?.startWaiting()
        }
    }

    private func startWaiting() {
        stage = .waiting
        positionDragWindowOffscreen()
        DispatchQueue.main.asyncAfter(deadline: .now() + TimeInterval.random(in: 1.2...1.8)) { [weak self] in
            self?.startDraggingBack()
        }
    }

    private func positionDragWindowOffscreen() {
        guard let petWindow, let dragWindow, let screen = petWindow.screen ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        let petOrigin = petWindow.frame.origin
        let dragWidth = dragWindow.frame.width
        let origin: NSPoint
        switch screenDirection {
        case .left:
            origin = NSPoint(x: visible.minX - dragWidth - 12, y: petOrigin.y)
        case .right:
            origin = NSPoint(x: visible.maxX + 12, y: petOrigin.y)
        case .top:
            origin = NSPoint(x: petOrigin.x, y: visible.maxY + 12)
        }
        dragWindow.setFrameOrigin(origin)
    }

    private func startDraggingBack() {
        guard let petWindow, let dragWindow else { return }
        stage = .draggingBack
        windowAnchorOffset = calculateWindowAnchorOffset(direction: screenDirection, dragWindow: dragWindow)
        dragWindow.orderFrontRegardless()
        let target = calculateOnscreenTarget(direction: screenDirection, petWindow: petWindow, dragWindow: dragWindow)
        let distance = hypot(target.x - petWindow.frame.origin.x, target.y - petWindow.frame.origin.y)
        let duration = max(0.6, min(TimeInterval(distance / 135), 3.2))
        startWindowSync()
        animatePet(to: target, duration: duration) { [weak self] in
            self?.finishSequence()
        }
    }

    private func startWindowSync() {
        syncTimer?.invalidate()
        syncTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { _ in
            Task { @MainActor [weak self] in
                self?.syncWindowPosition()
            }
        }
    }

    private func syncWindowPosition() {
        guard let petWindow, let dragWindow else { return }
        let origin = petWindow.frame.origin
        dragWindow.setPositionSafe(NSPoint(x: origin.x + windowAnchorOffset.x, y: origin.y + windowAnchorOffset.y))
    }

    private func finishSequence() {
        syncTimer?.invalidate()
        syncTimer = nil
        stage = .idle
        syncWindowPosition()
        onSequenceComplete?()
    }

    private func calculateNearestEdge(petCenter: NSPoint) -> ScreenDirection {
        guard let screen = petWindow?.screen ?? NSScreen.main else { return .right }
        let visible = screen.visibleFrame
        let distLeft = petCenter.x - visible.minX
        let distRight = visible.maxX - petCenter.x
        let distTop = visible.maxY - petCenter.y
        if distTop < min(distLeft, distRight) {
            return .top
        }
        return distLeft < distRight ? .left : .right
    }

    private func calculateOffscreenTarget(direction: ScreenDirection, petWindow: PetWindow) -> NSPoint {
        guard let screen = petWindow.screen ?? NSScreen.main else { return petWindow.frame.origin }
        let visible = screen.visibleFrame
        switch direction {
        case .left:
            return NSPoint(x: visible.minX - petWindow.frame.width - 24, y: petWindow.frame.origin.y)
        case .right:
            return NSPoint(x: visible.maxX + 24, y: petWindow.frame.origin.y)
        case .top:
            return NSPoint(x: petWindow.frame.origin.x, y: visible.maxY + 24)
        }
    }

    private func calculateOnscreenTarget(direction: ScreenDirection, petWindow: PetWindow, dragWindow: PetTextDragWindow) -> NSPoint {
        guard let screen = petWindow.screen ?? NSScreen.main else { return preDragPetOrigin }
        let visible = screen.visibleFrame
        let petWidth = petWindow.frame.width
        let petHeight = petWindow.frame.height
        let dragWidth = dragWindow.frame.width
        let dragHeight = dragWindow.frame.height
        let targetX: CGFloat
        let targetY: CGFloat
        switch direction {
        case .left:
            targetX = dragWidth + CGFloat.random(in: 20...42)
            targetY = lerp(petWindow.frame.origin.y, visible.midY, CGFloat.random(in: 0.18...0.32))
        case .right:
            targetX = visible.maxX - dragWidth - petWidth - CGFloat.random(in: 24...48)
            targetY = lerp(petWindow.frame.origin.y, visible.midY, CGFloat.random(in: 0.18...0.32))
        case .top:
            targetX = lerp(petWindow.frame.origin.x, visible.midX, CGFloat.random(in: 0.2...0.34))
            targetY = visible.maxY - dragHeight - petHeight - CGFloat.random(in: 80...120)
        }
        return NSPoint(
            x: max(visible.minX + dragWidth + 40, min(targetX, visible.maxX - dragWidth - petWidth - 40)),
            y: max(visible.minY + 80, min(targetY, visible.maxY - dragHeight - petHeight - 80))
        )
    }

    private func calculateWindowAnchorOffset(direction: ScreenDirection, dragWindow: PetTextDragWindow) -> NSPoint {
        let dragWidth = dragWindow.frame.width
        let dragHeight = dragWindow.frame.height
        let petWidth = petWindow?.frame.width ?? 180
        let petHeight = petWindow?.frame.height ?? 180
        switch direction {
        case .left:
            return NSPoint(x: -(dragWidth + 6), y: (petHeight - dragHeight) / 2)
        case .right:
            return NSPoint(x: petWidth + 6, y: (petHeight - dragHeight) / 2)
        case .top:
            return NSPoint(x: -dragWidth / 2 + petWidth / 2, y: petHeight + 6)
        }
    }

    private func animatePet(to target: NSPoint, duration: TimeInterval, completion: @escaping () -> Void) {
        guard let petWindow else {
            completion()
            return
        }
        petAnimTimer?.invalidate()
        let start = petWindow.frame.origin
        let startTime = Date()
        petAnimTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self, weak petWindow] timer in
            MainActor.assumeIsolated {
                guard let self, let petWindow else {
                    timer.invalidate()
                    completion()
                    return
                }
                let elapsed = Date().timeIntervalSince(startTime)
                let t = min(1.0, elapsed / duration)
                let eased = t * (2 - t)
                let x = start.x + (target.x - start.x) * eased
                let y = start.y + (target.y - start.y) * eased
                petWindow.setFrameOrigin(NSPoint(x: round(x), y: round(y)))
                if t >= 1.0 {
                    timer.invalidate()
                    self.petAnimTimer = nil
                    completion()
                }
            }
        }
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }
}
