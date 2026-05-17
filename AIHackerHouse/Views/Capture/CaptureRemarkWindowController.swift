import AppKit
import SwiftUI

@MainActor
final class CaptureRemarkWindowController {
    static let shared = CaptureRemarkWindowController()

    private var window: NSPanel?
    private var outsideClickMonitor: Any?

    private init() {}

    func show(anchor: NSPoint?, onSubmit: @escaping (String) -> Void, onSkip: @escaping () -> Void, onCancel: @escaping () -> Void) {
        close()
        var didComplete = false
        let complete: (@escaping () -> Void) -> Void = { action in
            guard !didComplete else { return }
            didComplete = true
            action()
        }
        let rootView = CaptureRemarkPanelView(
            onSubmit: { remark in complete { onSubmit(remark) } },
            onSkip: { complete(onSkip) },
            onCancel: { complete(onCancel) }
        )
        let size = NSSize(width: 520, height: 150)
        let panel = KeyCaptureRemarkPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.title = "补一句备注"
        panel.isReleasedWhenClosed = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.backgroundColor = NSColor(red: 0.97, green: 0.95, blue: 0.90, alpha: 1)
        panel.isOpaque = true
        panel.hasShadow = true
        panel.onCancel = {
            complete(onCancel)
        }
        panel.contentView = NSHostingView(rootView: rootView)
        panel.setFrameOrigin(frameOrigin(near: anchor, windowSize: size))
        panel.makeKeyAndOrderFront(nil)
        panel.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
        window = panel
        outsideClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self, weak panel] event in
            guard let panel else { return event }
            if event.window !== panel {
                Task { @MainActor in
                    complete(onSkip)
                    self?.close()
                }
                return event
            }
            return event
        }
    }

    func close() {
        if let outsideClickMonitor {
            NSEvent.removeMonitor(outsideClickMonitor)
            self.outsideClickMonitor = nil
        }
        window?.close()
        window = nil
    }

    private func frameOrigin(near anchor: NSPoint?, windowSize: NSSize) -> NSPoint {
        let point = anchor ?? NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.visibleFrame.contains(point) } ?? NSScreen.main
        guard let visible = screen?.visibleFrame else {
            return NSPoint(x: point.x + 18, y: point.y - windowSize.height - 18)
        }
        let preferred = NSPoint(x: point.x + 18, y: point.y - windowSize.height - 18)
        return NSPoint(
            x: min(max(preferred.x, visible.minX + 12), visible.maxX - windowSize.width - 12),
            y: min(max(preferred.y, visible.minY + 12), visible.maxY - windowSize.height - 12)
        )
    }
}

private final class KeyCaptureRemarkPanel: NSPanel {
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            onCancel?()
            return
        }
        super.keyDown(with: event)
    }
}

private struct CaptureRemarkPanelView: View {
    @State private var remark = ""

    let onSubmit: (String) -> Void
    let onSkip: () -> Void
    let onCancel: () -> Void

    private let boardInk = Color(red: 0.08, green: 0.08, blue: 0.08)
    private let boardPaper = Color(red: 0.97, green: 0.95, blue: 0.90)
    private let boardAccent = Color(red: 0.91, green: 1.0, blue: 0.24)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text("NOTE")
                    .font(.headline.weight(.black))
                    .foregroundStyle(boardAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(boardInk)
                VStack(alignment: .leading, spacing: 2) {
                    Text("补一句备注")
                        .font(.title3.weight(.black))
                    Text("回车分析 · ESC 取消 · 点击输入框外跳过")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(boardInk.opacity(0.62))
                }
            }

            RemarkTextInput(
                text: $remark,
                placeholder: "例如：总结这个页面的重点和待办",
                onSubmit: {
                    onSubmit(remark.trimmingCharacters(in: .whitespacesAndNewlines))
                },
                onCancel: onCancel
            )
            .frame(height: 52)
            .background(Color.white)
            .overlay(Rectangle().stroke(boardInk, lineWidth: 3))
        }
        .padding(16)
        .frame(width: 520, height: 150)
        .background(boardPaper)
        .overlay(Rectangle().stroke(boardInk, lineWidth: 4))
    }
}

private struct RemarkTextInput: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let onSubmit: () -> Void
    let onCancel: () -> Void

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.drawsBackground = false
        scrollView.hasVerticalScroller = false
        scrollView.borderType = .noBorder

        let textView = RemarkTextView()
        textView.delegate = context.coordinator
        textView.string = text
        textView.font = .monospacedSystemFont(ofSize: 15, weight: .semibold)
        textView.textColor = NSColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 1)
        textView.backgroundColor = .white
        textView.insertionPointColor = NSColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 1)
        textView.textContainerInset = NSSize(width: 12, height: 14)
        textView.isRichText = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.placeholderString = placeholder
        textView.onSubmit = onSubmit
        textView.onCancel = onCancel

        scrollView.documentView = textView
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            textView.window?.makeFirstResponder(textView)
        }
        return scrollView
    }

    func updateNSView(_ nsView: NSScrollView, context: Context) {
        guard let textView = nsView.documentView as? RemarkTextView else { return }
        if textView.string != text {
            textView.string = text
        }
        textView.onSubmit = onSubmit
        textView.onCancel = onCancel
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text)
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        @Binding var text: String

        init(text: Binding<String>) {
            _text = text
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text = textView.string
        }
    }
}

private final class RemarkTextView: NSTextView {
    var placeholderString = ""
    var onSubmit: (() -> Void)?
    var onCancel: (() -> Void)?

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 36 || event.keyCode == 76 {
            onSubmit?()
            return
        }
        if event.keyCode == 53 {
            onCancel?()
            return
        }
        super.keyDown(with: event)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, let font else { return }
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(red: 0.08, green: 0.08, blue: 0.08, alpha: 0.42)
        ]
        placeholderString.draw(at: NSPoint(x: textContainerInset.width + 5, y: textContainerInset.height), withAttributes: attributes)
    }
}
