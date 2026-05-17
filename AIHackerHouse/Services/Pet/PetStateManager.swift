import Combine
import Foundation

@MainActor
final class PetStateManager: ObservableObject {
    static let shared = PetStateManager()

    @Published var mood: PetMood = .idle
    @Published var bubbleText: String = "准备捕捉灵感"
    @Published var displayMode: PetDisplayMode = .silent
    @Published private(set) var level: Int
    @Published private(set) var experience: Int
    @Published private(set) var friendRanks: [PetFriendRank]

    private var transitionGeneration = 0
    private let experiencePerCapture = 25
    private let userDefaults = UserDefaults.standard
    private let levelKey = "aihackerhouse.pet.level"
    private let experienceKey = "aihackerhouse.pet.experience"

    var experienceToNextLevel: Int {
        100 + level * 25
    }

    var experienceProgress: Double {
        guard experienceToNextLevel > 0 else { return 0 }
        return min(1, Double(experience) / Double(experienceToNextLevel))
    }

    private init() {
        let savedLevel = userDefaults.integer(forKey: levelKey)
        level = savedLevel
        experience = userDefaults.integer(forKey: experienceKey)
        friendRanks = [
            PetFriendRank(id: "mika", name: "MIKA", level: 9, spriteName: "clawd-happy"),
            PetFriendRank(id: "nova", name: "NOVA", level: 6, spriteName: "clawd-idle-follow"),
            PetFriendRank(id: "byte", name: "BYTE", level: 3, spriteName: "clawd-idle-yawn"),
            PetFriendRank(id: "you", name: "YOU", level: savedLevel, spriteName: "clawd-idle-follow")
        ].sorted { $0.level > $1.level }
    }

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

    func awardCaptureExperience() {
        experience += experiencePerCapture
        while experience >= experienceToNextLevel {
            experience -= experienceToNextLevel
            level += 1
        }
        persistProgress()
        refreshSelfRank()
    }

    private func persistProgress() {
        userDefaults.set(level, forKey: levelKey)
        userDefaults.set(experience, forKey: experienceKey)
    }

    private func refreshSelfRank() {
        friendRanks.removeAll { $0.id == "you" }
        friendRanks.append(PetFriendRank(id: "you", name: "YOU", level: level, spriteName: "clawd-idle-follow"))
        friendRanks.sort { $0.level > $1.level }
    }
}
