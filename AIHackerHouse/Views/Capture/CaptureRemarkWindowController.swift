import AppKit
import SwiftUI

@MainActor
final class CaptureRemarkWindowController {
    static let shared = CaptureRemarkWindowController()

    private var window: NSPanel?

    private init() {}

    func show(anchor: NSPoint?, onSubmit: @escaping (String) -> Void, onSkip: @escaping () -> Void, onCancel: @escaping () -> Void) {
        close()
        let rootView = CaptureRemarkPanelView(onSubmit: onSubmit, onSkip: onSkip, onCancel: onCancel)
        let size = NSSize(width: 420, height: 210)
        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "补一句备注"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isReleasedWhenClosed = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(rootView: rootView)
        panel.setFrameOrigin(frameOrigin(near: anchor, windowSize: size))
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window = panel
    }

    func close() {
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

private struct CaptureRemarkPanelView: View {
    @State private var remark = ""

    let onSubmit: (String) -> Void
    let onSkip: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "text.bubble.fill")
                    .font(.title2)
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text("补一句备注")
                        .font(.headline)
                    Text("让 Qwen3.6 更懂这张截图的上下文")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            TextField("例如：总结这个页面的重点和待办", text: $remark, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...4)

            HStack {
                Button("取消") {
                    onCancel()
                }
                Spacer()
                Button("跳过") {
                    onSkip()
                }
                Button("分析") {
                    onSubmit(remark)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
            }
        }
        .padding(20)
        .frame(width: 420, height: 210)
    }
}
