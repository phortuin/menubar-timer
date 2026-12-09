import AppKit
import QuartzCore

/// Where the eyes on the progress bar look and how far they are closed.
struct EyePose: Equatable {
    /// Across the room the eyes have on the bar: 0 at its left end, 1 at its
    /// right end, 0.5 in the middle.
    var x = 0.5
    /// How far below the middle of the bar: 0 to 1.
    var y = 0.0
    /// How far the eyes are closed: 0 open, 1 shut.
    var lid = 0.0
}

/// The time constant of the eyes' movements: they cover 92% of a move in a
/// quarter second, the length of each half of a blink.
let eyeEase = 0.1

/// `value` moved toward `target` for `seconds`, slowing as it nears, the same
/// at any frame rate.
func approach(_ value: Double, to target: Double, after seconds: Double) -> Double {
    value + (target - value) * (1 - exp(-seconds / eyeEase))
}

/// The pose of eyes at `eyes` looking toward a pointer at `pointer`, both in
/// screen points with y up. Only the direction counts, not the distance: a
/// pointer anywhere below looks down, anywhere to the left looks left, so
/// with the menu bar at the top they mostly look down and to one side.
func following(pointer: CGPoint, eyes: CGPoint) -> EyePose {
    let dx = pointer.x - eyes.x
    let dy = eyes.y - pointer.y
    let distance = (dx * dx + dy * dy).squareRoot()
    guard distance > 0 else { return EyePose() }
    return EyePose(x: 0.5 + 0.5 * dx / distance, y: max(dy / distance, 0))
}

/// The eyes on the progress bar while a timer runs. They rest in the middle,
/// now and then follow the pointer for a while, then blink
/// and come back to the middle. `onChange` is called on every frame they move.
@MainActor
final class Eyes: NSObject {
    var onChange: () -> Void = {}
    private(set) var pose = EyePose()
    private var target = EyePose()
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval?
    private var next: Timer?
    private var pointerWatch: [Any] = []
    /// Whether the eyes stay on the pointer, as they do while the menu is open.
    private var watching = false
    private weak var view: NSView?

    /// Starts the eyes in the menu bar item `view`; does nothing when they run.
    func start(in view: NSView) {
        guard link == nil else { return }
        self.view = view
        let link = view.displayLink(target: self, selector: #selector(frame(_:)))
        link.isPaused = true
        // The common modes keep the eyes moving while the menu is open.
        link.add(to: .main, forMode: .common)
        self.link = link
        rest()
    }

    func stop() {
        guard let link else { return }
        link.invalidate()
        self.link = nil
        next?.invalidate()
        stopFollowing()
        watching = false
        lastFrame = nil
        pose = EyePose()
        target = EyePose()
    }

    /// Keeps the eyes on the pointer, blinking now and then, until called
    /// with false; then they rest and wander again.
    func watchPointer(_ on: Bool) {
        guard link != nil, on != watching else { return }
        watching = on
        stopFollowing()
        if on {
            target.lid = 0
            lookAtPointer()
            blinkLater()
        } else {
            rest()
        }
    }

    /// Glides the eyes to the middle and shuts them, then calls `done`.
    func fallAsleep(then done: @escaping @MainActor () -> Void) {
        watching = false
        stopFollowing()
        target = EyePose(lid: 1)
        move()
        after(0.25) { _ in done() }
    }

    private func blinkLater() {
        after(.random(in: 2...5)) { $0.blink() }
    }

    private func rest() {
        // Resting eyes are open, also when a blink was cut short.
        target = EyePose()
        move()
        after(.random(in: 2...5)) { $0.wander() }
    }

    private func wander() {
        follow()
        after(.random(in: 1.5...3)) { $0.blink() }
    }

    private func blink() {
        stopFollowing()
        target.lid = 1
        move()
        after(0.25) { eyes in
            eyes.target.lid = 0
            eyes.move()
            eyes.after(0.25) { eyes in
                if eyes.watching {
                    eyes.blinkLater()
                } else {
                    eyes.rest()
                }
            }
        }
    }

    private func follow() {
        lookAtPointer()
        let look: (NSEvent) -> Void = { [weak self] _ in
            MainActor.assumeIsolated { self?.lookAtPointer() }
        }
        // Reading where the pointer is needs no permission, unlike keys.
        if let global = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: look) {
            pointerWatch.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: { look($0); return $0 }) {
            pointerWatch.append(local)
        }
    }

    private func stopFollowing() {
        pointerWatch.forEach(NSEvent.removeMonitor)
        pointerWatch = []
    }

    private func lookAtPointer() {
        guard let frame = view?.window?.frame else { return }
        aim(following(pointer: NSEvent.mouseLocation, eyes: CGPoint(x: frame.midX, y: frame.midY)))
    }

    /// Sends the eyes to `pose`, keeping how far they are closed.
    private func aim(_ pose: EyePose) {
        target.x = pose.x
        target.y = pose.y
        move()
    }

    private func move() {
        link?.isPaused = false
    }

    private func after(_ seconds: Double, _ action: @escaping @MainActor (Eyes) -> Void) {
        next?.invalidate()
        let timer = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                if let self { action(self) }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        next = timer
    }

    @objc private func frame(_ link: CADisplayLink) {
        // The first frame after a pause has no previous one to measure from;
        // a long gap (a busy main thread) is capped so the eyes don't jump.
        let seconds = lastFrame.map { min(link.timestamp - $0, 0.1) } ?? link.duration
        lastFrame = link.timestamp
        // An open menu takes the mouse events, so the pointer is read here.
        if watching {
            lookAtPointer()
        }
        let before = pose
        pose.x = approach(pose.x, to: target.x, after: seconds)
        pose.y = approach(pose.y, to: target.y, after: seconds)
        pose.lid = approach(pose.lid, to: target.lid, after: seconds)
        // Closer than this, a hundredth of a point on the longest bar, the
        // eyes have arrived and, unless they watch the pointer, the frames stop.
        let near = 0.0001
        if abs(pose.x - target.x) < near, abs(pose.y - target.y) < near, abs(pose.lid - target.lid) < near {
            pose = target
            if !watching {
                link.isPaused = true
                lastFrame = nil
            }
        }
        if pose != before {
            onChange()
        }
    }
}
