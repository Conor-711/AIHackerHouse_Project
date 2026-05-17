import Combine
import Foundation

@MainActor
final class PetStateManager: ObservableObject {
    static let shared = PetStateManager()

    @Published var mood: PetMood = .idle
    @Published var bubbleText: String = "准备捕捉灵感"
    @Published var displayMode: PetDisplayMode = .silent

    private var transitionGeneration = 0

    private init() {}

    func update(for status: CapturePipelineStatus) {
        switch status {
        case .idle:
            mood = .idle
            bubbleText = "准备捕捉灵感"
            transition(to: .silent)
        case .capturing:
            mood = .capturing
            bubbleText = "正在截图"
            transition(to: .active)
        case .waitingForRemark:
            mood = .waiting
            bubbleText = "补一句备注吧"
            transition(to: .active)
        case .analyzing:
            mood = .thinking
            bubbleText = "让我看看"
            transition(to: .active)
        case .succeeded:
            mood = .happy
            bubbleText = "分析好了"
            transition(to: .active)
        case .failed(let message):
            mood = .error
            bubbleText = message
            transition(to: .active)
        }
    }

    func transition(to targetMode: PetDisplayMode) {
        guard displayMode != targetMode else { return }
        transitionGeneration += 1
        let generation = transitionGeneration
        displayMode = .transitioning
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(420))
            guard generation == transitionGeneration else { return }
            displayMode = targetMode
        }
    }
}
