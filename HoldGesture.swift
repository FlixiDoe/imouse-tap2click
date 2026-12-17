import Foundation

struct HoldGesture {
    enum Action: Equatable {
        case tap(Bool)
        case down(Bool)
        case up(Bool)
    }

    private struct Contact {
        let id: Int32
        let time: Double
        let x: Float
        let y: Float
        var left: Bool { x < 0.5 }
    }

    static let delay = 0.45
    private var contact: Contact?
    private var fingers = Set<Int32>()
    private(set) var heldLeft: Bool?
    var pending: Bool { contact != nil && heldLeft == nil }

    mutating func begin(_ id: Int32, time: Double, x: Float, y: Float) -> Action? {
        fingers.insert(id)
        guard fingers.count == 1, contact == nil else { return cancel() }
        contact = Contact(id: id, time: time, x: x, y: y)
        return nil
    }

    mutating func move(_ id: Int32, x: Float, y: Float) {
        guard let start = contact, start.id == id, pending else { return }
        if hypotf(x - start.x, y - start.y) >= 0.08 { contact = nil }
    }

    mutating func hold() -> Action? {
        guard let start = contact, pending else { return nil }
        heldLeft = start.left
        return .down(start.left)
    }

    mutating func end(_ id: Int32, time: Double, x: Float, y: Float) -> Action? {
        fingers.remove(id)
        move(id, x: x, y: y)
        guard let start = contact, start.id == id else { return nil }
        if heldLeft != nil { return cancel() }
        contact = nil
        guard time >= start.time, time - start.time < 0.35 else { return nil }
        return .tap(start.left)
    }

    mutating func cancel() -> Action? {
        contact = nil
        defer { heldLeft = nil }
        return heldLeft.map(Action.up)
    }

    mutating func reset() -> Action? {
        fingers.removeAll()
        return cancel()
    }
}
