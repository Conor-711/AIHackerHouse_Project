import Combine
import Foundation

@MainActor
final class PetStateManager: ObservableObject {
    static let shared = PetStateManager()

    @Published var mood: PetMood = .idle
    @Published var bubbleText: String = "准备捕捉灵感"

    private init() {}

    func update(for status: CapturePipelineStatus) {
        switch status {
        case .idle:
            mood = .idle
            bubbleText = "准备捕捉灵感"
        case .capturing:
            mood = .capturing
            bubbleText = "正在截图"
        case .waitingForRemark:
            mood = .waiting
            bubbleText = "补一句备注吧"
        case .analyzing:
            mood = .thinking
            bubbleText = "让我看看"
        case .succeeded:
            mood = .happy
            bubbleText = "分析好了"
        case .failed(let message):
            mood = .error
            bubbleText = message
        }
    }
}
