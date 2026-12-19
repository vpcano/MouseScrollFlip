// MouseScrollFlip — reverse mouse-wheel scrolling, leave the trackpad alone.
//
// Uses a CGEvent tap to intercept scroll wheel events and multiply the
// deltas by -1. Trackpad (and Magic Mouse) two-finger gestures are sent as
// *continuous* scroll events (kCGScrollWheelEventIsContinuous == 1), while
// real mouse wheels emit discrete, line-based events — so we only flip the
// discrete ones and pass continuous gestures through untouched.
//
// IMPORTANT: the tap must be created at .cgAnnotatedSessionEventTap, NOT
// .cgSessionEventTap. Scroll deltas mutated at the plain session tap are
// re-derived by the system after the tap (direction edits silently vanish),
// while the annotated session tap sits after that post-processing, so the
// flipped deltas are what applications actually receive. (This mirrors how
// Mos — github.com/Caldis/Mos — implements its own reverse feature.)
//
// Build:  swiftc -O -o MouseScrollFlip main.swift
// Run:    ./MouseScrollFlip   (must be granted Accessibility permission)
//
// Diagnostic modes:
//   --debug   log every scroll event seen by the tap
//   --block   swallow discrete (mouse) scroll events entirely
//   --triple  multiply discrete deltas by 3 (pipeline sanity check)

import CoreGraphics
import Foundation

let debug = CommandLine.arguments.contains("--debug")
let block = CommandLine.arguments.contains("--block")
let triple = CommandLine.arguments.contains("--triple")

let scrollMask = CGEventMask(1 << CGEventType.scrollWheel.rawValue)

let callback: CGEventTapCallBack = { _, type, event, _ in
    if type == .scrollWheel {
        if debug {
            let cont = event.getIntegerValueField(.scrollWheelEventIsContinuous)
            let d1 = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
            let d2 = event.getIntegerValueField(.scrollWheelEventDeltaAxis2)
            let p1 = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis1)
            let p2 = event.getIntegerValueField(.scrollWheelEventPointDeltaAxis2)
            let r1 = event.getIntegerValueField(.scrollWheelEventRawDeltaAxis1)
            let a1 = event.getIntegerValueField(.scrollWheelEventAcceleratedDeltaAxis1)
            let ph = event.getIntegerValueField(.scrollWheelEventScrollPhase)
            let mp = event.getIntegerValueField(.scrollWheelEventMomentumPhase)
            let cnt = event.getIntegerValueField(.scrollWheelEventScrollCount)
            print("scroll: cont=\(cont) d1=\(d1) d2=\(d2) pt1=\(p1) pt2=\(p2) raw1=\(r1) acc1=\(a1) phase=\(ph) mom=\(mp) count=\(cnt)")
            fflush(stdout)
        }
        // 1 = continuous (trackpad / gesture) -> ignore, keep native behaviour.
        if event.getIntegerValueField(.scrollWheelEventIsContinuous) == 0 {
            if block {
                // Diagnostic mode: swallow discrete wheel events entirely.
                return nil
            }
            // Discrete mouse-wheel event: flip the deltas in place, exactly
            // like Mos does — line deltas as integers, point / fixed-point
            // deltas as doubles, on both wheel axes.
            let d1 = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
            let d2 = event.getIntegerValueField(.scrollWheelEventDeltaAxis2)
            let p1 = event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1)
            let p2 = event.getDoubleValueField(.scrollWheelEventPointDeltaAxis2)
            let f1 = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1)
            let f2 = event.getDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2)
            event.setIntegerValueField(.scrollWheelEventDeltaAxis1,
                                       value: triple ? 3 * d1 : -d1)
            event.setIntegerValueField(.scrollWheelEventDeltaAxis2,
                                       value: triple ? 3 * d2 : -d2)
            event.setDoubleValueField(.scrollWheelEventPointDeltaAxis1,
                                      value: triple ? 3 * p1 : -p1)
            event.setDoubleValueField(.scrollWheelEventPointDeltaAxis2,
                                      value: triple ? 3 * p2 : -p2)
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis1,
                                      value: triple ? 3 * f1 : -f1)
            event.setDoubleValueField(.scrollWheelEventFixedPtDeltaAxis2,
                                      value: triple ? 3 * f2 : -f2)
        }
    }
    return Unmanaged.passUnretained(event)
}

guard let tap = CGEvent.tapCreate(tap: .cgAnnotatedSessionEventTap,
                                 place: .headInsertEventTap,
                                 options: .defaultTap,
                                 eventsOfInterest: scrollMask,
                                 callback: callback,
                                 userInfo: nil) else {
    FileHandle.standardError.write(
        "Error: could not create event tap.\n".data(using: .utf8)!)
    FileHandle.standardError.write(
        "Grant this binary Accessibility access in\n".data(using: .utf8)!)
    FileHandle.standardError.write(
        "System Settings > Privacy & Security > Accessibility, then re-run.\n"
            .data(using: .utf8)!)
    exit(1)
}

let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
CGEvent.tapEnable(tap: tap, enable: true)

print("MouseScrollFlip running — mouse wheel is reversed, trackpad untouched.")
print("Press Ctrl-C to quit.")
fflush(stdout)

CFRunLoopRun()
