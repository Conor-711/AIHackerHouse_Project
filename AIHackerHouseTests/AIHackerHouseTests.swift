//
//  AIHackerHouseTests.swift
//  AIHackerHouseTests
//
//  Created by wind on 2026/5/17.
//

import Combine
import Foundation
import Testing
@testable import AIHackerHouse

struct AIHackerHouseTests {

    @Test func appConfigExampleUsesQwen36Plus() async throws {
        #expect(AppConfig.example.qwenVisionModel == "qwen3.6-plus")
        #expect(AppConfig.example.dashScopeBaseURL.contains("dashscope.aliyuncs.com"))
    }

    @Test func capturePipelineStatusDisplaysFailureMessage() async throws {
        let status = CapturePipelineStatus.failed("Network unavailable")
        #expect(status.displayText == "Network unavailable")
    }

    @Test func visionAnalysisCodableRoundTrip() async throws {
        let analysis = VisionAnalysis(
            title: "测试笔记",
            summary: "摘要",
            tags: ["截图", "测试"],
            actions: ["继续实现"],
            userRemark: "备注",
            rawResponse: "{}"
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let data = try encoder.encode(analysis)
        let decoded = try decoder.decode(VisionAnalysis.self, from: data)
        #expect(decoded.title == analysis.title)
        #expect(decoded.tags == analysis.tags)
    }

}
