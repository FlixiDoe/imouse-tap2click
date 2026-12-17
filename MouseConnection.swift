import AppKit
import IOKit
import MultitouchSupport

// Serialize touch state and connection changes on the main queue.
private weak var currentMonitor: MultitouchMonitor?

private let receiveTouches: MTFrameCallbackFunction = { device, contacts, count, time, _ in
    guard let contacts, count > 0 else {
        DispatchQueue.main.async {
            if currentMonitor?.mouse === device { currentMonitor?.reset() }
        }
        return
    }
    for index in 0..<Int(count) {
        let touch = contacts[index]
        guard [3, 4, 5, 7].contains(touch.stage.rawValue) else { continue }
        DispatchQueue.main.async {
            currentMonitor?.receive(device, touch: touch, time: time)
        }
    }
}

final class MultitouchMonitor {
    private var gesture = HoldGesture()
    private var holdTimer: Timer?
    private var motionTap: CFMachPort?
    fileprivate var mouse: MTDevice?
    private var onTap: ((Bool) -> Void)?
    private var timer: Timer?

    func start(onTap: @escaping (Bool) -> Void) {
        self.onTap = onTap
        currentMonitor = self
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.willSleepNotification,
            object: nil, queue: .main) { [weak self] _ in self?.reset() }
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification,
            object: nil, queue: .main) { [weak self] _ in self?.reset() }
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
            reset()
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
        let id = touch.identifier
        switch touch.stage.rawValue {
        case 3:
            emit(gesture.begin(id, time: time, x: point.x, y: point.y))
            if gesture.pending {
                holdTimer?.invalidate()
                let timer = Timer(timeInterval: HoldGesture.delay, repeats: false) { [weak self] _ in
                    guard let self else { return }
                    guard !CGEventSource.buttonState(.hidSystemState, button: .left),
                          !CGEventSource.buttonState(.hidSystemState, button: .right) else {
                        self.emit(self.gesture.cancel())
                        return
                    }
                    self.emit(self.gesture.hold())
                }
                holdTimer = timer
                RunLoop.main.add(timer, forMode: .common)
            }
        case 4:
            gesture.move(id, x: point.x, y: point.y)
        default:
            emit(gesture.end(id, time: time, x: point.x, y: point.y))
        }
        if !gesture.pending { holdTimer?.invalidate(); holdTimer = nil }
    }

    fileprivate func reset() {
        holdTimer?.invalidate()
        holdTimer = nil
        emit(gesture.reset())
    }

    private func emit(_ action: HoldGesture.Action?) {
        switch action {
        case .tap(let left): onTap?(left)
        case .down(let left):
            // Some devices continue to send plain movement during a synthetic press.
            motionTap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                options: .defaultTap, eventsOfInterest: 1 << CGEventType.mouseMoved.rawValue,
                callback: { _, type, event, _ in
                    if type == .mouseMoved, let left = currentMonitor?.gesture.heldLeft {
                        event.type = left ? .leftMouseDragged : .rightMouseDragged
                        event.setIntegerValueField(.mouseEventButtonNumber, value: left ? 0 : 1)
                    }
                    return Unmanaged.passUnretained(event)
                }, userInfo: nil)
            if let motionTap, let source = CFMachPortCreateRunLoopSource(nil, motionTap, 0) {
                CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            }
            post(left, down: true)
        case .up(let left):
            if let motionTap { CFMachPortInvalidate(motionTap) }
            motionTap = nil
            post(left, down: false)
        case nil: break
        }
    }

    private func post(_ left: Bool, down: Bool) {
        guard let point = CGEvent(source: nil)?.location else { return }
        let type: CGEventType = left ? (down ? .leftMouseDown : .leftMouseUp)
                                    : (down ? .rightMouseDown : .rightMouseUp)
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point,
                mouseButton: left ? .left : .right)?.post(tap: .cghidEventTap)
    }
}
