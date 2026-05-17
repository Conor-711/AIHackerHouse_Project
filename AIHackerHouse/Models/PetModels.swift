import Foundation

enum PetDisplayMode: Equatable {
    case silent
    case active
    case transitioning
}

enum PetMood: String, CaseIterable, Identifiable {
    case idle
    case capturing
    case waiting
    case thinking
    case happy
    case error

    var id: String { rawValue }

    var title: String {
        switch self {
        case .idle:
            return "Idle"
        case .capturing:
            return "Capturing"
        case .waiting:
            return "Waiting"
        case .thinking:
            return "Thinking"
        case .happy:
            return "Done"
        case .error:
            return "Error"
        }
    }

    var symbolName: String {
        switch self {
        case .idle:
            return "pawprint.fill"
        case .capturing:
            return "camera.viewfinder"
        case .waiting:
            return "text.bubble.fill"
        case .thinking:
            return "brain.head.profile"
        case .happy:
            return "sparkles"
        case .error:
            return "exclamationmark.triangle.fill"
        }
    }
}

struct PetFriendRank: Identifiable, Equatable {
    var id: String
    var name: String
    var level: Int
    var spriteName: String
}
