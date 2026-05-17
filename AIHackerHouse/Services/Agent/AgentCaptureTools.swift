import Foundation

struct AgentToolResult: Codable, Equatable {
    var tool: String
    var success: Bool
    var message: String
}

struct AgentToolInvocation: Codable, Equatable {
    var tool: String
    var arguments: [String: String]
}

struct AgentCaptureTools {
    static let shared = AgentCaptureTools()

    var toolInstructions: String {
        """
        You can operate AIHackerHouse screenshot history by emitting a strict JSON block when needed.

        Tool protocol:
        ```aihackerhouse-tools
        [
          {"tool":"list_captures","arguments":{"limit":"5"}},
          {"tool":"search_captures","arguments":{"query":"keyword"}},
          {"tool":"update_capture_analysis","arguments":{"id":"capture-uuid","title":"new title","summary":"new summary","tags":"tag1,tag2","actions":"action1|action2"}},
          {"tool":"delete_capture","arguments":{"id":"capture-uuid"}}
        ]
        ```

        Available tools:
        - list_captures: read recent screenshots and analyses. Optional: limit.
        - search_captures: search title, summary, tags, actions, and user remark. Required: query.
        - update_capture_analysis: modify an existing screenshot analysis. Required: id. Optional: title, summary, tags comma-separated, actions separated by |.
        - delete_capture: delete one screenshot history item and its local image. Required: id.

        For destructive operations, explain what you changed after the tool result is executed.
        """
    }

    func executeToolBlocks(in content: String) throws -> [AgentToolResult] {
        let blocks = extractToolBlocks(from: content)
        return try blocks.flatMap { block in
            let invocations = try decodeInvocations(from: block)
            return try invocations.map(execute)
        }
    }

    func context(limit: Int = 8) -> String {
        let items = (try? CaptureHistoryService.shared.loadItems()) ?? []
        let recent = items.prefix(limit)
        guard !recent.isEmpty else { return "No screenshot history." }
        return recent.enumerated().map { index, item in
            """
            [\(index + 1)] id=\(item.id.uuidString)
            title=\(item.analysis.title)
            summary=\(item.analysis.summary)
            webURL=\(item.analysis.webURL ?? "none")
            tags=\(item.analysis.tags.joined(separator: ", "))
            actions=\(item.analysis.actions.joined(separator: " | "))
            remark=\(item.analysis.userRemark)
            createdAt=\(item.createdAt.formatted(date: .abbreviated, time: .shortened))
            """
        }.joined(separator: "\n---\n")
    }

    private func extractToolBlocks(from content: String) -> [String] {
        let pattern = #"```aihackerhouse-tools\s*([\s\S]*?)\s*```"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(content.startIndex..<content.endIndex, in: content)
        return regex.matches(in: content, range: range).compactMap { match in
            guard let blockRange = Range(match.range(at: 1), in: content) else { return nil }
            return String(content[blockRange])
        }
    }

    private func decodeInvocations(from block: String) throws -> [AgentToolInvocation] {
        let data = Data(block.utf8)
        return try JSONDecoder().decode([AgentToolInvocation].self, from: data)
    }

    private func execute(_ invocation: AgentToolInvocation) throws -> AgentToolResult {
        switch invocation.tool {
        case "list_captures":
            let limit = Int(invocation.arguments["limit"] ?? "8") ?? 8
            return AgentToolResult(tool: invocation.tool, success: true, message: context(limit: limit))
        case "search_captures":
            return try searchCaptures(query: invocation.arguments["query"] ?? "")
        case "update_capture_analysis":
            return try updateCaptureAnalysis(arguments: invocation.arguments)
        case "delete_capture":
            return try deleteCapture(idText: invocation.arguments["id"] ?? "")
        default:
            return AgentToolResult(tool: invocation.tool, success: false, message: "Unknown tool: \(invocation.tool)")
        }
    }

    private func searchCaptures(query: String) throws -> AgentToolResult {
        let normalized = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalized.isEmpty else {
            return AgentToolResult(tool: "search_captures", success: false, message: "query is required")
        }
        let items = try CaptureHistoryService.shared.loadItems().filter { item in
            [
                item.id.uuidString,
                item.analysis.title,
                item.analysis.summary,
                item.analysis.webURL ?? "",
                item.analysis.tags.joined(separator: " "),
                item.analysis.actions.joined(separator: " "),
                item.analysis.userRemark
            ]
            .joined(separator: " ")
            .lowercased()
            .contains(normalized)
        }
        guard !items.isEmpty else {
            return AgentToolResult(tool: "search_captures", success: true, message: "No matching captures.")
        }
        let message = items.map { item in
            "id=\(item.id.uuidString) title=\(item.analysis.title) summary=\(item.analysis.summary)"
        }.joined(separator: "\n")
        return AgentToolResult(tool: "search_captures", success: true, message: message)
    }

    private func updateCaptureAnalysis(arguments: [String: String]) throws -> AgentToolResult {
        guard let id = UUID(uuidString: arguments["id"] ?? "") else {
            return AgentToolResult(tool: "update_capture_analysis", success: false, message: "Valid id is required")
        }
        let updated = try CaptureHistoryService.shared.updateAnalysis(for: id) { analysis in
            if let title = arguments["title"], !title.isEmpty {
                analysis.title = title
            }
            if let summary = arguments["summary"], !summary.isEmpty {
                analysis.summary = summary
            }
            if let tags = arguments["tags"] {
                analysis.tags = tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            }
            if let actions = arguments["actions"] {
                analysis.actions = actions.split(separator: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            }
            analysis.rawResponse += "\n\n[Agent modified at \(Date().formatted(date: .abbreviated, time: .shortened))]"
        }
        guard let updated else {
            return AgentToolResult(tool: "update_capture_analysis", success: false, message: "Capture not found: \(id.uuidString)")
        }
        return AgentToolResult(tool: "update_capture_analysis", success: true, message: "Updated capture \(updated.id.uuidString): \(updated.analysis.title)")
    }

    private func deleteCapture(idText: String) throws -> AgentToolResult {
        guard let id = UUID(uuidString: idText) else {
            return AgentToolResult(tool: "delete_capture", success: false, message: "Valid id is required")
        }
        let deleted = try CaptureHistoryService.shared.deleteItem(id: id)
        return AgentToolResult(tool: "delete_capture", success: deleted, message: deleted ? "Deleted capture \(id.uuidString)" : "Capture not found: \(id.uuidString)")
    }
}
