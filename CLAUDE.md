# MenubarTimer — project notes

A menu bar timer for macOS 27, an AppKit status item and menu, no Dock icon. Built
from `project.yml` with XcodeGen; the `.xcodeproj` is generated and not in
git. Signed to run locally (no Apple ID). Until v0.2.1 it was a Python app
on rumps; that version lives in the git history.

## Vocabulary

- **Progress bar**: the time left and an outlined bar in the menu bar while a
  timer runs. The bar is as long as the timer: 20 points for 5 minutes, for
  every timer, up to 120 points for 30 minutes or more. It is never shorter
  than 5 minutes: a shorter until timer starts partly gone. Its fill has two
  parts on that same scale: the time left, solid, and right of it the time
  gone, faint, so the bar is never empty. A timer longer than 30 minutes
  stays all solid until 30 are left. The solid part gets shorter every
  second, and its last pixel fades rather than going at once. Add five makes
  the bar and the solid part 5 minutes longer. When nothing runs, the menu
  bar shows the sleepy face instead.
- **Eyes**: two pupils on the progress bar, which is their white. They rest
  in the middle, now and then follow the pointer for a while (its
  direction, not its distance, so mostly down and to the left), then blink
  (slowly, not a snap) and glide back to the middle. While the menu is open
  they stay on the pointer, still blinking now and then. Each is a hole in
  the bar inside a ring, so it reads on the solid part, the faint part, and
  with one eye on each.
- **Sleepy face**: the menu bar icon while no timer runs: a solid pill the
  size of a short progress bar, with closed eyes cut out of it.
  While the menu is open it wakes: the eyes open and follow the pointer, as
  on the progress bar. When the menu closes, and after Clear timer, they
  glide to the middle and shut before the sleepy face returns. They can't start before macOS
  reports the close: its two close signals (`menuDidClose` and the end of
  tracking) arrive together, and there is no earlier one.
- **Preset timers**: 5 min break (to wander, but not for too long), 30 min
  meeting, 60 min meeting, at the top of the menu while no timer runs. The break
  says "Back to work you fucking slacker", both meetings "Wrap it up!".
- **Until timer**: Until HH:MM, below the preset timers, counting
  down to the next :29 or :59, so there's a minute to spare before the half
  or full hour.
- **Add five**: Add 5 minutes. **Clear**: Clear timer. Both only while a
  timer runs, below its end time; the timers to start only while none runs.
- **Time's up**: the notification at the end of a timer, with the timer's
  text as subtitle and the Funk sound. It is handed to macOS when the timer
  starts, so it comes on time whatever the app is doing.
- **+5 min**: the button on time's up, starting a new 5-minute timer with
  the same text. Notifications and sound are always on: macOS mutes them
  when needed.
- **End time**: "Stops at HH:MM", the greyed-out top line of the menu while a
  timer runs.

## Build

Every build is a Release build; regenerate the project first. To build and
install:

```bash
xcodegen
xcodebuild -scheme MenubarTimer -configuration Release -derivedDataPath build
cp -R build/Build/Products/Release/MenubarTimer.app /Applications/
```

`scripts/release.sh` builds Release too, for a GitHub release.

## Code

- `Countdown` holds the one running timer as an end time, so a Mac that
  sleeps doesn't stretch it.
- `Timing.swift` has the pure functions, covered by
  `Tests/TimingTests.swift`: `nextUntil` (the until timer's end),
  `wholeSecond` and `secondsLeft` (the rounding of a timer's end and of
  the countdown), `barWidth` (how long the progress bar and the time left
  on it are) and `formatCountdown`.
- `ProgressBar.swift` draws the progress bar, time and eyes included, and the
  sleepy face (`face`, awake with eyes or asleep without), each as one
  template image: a single colour that macOS turns
  black or white with the menu bar. Keep it that way; the eyes and face were
  designed to need no colour of their own.
- `MenuBar` owns the status item and builds the menu when it opens. It is
  AppKit, not SwiftUI's `MenuBarExtra`, because the eyes swap the image frame
  by frame.
- `Eyes` runs the eyes' behaviour and moves them on the display's frames,
  only while they move. `approach` (the easing) and `following` (where the
  pointer sends them) are pure and covered by `Tests/EyesTests.swift`.
- The test target compiles the files it tests instead of launching the app:
  a launched app adds a menu bar item and removes the time's up scheduled by
  the installed app. A file with new pure functions to test goes into its
  `sources` in `project.yml`.
- `Notifier` schedules the time's up with macOS and handles its +5 min
  button.
- The texts of the 5 min break and the until timer come word for word from
  the Python version.

## Performance budgets

- **Idle**: no work between the ticks; with no timer running, the app does
  nothing until the until time changes. Checked by reading `Countdown`.
- **Eyes**: frames only while the eyes move or blink, or the menu is open;
  none while they rest. A frame redraws only when the eyes moved. Outside
  the menu the pointer is read from mouse events, only while the eyes follow
  it; an open menu takes those events, so then it is read per frame. CPU
  of the app while a timer runs stays under 1% averaged over a minute,
  checked with `top` on the app's process.
