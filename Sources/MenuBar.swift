import AppKit
import Observation

/// The menu bar item: the progress bar while a timer runs, the sleepy face
/// otherwise, awake while the menu is open, and the menu under it.
@MainActor
final class MenuBar: NSObject, NSMenuDelegate {
    private let countdown = Countdown()
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let eyes = Eyes()
    private let sleepy = face(eyes: nil)
    /// Whether the face shows its eyes with no timer running: while the menu
    /// is open, and while it falls asleep after.
    private var awake = false

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        formatter.timeZone = .autoupdatingCurrent
        return formatter
    }()

    override init() {
        super.init()
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        eyes.onChange = { [weak self] in self?.draw() }
        observe()
    }

    /// Updates the item now and again whenever the countdown it shows changes.
    private func observe() {
        withObservationTracking {
            update()
        } onChange: { [weak self] in
            Task { @MainActor in self?.observe() }
        }
    }

    private func update() {
        if countdown.isRunning || awake, let button = item.button {
            eyes.start(in: button)
        } else {
            eyes.stop()
        }
        draw()
    }

    private func draw() {
        guard let button = item.button else { return }
        if countdown.isRunning {
            let time = formatCountdown(countdown.remaining)
            button.image = progressBar(time: time, left: countdown.remaining, of: countdown.length, eyes: eyes.pose)
            button.setAccessibilityLabel("\(time) left")
        } else {
            button.image = awake ? face(eyes: eyes.pose) : sleepy
            button.setAccessibilityLabel("No timer running")
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        awake = true
        update()
        eyes.watchPointer(true)
    }

    func menuDidClose(_ menu: NSMenu) {
        guard !countdown.isRunning else {
            awake = false
            eyes.watchPointer(false)
            return
        }
        // The menu sends a chosen item's action after this, so a timer
        // started from it may be running by the time the eyes have shut;
        // they then start afresh on the progress bar.
        fallAsleep()
    }

    /// Shows the face awake while its eyes glide to the middle and shut, then
    /// the sleepy face.
    private func fallAsleep() {
        awake = true
        eyes.fallAsleep { [weak self] in
            guard let self else { return }
            awake = false
            eyes.stop()
            update()
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if let end = countdown.end {
            // An item without an action shows greyed out.
            menu.addItem(NSMenuItem(title: "Stops at \(Self.clock.string(from: end))", action: nil, keyEquivalent: ""))
            menu.addItem(.separator())
            menu.addItem(button("Add 5 minutes") { $0.countdown.addFive() })
            menu.addItem(button("Clear timer") { menuBar in
                menuBar.fallAsleep()
                menuBar.countdown.clear()
            })
        } else {
            for preset in Preset.all {
                menu.addItem(button(preset.title) { $0.countdown.start(preset) })
            }
            menu.addItem(button("Until \(Self.clock.string(from: countdown.until))") {
                // The menu item may show a moment that has just passed.
                $0.countdown.start(until: nextUntil(after: .now), message: "Yep, it’s that fucking late already")
            })
        }
        menu.addItem(.separator())
        menu.addItem(button("About MenubarTimer") { _ in
            NSApp.activate()
            NSApp.orderFrontStandardAboutPanel()
        })
        menu.addItem(button("Quit", key: "q") { _ in NSApp.terminate(nil) })
    }

    private func button(_ title: String, key: String = "", _ run: @escaping @MainActor (MenuBar) -> Void) -> NSMenuItem {
        let action = MenuAction { [weak self] in
            if let self { run(self) }
        }
        let item = NSMenuItem(title: title, action: #selector(MenuAction.fire), keyEquivalent: key)
        item.target = action
        // The item holds on to its action: a menu item's target is weak.
        item.representedObject = action
        return item
    }
}

@MainActor
private final class MenuAction: NSObject {
    let run: () -> Void

    init(_ run: @escaping () -> Void) {
        self.run = run
    }

    @objc func fire() {
        run()
    }
}
