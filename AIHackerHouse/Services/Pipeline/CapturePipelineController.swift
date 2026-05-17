import AppKit
import Combine
import Foundation

@MainActor
final class CapturePipelineController: ObservableObject {
    @Published var status: CapturePipelineStatus = .idle
    @Published var pendingScreenshot: NSImage?
    @Published var pendingRemarkAnchor: NSPoint?
    @Published var latestAnalysis: VisionAnalysis?
    @Published var historyItems: [CaptureHistoryItem] = []

    private var pendingJPEGData: Data?
    private var isSubmittingRemark = false

    init() {
        reloadHistory()
    }

    func beginCapture() async {
        guard case .capturing = status else {
            await captureScreenshot()
            return
        }
    }

    func submitRemark(_ remark: String) async {
        guard !isSubmittingRemark else { return }
        guard let jpegData = pendingJPEGData else {
            setFailure("No pending screenshot to analyze")
            return
        }
        isSubmittingRemark = true
        defer {
            isSubmittingRemark = false
        }
        do {
            status = .analyzing
            PetStateManager.shared.update(for: status)
            let config = try LocalConfigService.shared.loadConfig()
            let analysis = try await QwenVisionService.shared.analyze(jpegData: jpegData, userRemark: remark, config: config)
            latestAnalysis = analysis
            let previousItems = try CaptureHistoryService.shared.loadItems()
            let savedItem = try CaptureHistoryService.shared.save(jpegData: jpegData, analysis: analysis)
            reloadHistory()
            pendingJPEGData = nil
            pendingScreenshot = nil
            pendingRemarkAnchor = nil
            PetStateManager.shared.awardCaptureExperience()
            let associationNote = CaptureAssociationService.shared.note(for: savedItem, previousItems: previousItems)
            PetWindowController.shared.dragTextWindowFromEdge(text: associationNote)
            status = .succeeded
            PetStateManager.shared.update(for: status)
        } catch {
            saveFailedAnalysis(jpegData: jpegData, remark: remark, error: error)
            setFailure(error.localizedDescription)
        }
    }

    func cancelPendingRemark() {
        pendingJPEGData = nil
        pendingScreenshot = nil
        pendingRemarkAnchor = nil
        status = .idle
        PetStateManager.shared.update(for: status)
    }

    func reloadHistory() {
        historyItems = (try? CaptureHistoryService.shared.loadItems()) ?? []
    }

    private func captureScreenshot() async {
        do {
            status = .capturing
            PetStateManager.shared.update(for: status)
            pendingRemarkAnchor = NSEvent.mouseLocation
            let screenshot = try await ScreenCaptureService.shared.captureMouseScreen()
            let jpegData = try ImageCompressionService.shared.jpegData(from: screenshot)
            pendingScreenshot = screenshot
            pendingJPEGData = jpegData
            status = .waitingForRemark
            PetStateManager.shared.update(for: status)
        } catch {
            setFailure(error.localizedDescription)
        }
    }

    private func setFailure(_ message: String) {
        status = .failed(message)
        PetStateManager.shared.update(for: status)
    }

    private func saveFailedAnalysis(jpegData: Data, remark: String, error: Error) {
        let analysis = VisionAnalysis(
            title: "分析未完成",
            summary: error.localizedDescription,
            tags: ["待分析"],
            actions: ["检查 .aihackerhouse.local.json 后重新截图"],
            userRemark: remark,
            rawResponse: error.localizedDescription
        )
        latestAnalysis = analysis
        _ = try? CaptureHistoryService.shared.save(jpegData: jpegData, analysis: analysis)
        reloadHistory()
        pendingJPEGData = nil
        pendingScreenshot = nil
        pendingRemarkAnchor = nil
    }
}
