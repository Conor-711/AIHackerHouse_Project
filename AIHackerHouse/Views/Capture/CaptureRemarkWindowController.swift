import AppKit
import SwiftUI

@MainActor
final class CaptureRemarkWindowController {
    static let shared = CaptureRemarkWindowController()

    private var window: NSPanel?

    private init() {}

    func show(onSubmit: @escaping (String) -> Void, onSkip: @escaping () -> Void, onCancel: @escaping () -> Void) {
        close()
        let rootView = CaptureRemarkPanelView(onSubmit: onSubmit, onSkip: onSkip, onCancel: onCancel)
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 210),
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
        if let screen = NSScreen.main {
            let visible = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x: visible.midX - 210, y: visible.maxY - 260))
        }
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window = panel
    }

    func close() {
        window?.close()
        window = nil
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
