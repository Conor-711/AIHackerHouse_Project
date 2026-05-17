import AppKit
import Combine
import Foundation

@MainActor
final class CapturePipelineController: ObservableObject {
    @Published var status: CapturePipelineStatus = .idle
    @Published var pendingScreenshot: NSImage?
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
            _ = try CaptureHistoryService.shared.save(jpegData: jpegData, analysis: analysis)
            reloadHistory()
            pendingJPEGData = nil
            status = .succeeded
            PetStateManager.shared.update(for: status)
        } catch {
            setFailure(error.localizedDescription)
        }
    }

    func cancelPendingRemark() {
        pendingJPEGData = nil
        pendingScreenshot = nil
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
}
