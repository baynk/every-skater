// Does a program started from this shell see the screen? (opens no window)   swift tools/check/screen.swift
// "session: nil" or no screens: nobody is logged in there (tools/play.py then draws without a window).

import AppKit
import CoreGraphics
print("session:", CGSessionCopyCurrentDictionary() as Any)
print("screens:", NSScreen.screens.map { "\($0.frame) scale \($0.backingScaleFactor)" })
var n: UInt32 = 0
CGGetActiveDisplayList(0, nil, &n)
print("active displays:", n)
