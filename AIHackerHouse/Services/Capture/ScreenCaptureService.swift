import AppKit
import CoreGraphics
import Foundation
import ScreenCaptureKit

struct ScreenCaptureService {
    static let shared = ScreenCaptureService()

    func captureMouseScreen() async throws -> NSImage {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let display = displayContainingMouse(from: content.displays) ?? content.displays.first else {
            throw CaptureError.noDisplay
        }
        let configuration = SCStreamConfiguration()
        configuration.width = display.width
        configuration.height = display.height
        configuration.showsCursor = true
        let filter = SCContentFilter(display: display, excludingWindows: [])
        let cgImage = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
        return ImageCompressionService.shared.image(from: cgImage)
    }

    private func displayContainingMouse(from displays: [SCDisplay]) -> SCDisplay? {
        let mouse = NSEvent.mouseLocation
        return displays.first { display in
            display.frame.contains(mouse)
        }
    }

    enum CaptureError: LocalizedError {
        case noDisplay

        var errorDescription: String? {
            switch self {
            case .noDisplay:
                return "No display is available for capture"
            }
        }
    }
}
