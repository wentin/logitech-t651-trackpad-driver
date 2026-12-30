import Foundation

struct TouchContact: Equatable {
    let id: Int
    let x: Double
    let y: Double
}

enum GestureAction: Equatable {
    case pointer(dx: Double, dy: Double)
    case click
    case doubleClick
    case rightClick
    case scroll(dx: Double, dy: Double)
    case missionControl
    case appExpose
    case previousSpace
    case nextSpace
    case zoomIn
    case zoomOut
}

struct GestureEngine {
    private enum TwoFingerMode {
        case undecided
        case scrolling
        case pinching
    }

    private struct Position {
        let x: Double
        let y: Double
    }

    private var previousContacts: [TouchContact] = []
    private var singleTouchStart: (position: Position, time: TimeInterval)?
    private var multiTouchStart: (position: Position, count: Int)?
    private var twoFingerStart: (
        center: Position,
        distance: Double,
        time: TimeInterval,
        tapEligible: Bool,
        anchorID: Int?,
        anchorPosition: Position?
    )?
    private var twoFingerMode: TwoFingerMode = .undecided
    private var lastPinchDistance: Double?
    private var lastSingleTap: (position: Position, time: TimeInterval)?

    private let pointerGain = 1_600.0
    private let scrollGain = 4_000.0
    private let tapDuration = 0.25
    private let doubleTapInterval = 0.5
    private let tapMovement = 0.015
    private let swipeDistance = 0.08
    private let gestureIntentThreshold = 0.015
    private let pinchStep = 0.035

    mutating func process(_ contacts: [TouchContact], at time: TimeInterval) -> [GestureAction] {
        let contacts = contacts.sorted { $0.id < $1.id }
        let count = contacts.count
        var actions: [GestureAction] = []

        if count == 0 {
            if previousContacts.count == 1 {
                if let start = singleTouchStart,
                   time - start.time <= tapDuration,
                   let previous = previousContacts.first,
                   distance(from: start.position, to: Position(x: previous.x, y: previous.y)) <= tapMovement {
                    let tapPosition = Position(x: previous.x, y: previous.y)
                    if let lastSingleTap,
                       time >= lastSingleTap.time,
                       time - lastSingleTap.time <= doubleTapInterval,
                       distance(from: lastSingleTap.position, to: tapPosition) <= tapMovement {
                        actions.append(.doubleClick)
                        self.lastSingleTap = nil
                    } else {
                        actions.append(.click)
                        lastSingleTap = (tapPosition, time)
                    }
                } else {
                    lastSingleTap = nil
                }
            } else if previousContacts.count == 2,
                      let start = twoFingerStart,
                      start.tapEligible,
                      case .undecided = twoFingerMode,
                      time >= start.time,
                      time - start.time <= tapDuration,
                      let endCenter = centroid(previousContacts),
                      distance(from: start.center, to: endCenter) <= tapMovement,
                      abs(separation(previousContacts) - start.distance) <= tapMovement {
                actions.append(.rightClick)
                lastSingleTap = nil
            }

            if let action = finishMultiTouchSwipe() {
                actions.append(action)
            }

            previousContacts = []
            singleTouchStart = nil
            multiTouchStart = nil
            twoFingerStart = nil
            twoFingerMode = .undecided
            lastPinchDistance = nil
            return actions
        }

        if count < 3, previousContacts.count >= 3, let action = finishMultiTouchSwipe() {
            actions.append(action)
        }

        if count == 1 {
            if previousContacts.count == 2,
               let current = contacts.first,
               let start = twoFingerStart,
               start.tapEligible,
               start.anchorID == current.id,
               let anchorPosition = start.anchorPosition,
               case .undecided = twoFingerMode,
               time >= start.time,
               time - start.time <= tapDuration,
               distance(
                from: anchorPosition,
                to: Position(x: current.x, y: current.y)
               ) <= tapMovement,
               let endCenter = centroid(previousContacts),
               distance(from: start.center, to: endCenter) <= tapMovement,
               abs(separation(previousContacts) - start.distance) <= tapMovement {
                actions.append(.rightClick)
                lastSingleTap = nil
            }
            if let current = contacts.first, previousContacts.isEmpty {
                singleTouchStart = (Position(x: current.x, y: current.y), time)
            } else if previousContacts.count > 1 {
                singleTouchStart = nil
            } else if let current = contacts.first, let previous = previousContacts.first {
                if let start = singleTouchStart,
                   distance(from: start.position, to: Position(x: current.x, y: current.y)) > tapMovement {
                    lastSingleTap = nil
                }
                let dx = (current.x - previous.x) * pointerGain
                let dy = (current.y - previous.y) * pointerGain
                if abs(dx) + abs(dy) > 0 {
                    actions.append(.pointer(dx: dx, dy: dy))
                }
            }
            multiTouchStart = nil
            twoFingerStart = nil
            twoFingerMode = .undecided
            lastPinchDistance = nil
        } else if count == 2, let center = centroid(contacts) {
            singleTouchStart = nil
            lastSingleTap = nil
            let currentSeparation = separation(contacts)
            if previousContacts.count != 2 {
                twoFingerStart = (
                    center,
                    currentSeparation,
                    time,
                    previousContacts.count <= 1,
                    previousContacts.first?.id,
                    previousContacts.first.map { Position(x: $0.x, y: $0.y) }
                )
                twoFingerMode = .undecided
                lastPinchDistance = currentSeparation
            } else if let start = twoFingerStart, let previousCenter = centroid(previousContacts) {
                let centerTravel = distance(from: start.center, to: center)
                let separationChange = currentSeparation - start.distance
                switch twoFingerMode {
                case .undecided:
                    if abs(separationChange) >= gestureIntentThreshold,
                       abs(separationChange) >= centerTravel * 1.25 {
                        twoFingerMode = .pinching
                        emitPinchIfReady(distance: currentSeparation, into: &actions)
                    } else if centerTravel >= gestureIntentThreshold,
                              centerTravel >= abs(separationChange) * 1.25 {
                        twoFingerMode = .scrolling
                        actions.append(.scroll(
                            dx: (start.center.x - center.x) * scrollGain,
                            dy: (start.center.y - center.y) * scrollGain
                        ))
                    }
                case .scrolling:
                    actions.append(.scroll(
                        dx: (previousCenter.x - center.x) * scrollGain,
                        dy: (previousCenter.y - center.y) * scrollGain
                    ))
                case .pinching:
                    emitPinchIfReady(distance: currentSeparation, into: &actions)
                }
            }
            multiTouchStart = nil
        } else if count == 3 || count == 4 {
            singleTouchStart = nil
            lastSingleTap = nil
            if previousContacts.count != count {
                if let center = centroid(contacts) {
                    multiTouchStart = (center, count)
                }
            }
            twoFingerStart = nil
            twoFingerMode = .undecided
            lastPinchDistance = nil
        } else {
            singleTouchStart = nil
            multiTouchStart = nil
            twoFingerStart = nil
            twoFingerMode = .undecided
            lastPinchDistance = nil
        }

        previousContacts = contacts
        return actions
    }

    private func centroid(_ contacts: [TouchContact]) -> Position? {
        guard !contacts.isEmpty else { return nil }
        let total = contacts.reduce(into: (x: 0.0, y: 0.0)) {
            $0.x += $1.x
            $0.y += $1.y
        }
        return Position(x: total.x / Double(contacts.count), y: total.y / Double(contacts.count))
    }

    private func separation(_ contacts: [TouchContact]) -> Double {
        guard contacts.count == 2 else { return 0 }
        let dx = contacts[0].x - contacts[1].x
        let dy = contacts[0].y - contacts[1].y
        return (dx * dx + dy * dy).squareRoot()
    }

    private func distance(from first: Position, to second: Position) -> Double {
        let dx = first.x - second.x
        let dy = first.y - second.y
        return (dx * dx + dy * dy).squareRoot()
    }

    private mutating func emitPinchIfReady(distance: Double, into actions: inout [GestureAction]) {
        let delta = distance - (lastPinchDistance ?? distance)
        guard abs(delta) >= pinchStep else { return }
        actions.append(delta > 0 ? .zoomIn : .zoomOut)
        lastPinchDistance = distance
    }

    private mutating func finishMultiTouchSwipe() -> GestureAction? {
        defer { multiTouchStart = nil }
        guard let start = multiTouchStart,
              previousContacts.count == start.count,
              let previous = centroid(previousContacts) else {
            return nil
        }

        let dx = previous.x - start.position.x
        let dy = previous.y - start.position.y
        guard max(abs(dx), abs(dy)) >= swipeDistance else { return nil }
        if abs(dx) > abs(dy) {
            return dx < 0 ? .previousSpace : .nextSpace
        }
        return dy < 0 ? .missionControl : .appExpose
    }

}
