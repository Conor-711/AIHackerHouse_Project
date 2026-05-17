import Foundation

private typealias MTDeviceRef = UnsafeMutableRawPointer
private typealias MTContactCallback = @convention(c) (MTDeviceRef?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
private typealias MTDeviceCreateList = @convention(c) () -> Unmanaged<CFArray>
private typealias MTRegisterContactFrameCallback = @convention(c) (MTDeviceRef?, MTContactCallback?) -> Void
private typealias MTDeviceStart = @convention(c) (MTDeviceRef?, Int32) -> Void

extension Notification.Name {
    static let multitouchRawTouchCountChanged = Notification.Name("AIHackerHouse.multitouchRawTouchCountChanged")
}

private let multitouchCallback: MTContactCallback = { _, _, fingerCount, _, _ in
    NotificationCenter.default.post(
        name: .multitouchRawTouchCountChanged,
        object: nil,
        userInfo: ["fingerCount": Int(fingerCount)]
    )
    return 0
}

final class MultitouchBridge {
    static let shared = MultitouchBridge()

    private var frameworkHandle: UnsafeMutableRawPointer?
    private var devices: [MTDeviceRef] = []
    private var registerCallback: MTRegisterContactFrameCallback?
    private var startDevice: MTDeviceStart?
    private(set) var isRunning = false

    private init() {}

    func start() -> Bool {
        guard !isRunning else { return true }
        let path = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
        guard let handle = dlopen(path, RTLD_NOW) else {
            AppLogger.error("Failed to load MultitouchSupport private framework")
            return false
        }
        guard let createListSymbol = dlsym(handle, "MTDeviceCreateList"),
              let registerSymbol = dlsym(handle, "MTRegisterContactFrameCallback"),
              let startSymbol = dlsym(handle, "MTDeviceStart") else {
            dlclose(handle)
            AppLogger.error("Failed to resolve MultitouchSupport symbols")
            return false
        }

        let createList = unsafeBitCast(createListSymbol, to: MTDeviceCreateList.self)
        let registerCallback = unsafeBitCast(registerSymbol, to: MTRegisterContactFrameCallback.self)
        let startDevice = unsafeBitCast(startSymbol, to: MTDeviceStart.self)
        let deviceArray = createList().takeRetainedValue() as NSArray
        let resolvedDevices = deviceArray.compactMap { item -> MTDeviceRef? in
            let unmanaged = Unmanaged<AnyObject>.passUnretained(item as AnyObject)
            return MTDeviceRef(unmanaged.toOpaque())
        }

        guard !resolvedDevices.isEmpty else {
            dlclose(handle)
            AppLogger.error("No multitouch devices found")
            return false
        }

        self.frameworkHandle = handle
        self.registerCallback = registerCallback
        self.startDevice = startDevice
        self.devices = resolvedDevices

        for device in resolvedDevices {
            registerCallback(device, multitouchCallback)
            startDevice(device, 0)
        }
        isRunning = true
        AppLogger.info("Multitouch private bridge started with \(resolvedDevices.count) device(s)")
        return true
    }
}
