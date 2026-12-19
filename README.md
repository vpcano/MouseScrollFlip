# MouseScrollFlip

Reverses mouse-wheel scrolling on macOS while leaving the trackpad's
natural scrolling completely untouched — in ~100 lines of Swift, no
third-party apps, no drivers.

## How it works

macOS has one global "natural scrolling" setting shared by trackpad and
mice. This tool sidesteps that by installing a low-level `CGEvent.tapCreate`
event tap that watches only `kCGEventScrollWheel`:

- **Discrete** scroll events (`kCGScrollWheelEventIsContinuous == 0`)
  come from real mouse wheels → deltas are multiplied by `-1` (both axes:
  line deltas as integers, point/fixed-point deltas as doubles).
- **Continuous** scroll events come from trackpad / Magic Mouse gestures →
  passed through unmodified, so two-finger swipes (Safari back/forward,
  etc.) keep working natively.

Keep macOS' own "natural scrolling" setting **ON** so the trackpad stays
the way you like it; this tool independently flips only the mouse.

### The one detail that matters

The tap is created at **`.cgAnnotatedSessionEventTap`**, not the usual
`.cgSessionEventTap`. This was verified empirically on macOS 26 (and
mirrors how Mos — github.com/Caldis/Mos — implements its reverse
feature):

- At the plain **session** tap, the tap's *return value* is honored
  (deleting an event stops scrolling), but scroll-delta edits do not
  survive: the system re-derives the deltas after the tap, so flipping
  them there has **no effect** (scaling magnitudes partially leaks
  through, negation doesn't at all).
- The **annotated session** tap sits after that post-processing, so the
  flipped deltas are exactly what applications receive.

## Build

```sh
swiftc -O -o MouseScrollFlip main.swift
```

## Run

```sh
./MouseScrollFlip
```

The binary needs **Accessibility** permission. If the tap can't be
created, open System Settings → Privacy & Security → Accessibility,
add `MouseScrollFlip` (or the terminal you launch it from), and re-run.

## Diagnostic modes (for debugging the pipeline)

```sh
./MouseScrollFlip --debug    # log every scroll event the tap sees
./MouseScrollFlip --block    # swallow discrete wheel events entirely
./MouseScrollFlip --triple   # multiply mouse deltas by 3
```

If the mouse ever "stops working" while the tool runs, first check with
`--debug` that events are still arriving — an overloaded tap can be
disabled by the system after a timeout (Mos auto-restarts its tap when
that happens; this tiny version just logs and you re-run it).

## Run at login (optional)

Replace `/path/to/MouseScrollFlip` to the absolute path to the binary and save as `~/Library/LaunchAgents/com.local.mousescrollflip.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.local.mousescrollflip</string>
  <key>ProgramArguments</key>
  <array>
    <string>/path/to/MouseScrollFlip</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
</dict>
</plist>
```

Then:

```sh
launchctl load ~/Library/LaunchAgents/com.local.mousescrollflip.plist
```
