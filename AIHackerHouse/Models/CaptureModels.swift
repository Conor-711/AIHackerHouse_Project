import Foundation

struct AppConfig: Codable, Equatable {
    var dashScopeAPIKey: String
    var dashScopeBaseURL: String
    var qwenVisionModel: String

    static let example = AppConfig(
        dashScopeAPIKey: "",
        dashScopeBaseURL: "https://dashscope.aliyuncs.com/compatible-mode/v1",
        qwenVisionModel: "qwen3.6-plus"
    )
}

enum CapturePipelineStatus: Equatable {
    case idle
    case capturing
    case waitingForRemark
    case analyzing
    case succeeded
    case failed(String)

    var displayText: String {
        switch self {
        case .idle:
            return "Ready"
        case .capturing:
            return "Capturing screenshot"
        case .waitingForRemark:
            return "Waiting for remark"
        case .analyzing:
            return "Analyzing with Qwen3.6"
        case .succeeded:
            return "Analysis complete"
        case .failed(let message):
            return message
        }
    }
}

struct VisionAnalysis: Codable, Equatable, Identifiable {
    var id: UUID
    var createdAt: Date
    var title: String
    var summary: String
    var tags: [String]
    var actions: [String]
    var userRemark: String
    var rawResponse: String

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        title: String,
        summary: String,
        tags: [String],
        actions: [String],
        userRemark: String,
        rawResponse: String
    ) {
        self.id = id
        self.createdAt = createdAt
        self.title = title
        self.summary = summary
        self.tags = tags
        self.actions = actions
        self.userRemark = userRemark
        self.rawResponse = rawResponse
    }
}

struct CaptureHistoryItem: Codable, Equatable, Identifiable {
    var id: UUID
    var createdAt: Date
    var screenshotFilename: String
    var analysis: VisionAnalysis
}
