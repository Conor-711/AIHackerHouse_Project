import Foundation

enum AgentRole: String, Codable, Equatable {
    case user
    case assistant
    case system
}

struct AgentMessage: Identifiable, Codable, Equatable {
    var id: UUID
    var role: AgentRole
    var content: String
    var createdAt: Date

    init(id: UUID = UUID(), role: AgentRole, content: String, createdAt: Date = Date()) {
        self.id = id
        self.role = role
        self.content = content
        self.createdAt = createdAt
    }
}

enum AgentBackend: String, Equatable {
    case openClaw = "OpenClaw"
    case qwen = "Qwen"
}
