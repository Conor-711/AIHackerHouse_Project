import Combine
import Foundation

@MainActor
final class OpenClawAgentService: ObservableObject {
    static let shared = OpenClawAgentService()

    @Published private(set) var messages: [AgentMessage] = [
        AgentMessage(role: .assistant, content: "我已经准备好接收任务。你可以让我总结最近截图、生成开发计划、拆解错误或整理需求。")
    ]
    @Published private(set) var isSending = false
    @Published private(set) var backend: AgentBackend = .openClaw
    @Published private(set) var statusText = "OpenClaw ready"

    private init() {}

    func send(_ text: String) async {
        let prompt = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !isSending else { return }

        messages.append(AgentMessage(role: .user, content: prompt))
        isSending = true
        statusText = "Running OpenClaw agent"

        do {
            let response = try await runOpenClawAgent(prompt: prompt)
            backend = .openClaw
            messages.append(AgentMessage(role: .assistant, content: response))
            statusText = "OpenClaw completed"
        } catch {
            statusText = "OpenClaw unavailable, using Qwen"
            do {
                let config = try LocalConfigService.shared.loadConfig()
                let response = try await runQwenAgent(prompt: prompt, config: config)
                backend = .qwen
                messages.append(AgentMessage(role: .assistant, content: response))
                statusText = "Qwen completed"
            } catch {
                backend = .qwen
                messages.append(AgentMessage(role: .assistant, content: "Agent 请求失败：\(error.localizedDescription)"))
                statusText = "Agent failed"
            }
        }

        isSending = false
    }

    func clear() {
        messages = [AgentMessage(role: .assistant, content: "新的会话已开始。你可以继续发布任务。")]
        statusText = "Session reset"
    }

    private func runOpenClawAgent(prompt: String) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            let stdout = Pipe()
            let stderr = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = ["openclaw", "agent", "--message", openClawPrompt(from: prompt), "--thinking", "high"]
            process.standardOutput = stdout
            process.standardError = stderr
            process.terminationHandler = { process in
                let output = String(data: stdout.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                let errorOutput = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                let cleaned = output.trimmingCharacters(in: .whitespacesAndNewlines)
                if process.terminationStatus == 0, !cleaned.isEmpty {
                    continuation.resume(returning: cleaned)
                } else {
                    continuation.resume(throwing: AgentServiceError.openClawFailed(errorOutput.isEmpty ? "openclaw command failed" : errorOutput))
                }
            }
            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private func runQwenAgent(prompt: String, config: AppConfig) async throws -> String {
        let endpoint = try endpointURL(from: config.dashScopeBaseURL)
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("Bearer \(config.dashScopeAPIKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 90
        request.httpBody = try JSONSerialization.data(withJSONObject: qwenRequestBody(prompt: prompt, model: config.qwenVisionModel))

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AgentServiceError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw AgentServiceError.httpError(http.statusCode, body)
        }
        return try parseQwenContent(from: data)
    }

    private func openClawPrompt(from prompt: String) -> String {
        """
        You are the AIHackerHouse in-app agent. Use an OpenClaw-style agent workflow: understand the task, inspect the provided local capture context, propose concrete next steps, and be concise.

        Recent capture context:
        \(recentCaptureContext())

        User task:
        \(prompt)
        """
    }

    private func qwenRequestBody(prompt: String, model: String) -> [String: Any] {
        [
            "model": model,
            "messages": [
                [
                    "role": "system",
                    "content": "你是 AIHackerHouse 的 OpenClaw 风格本地 Agent。你需要帮助用户基于最近截图历史执行任务拆解、总结、调试和计划生成。回答中文，具体、可执行、简洁。"
                ],
                [
                    "role": "user",
                    "content": "最近截图上下文：\n\(recentCaptureContext())\n\n用户任务：\n\(prompt)"
                ]
            ],
            "temperature": 0.35
        ]
    }

    private func recentCaptureContext() -> String {
        let items = (try? CaptureHistoryService.shared.loadItems()) ?? []
        let recent = items.prefix(6)
        guard !recent.isEmpty else { return "No local capture history yet." }
        return recent.enumerated().map { index, item in
            """
            [\(index + 1)] \(item.analysis.title)
            Summary: \(item.analysis.summary)
            Tags: \(item.analysis.tags.joined(separator: ", "))
            Actions: \(item.analysis.actions.joined(separator: "; "))
            """
        }.joined(separator: "\n---\n")
    }

    private func endpointURL(from baseURL: String) throws -> URL {
        let trimmed = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard let url = URL(string: trimmed + "/chat/completions") else {
            throw AgentServiceError.invalidEndpoint
        }
        return url
    }

    private func parseQwenContent(from data: Data) throws -> String {
        let root = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let choices = root?["choices"] as? [[String: Any]]
        let message = choices?.first?["message"] as? [String: Any]
        if let content = message?["content"] as? String, !content.isEmpty {
            return content
        }
        throw AgentServiceError.invalidResponse
    }

    enum AgentServiceError: LocalizedError {
        case invalidEndpoint
        case invalidResponse
        case openClawFailed(String)
        case httpError(Int, String)

        var errorDescription: String? {
            switch self {
            case .invalidEndpoint:
                return "Invalid agent endpoint"
            case .invalidResponse:
                return "Invalid agent response"
            case .openClawFailed(let message):
                return "OpenClaw failed: \(message)"
            case .httpError(let code, let body):
                return "Qwen agent request failed with HTTP \(code): \(body)"
            }
        }
    }
}
