import SwiftUI

struct PetView: View {
    @ObservedObject var state: PetStateManager
    @State private var bobbing = false

    var body: some View {
        VStack(spacing: 6) {
            speechBubble
            ZStack(alignment: .bottom) {
                Ellipse()
                    .fill(.black.opacity(0.18))
                    .frame(width: 118, height: 18)
                    .blur(radius: 2)
                    .offset(y: 8)
                PixelClawdSprite(mood: state.mood)
                    .scaleEffect(bobbing ? 1.03 : 0.98)
                    .offset(y: bobbing ? -4 : 0)
            }
            .frame(width: 154, height: 116)
        }
        .padding(14)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                bobbing = true
            }
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.78), value: state.mood)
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
}

private struct PixelClawdSprite: View {
    let mood: PetMood

    private let pixel: CGFloat = 6

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(pattern.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 0) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, symbol in
                        Rectangle()
                            .fill(color(for: symbol))
                            .frame(width: pixel, height: pixel)
                    }
                }
            }
        }
        .padding(6)
        .background(.clear)
        .drawingGroup()
    }

    private var pattern: [String] {
        switch mood {
        case .idle:
            return [
                "....oooooo....",
                "...obbbbbo...",
                "..obbbbbbbbo..",
                ".obbeobbeobbo.",
                ".obbbbbbbbbbo.",
                ".obbbmmmbbbbo.",
                "..obbbbbbbbo..",
                "...obbbbbbo...",
                "..oobooooboo..",
                ".obbo....obbo.",
                ".ooo......ooo."
            ]
        case .capturing:
            return [
                "....oooooo....",
                "...opppppo...",
                "..oppppppppo..",
                ".oppeoppeoppo.",
                ".oppppppppppo.",
                ".opppmmpppppo.",
                "..oppppppppo..",
                "...oppppppo...",
                "..oobooooboo..",
                ".obbo.oo.obbo.",
                ".ooo..oo..ooo."
            ]
        case .waiting:
            return [
                "....oooooo....",
                "...oyyyyyo...",
                "..oyyyyyyyyo..",
                ".oyyeoyyeoyyo.",
                ".oyyyyyyyyyo.",
                ".oyyyoooyyyyo.",
                "..oyyyyyyyyo..",
                "...oyyyyyyo...",
                "..oobooooboo..",
                ".obbo....obbo.",
                ".ooo......ooo."
            ]
        case .thinking:
            return [
                "..oo.oooooo...",
                ".o..obiiiibo..",
                "....oiiiiiio..",
                ".oooiieoiieo..",
                "o...oiiiiiiio.",
                "....oiimmmio.",
                "..oooiiiiiio..",
                "...oiiiiiio...",
                "..oobooooboo..",
                ".obbo....obbo.",
                ".ooo......ooo."
            ]
        case .happy:
            return [
                "....oooooo....",
                "...ogggggo...",
                "..oggggggggo..",
                ".oggmoggmoggo.",
                ".oggggggggggo.",
                ".ogggmmgggggo.",
                "..oggggggggo..",
                "...oggggggo...",
                "..oobooooboo..",
                ".obbo....obbo.",
                ".ooo......ooo."
            ]
        case .error:
            return [
                "....oooooo....",
                "...orrrrro...",
                "..orrrrrrrro..",
                ".orrmorrmorro.",
                ".orrrrrrrrrro.",
                ".orrrmmrrrro.",
                "..orrrrrrrro..",
                "...orrrrrro...",
                "..oobooooboo..",
                ".obbo....obbo.",
                ".ooo......ooo."
            ]
        }
    }

    private func color(for symbol: Character) -> Color {
        switch symbol {
        case "o":
            return Color(red: 0.18, green: 0.13, blue: 0.12)
        case "b":
            return Color(red: 0.78, green: 0.60, blue: 0.42)
        case "p":
            return Color(red: 0.63, green: 0.48, blue: 0.90)
        case "y":
            return Color(red: 0.96, green: 0.70, blue: 0.28)
        case "i":
            return Color(red: 0.45, green: 0.55, blue: 0.95)
        case "g":
            return Color(red: 0.42, green: 0.78, blue: 0.48)
        case "r":
            return Color(red: 0.88, green: 0.34, blue: 0.30)
        case "e":
            return Color(red: 0.08, green: 0.07, blue: 0.06)
        case "m":
            return Color(red: 1.0, green: 0.86, blue: 0.72)
        default:
            return .clear
        }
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
