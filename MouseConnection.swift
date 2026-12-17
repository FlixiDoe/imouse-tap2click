import Foundation
import IOKit
import MultitouchSupport

// Serialize touch state and connection changes on the main queue.
private weak var currentMonitor: MultitouchMonitor?

private let receiveTouches: MTFrameCallbackFunction = { device, contacts, count, time, _ in
    guard let contacts, count > 0 else { return }
    for index in 0..<Int(count) {
        let touch = contacts[index]
        guard touch.stage.rawValue == 3 || touch.stage.rawValue == 7 else { continue }
        DispatchQueue.main.async {
            currentMonitor?.receive(device, touch: touch, time: time)
        }
    }
}

final class MultitouchMonitor {
    private struct Start {
        let time: Double
        let point: MTPoint
    }

    private var starts: [Int32: Start] = [:]
    private var mouse: MTDevice?
    private var onTap: ((Bool) -> Void)?
    private var timer: Timer?

    func start(onTap: @escaping (Bool) -> Void) {
        self.onTap = onTap
        currentMonitor = self
        refresh()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        timer?.tolerance = 0.3
    }

    private func refresh() {
        if let mouse {
            if mouse.isAlive && mouse.isRunning && Self.isMouse(mouse) { return }
            self.mouse = nil
            mouse.unregister(contactFrameCallback: receiveTouches)
            mouse.stop()
            starts.removeAll()
        }
        guard let devices = MTDeviceCreateList() as? [MTDevice],
              let candidate = devices.first(where: Self.isMouse),
              candidate.register(contactFrameCallback: receiveTouches) else { return }
        mouse = candidate
        candidate.start(runMode: 0)
    }

    private static func isMouse(_ device: MTDevice) -> Bool {
        let service = MTDeviceGetService(device)
        guard service != 0, IOObjectConformsTo(service, "AppleMultitouchDevice") != 0 else { return false }
        let product = IORegistryEntryCreateCFProperty(service, "ProductID" as CFString, nil, 0)
        return (product?.takeRetainedValue() as? Int) == 0x0269
    }

    fileprivate func receive(_ device: MTDevice, touch: MTTouch, time: Double) {
        guard mouse === device else { return }
        let point = touch.normalizedVector.position
        if touch.stage.rawValue == 3 {
            starts[touch.identifier] = Start(time: time, point: point)
            return
        }
        guard let start = starts.removeValue(forKey: touch.identifier),
              time >= start.time, time - start.time < 0.35,
              hypotf(point.x - start.point.x, point.y - start.point.y) < 0.08 else { return }
        onTap?(start.point.x < 0.5)
    }
}
