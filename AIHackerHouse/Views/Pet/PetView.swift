import SwiftUI

struct PetView: View {
    @ObservedObject var state: PetStateManager

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: state.mood.symbolName)
                .font(.system(size: 42, weight: .bold))
                .foregroundStyle(primaryColor)
                .frame(width: 86, height: 86)
                .background(.ultraThinMaterial, in: Circle())
                .shadow(color: .black.opacity(0.18), radius: 14, y: 8)
            Text(state.bubbleText)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(.regularMaterial, in: Capsule())
                .shadow(color: .black.opacity(0.12), radius: 10, y: 5)
        }
        .padding(18)
        .animation(.spring(response: 0.28, dampingFraction: 0.78), value: state.mood)
    }

    private var primaryColor: Color {
        switch state.mood {
        case .idle:
            return .blue
        case .capturing:
            return .purple
        case .waiting:
            return .orange
        case .thinking:
            return .indigo
        case .happy:
            return .green
        case .error:
            return .red
        }
    }
}
