import AppKit
import Combine
import Foundation

@MainActor
final class AppState: ObservableObject {
    @Published var pipeline = CapturePipelineController()
    @Published var petState = PetStateManager.shared
    @Published var agent = OpenClawAgentService.shared
    @Published var exporter = AgentExportService.shared
    @Published var configStatusText = "Checking local config"

    private let inputMonitor = InputMonitor()
    private var cancellables = Set<AnyCancellable>()
    private var hasStarted = false
    private var hasShownPet = false

    init() {
        pipeline.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
        pipeline.$status
            .sink { [weak self] status in
                Task { @MainActor in
                    self?.handlePipelineStatus(status)
                }
            }
            .store(in: &cancellables)
        agent.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
        exporter.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
    }

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        inputMonitor.onCaptureTrigger = { [weak self] in
            Task { @MainActor in
                await self?.pipeline.beginCapture()
            }
        }
        inputMonitor.onThreeFingerDoubleTap = {
            PetWindowController.shared.playPatAnimation()
        }
        inputMonitor.start()
        refreshConfigStatus()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            showPetIfNeeded()
        }
    }

    func showPetIfNeeded() {
        guard !hasShownPet else { return }
        hasShownPet = true
        PetWindowController.shared.show()
    }

    func refreshConfigStatus() {
        do {
            let config = try LocalConfigService.shared.loadConfig()
            configStatusText = "Ready: \(config.qwenVisionModel)"
        } catch {
            configStatusText = error.localizedDescription
        }
    }

    private func handlePipelineStatus(_ status: CapturePipelineStatus) {
        if status == .waitingForRemark {
            CaptureRemarkWindowController.shared.show(
                anchor: pipeline.pendingRemarkAnchor,
                onSubmit: { [weak self] remark in
                    Task { @MainActor in
                        CaptureRemarkWindowController.shared.close()
                        await self?.pipeline.submitRemark(remark)
                    }
                },
                onSkip: { [weak self] in
                    Task { @MainActor in
                        CaptureRemarkWindowController.shared.close()
                        await self?.pipeline.submitRemark("")
                    }
                },
                onCancel: { [weak self] in
                    Task { @MainActor in
                        CaptureRemarkWindowController.shared.close()
                        self?.pipeline.cancelPendingRemark()
                    }
                }
            )
        }
    }
}
