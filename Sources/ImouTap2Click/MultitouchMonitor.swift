import Foundation
import MultitouchSupport

@_silgen_name("MTDeviceCreateList")
private func MTDeviceCreateList() -> Unmanaged<CFMutableArray>?

struct TouchKey: Hashable {
    let device: ObjectIdentifier
    let contact: Int32
}

struct TapRecognizer {
    private var starts: [TouchKey: (time: Double, x: Float, y: Float)] = [:]

    mutating func process(
        key: TouchKey,
        stage: Int,
        timestamp: Double,
        x: Float,
        y: Float
    ) -> Bool? {
        switch stage {
        case 3: // kMTPathStageMakeTouch
            starts[key] = (timestamp, x, y)
            return nil
        case 5: // kMTPathStageBreakTouch
            return finish(key: key, timestamp: timestamp, x: x, y: y)
        case 7: // kMTPathStageOutOfRange; fallback for sequences without BreakTouch
            return finish(key: key, timestamp: timestamp, x: x, y: y)
        default:
            return nil
        }
    }

    mutating func reset() {
        starts.removeAll(keepingCapacity: true)
    }

    private mutating func finish(
        key: TouchKey,
        timestamp: Double,
        x: Float,
        y: Float
    ) -> Bool? {
        guard let start = starts.removeValue(forKey: key) else { return nil }
        let duration = timestamp - start.time
        let dx = x - start.x
        let dy = y - start.y
        let distance = sqrt(dx * dx + dy * dy)
        guard duration >= 0, duration < 0.35, distance < 0.08 else { return nil }
        return start.x < 0.5
    }
}

private final class MultitouchCallbackState: @unchecked Sendable {
    private let lock = NSLock()
    private var recognizer = TapRecognizer()
    private var handler: ((Bool) -> Void)?

    func setHandler(_ handler: ((Bool) -> Void)?) {
        lock.lock()
        self.handler = handler
        recognizer.reset()
        lock.unlock()
    }

    func process(device: MTDevice, touches: UnsafeMutablePointer<MTTouch>, count: Int, timestamp: Double) {
        var taps: [Bool] = []

        lock.lock()
        for index in 0..<count {
            let touch = touches[index]
            let key = TouchKey(device: ObjectIdentifier(device), contact: touch.identifier)
            if let isLeft = recognizer.process(
                key: key,
                stage: Int(touch.stage.rawValue),
                timestamp: timestamp,
                x: touch.normalizedVector.position.x,
                y: touch.normalizedVector.position.y
            ) {
                taps.append(isLeft)
            }
        }
        let handler = self.handler
        lock.unlock()

        guard let handler else { return }
        for isLeft in taps { handler(isLeft) }
    }
}

private let callbackState = MultitouchCallbackState()

private let touchCallback: MTFrameCallbackFunction = { device, touches, count, timestamp, _ in
    guard count > 0, let touches else { return }
    callbackState.process(device: device, touches: touches, count: Int(count), timestamp: timestamp)
}

final class MultitouchMonitor {
    private var devices: [MTDevice] = []

    func start(onTap: @escaping (Bool) -> Void) {
        stop()
        callbackState.setHandler(onTap)
        devices = MTDeviceCreateList()?.takeRetainedValue() as? [MTDevice] ?? []
        for device in devices { device.register(contactFrameCallback: touchCallback); device.start(runMode: 0) }
    }

    func stop() {
        for device in devices {
            device.unregister(contactFrameCallback: touchCallback)
            device.stop()
        }
        devices.removeAll()
        callbackState.setHandler(nil)
    }

    deinit {
        stop()
    }
}
