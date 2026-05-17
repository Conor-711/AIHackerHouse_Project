import AppKit
import SwiftUI

struct PetView: View {
    @ObservedObject var state: PetStateManager
    @State private var bobbing = false
    @State private var blink = false
    @State private var dragStartOrigin: NSPoint?

    var body: some View {
        VStack(spacing: state.displayMode == .silent ? 0 : 6) {
            if state.displayMode != .silent {
                speechBubble
                    .transition(.scale(scale: 0.82).combined(with: .opacity))
            }
            ZStack(alignment: .bottom) {
                if state.displayMode != .silent {
                    Ellipse()
                        .fill(.black.opacity(0.18))
                        .frame(width: 118, height: 18)
                        .blur(radius: 2)
                        .offset(y: 9)
                }
                petImage
                    .frame(width: imageSize.width, height: imageSize.height)
                    .scaleEffect(imageScale)
                    .offset(y: bobbing ? -4 : 2)
                    .opacity(state.displayMode == .transitioning && blink ? 0.72 : 1)
            }
            .frame(width: state.displayMode == .silent ? 118 : 168, height: state.displayMode == .silent ? 118 : 132)
            .contentShape(Rectangle())
            .gesture(petDragGesture)
        }
        .padding(state.displayMode == .silent ? 0 : 12)
        .background(Color.clear)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.15).repeatForever(autoreverses: true)) {
                bobbing = true
            }
            withAnimation(.easeInOut(duration: 0.28).repeatForever(autoreverses: true)) {
                blink = true
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.78), value: state.mood)
        .animation(.spring(response: 0.42, dampingFraction: 0.72), value: state.displayMode)
    }

    private var petDragGesture: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { value in
                guard state.displayMode != .silent else { return }
                guard let window = NSApp.windows.first(where: { $0.contentView is NSHostingView<PetView> }) else { return }
                if dragStartOrigin == nil {
                    dragStartOrigin = window.frame.origin
                }
                guard let start = dragStartOrigin else { return }
                let newOrigin = NSPoint(
                    x: start.x + value.translation.width,
                    y: start.y - value.translation.height
                )
                window.setFrameOrigin(newOrigin)
            }
            .onEnded { _ in
                dragStartOrigin = nil
                guard state.displayMode != .silent else { return }
                PetWindowController.shared.snapToNearestEdge()
            }
    }

    private var petImage: some View {
        Group {
            if let image = PetAssetLoader.image(named: imageName) {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.none)
                    .aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: state.mood.symbolName)
                    .font(.system(size: 54, weight: .bold))
                    .foregroundStyle(.blue)
            }
        }
    }

    private var speechBubble: some View {
        Text(state.bubbleText)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundStyle(.primary)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
            .overlay(alignment: .bottom) {
                Triangle()
                    .fill(.regularMaterial)
                    .frame(width: 12, height: 8)
                    .offset(y: 7)
            }
            .shadow(color: .black.opacity(0.16), radius: 10, y: 5)
    }

    private var imageName: String {
        switch state.displayMode {
        case .silent:
            return state.mood == .error ? "clawd-mini-peek" : "clawd-mini-idle"
        case .transitioning:
            return state.mood == .idle ? "clawd-mini-enter" : "clawd-wake"
        case .active:
            switch state.mood {
            case .idle:
                return "clawd-idle-follow"
            case .capturing:
                return "clawd-wake"
            case .waiting:
                return "clawd-idle-yawn"
            case .thinking:
                return "clawd-idle-doze"
            case .happy:
                return "clawd-happy"
            case .error:
                return "clawd-react-drag"
            }
        }
    }

    private var imageSize: CGSize {
        switch state.displayMode {
        case .silent:
            return CGSize(width: 118, height: 118)
        case .transitioning:
            return CGSize(width: 142, height: 142)
        case .active:
            return CGSize(width: 164, height: 164)
        }
    }

    private var imageScale: CGFloat {
        switch state.displayMode {
        case .silent:
            return 0.82
        case .transitioning:
            return 0.92
        case .active:
            return 1
        }
    }
}

private enum PetAssetLoader {
    static func image(named name: String) -> NSImage? {
        if let image = NSImage(named: name) {
            return image
        }
        for url in candidateURLs(for: name) {
            if let image = NSImage(contentsOf: url) {
                return image
            }
        }
        return nil
    }

    private static func candidateURLs(for name: String) -> [URL] {
        var urls: [URL] = []
        if let resourceURL = Bundle.main.resourceURL {
            urls.append(resourceURL.appendingPathComponent("Assets/Pet/png/\(name).png"))
            urls.append(resourceURL.appendingPathComponent("Pet/png/\(name).png"))
        }
        urls.append(URL(fileURLWithPath: "/Users/windz7z/Desktop/AIHackerHouse/AIHackerHouse/Assets/Pet/png/\(name).png"))
        urls.append(URL(fileURLWithPath: "/Users/windz7z/Desktop/S/S/Assets/Pet/png/\(name).png"))
        return urls
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
