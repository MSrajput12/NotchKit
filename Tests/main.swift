import Foundation
import CoreGraphics

var failures = 0
func check(_ ok: Bool, _ name: String) { print((ok ? "PASS " : "FAIL ") + name); if !ok { failures += 1 } }

let screen = CGRect(x: 0, y: 0, width: 1470, height: 956)
let n = NotchGeometry.notchRect(screen: screen, topInset: 32, leftAreaWidth: 640, rightAreaWidth: 640, fallbackWidth: 190, fallbackHeight: 24)
check(n.hasNotch && n.rect == CGRect(x: 640, y: 924, width: 190, height: 32), "notch rect")
let f = NotchGeometry.notchRect(screen: screen, topInset: 0, leftAreaWidth: nil, rightAreaWidth: nil, fallbackWidth: 190, fallbackHeight: 24)
check(!f.hasNotch && f.rect.midX == screen.midX, "fallback centred")
let p = NotchGeometry.panelFrame(size: CGSize(width: 680, height: 292), notch: n.rect, screen: screen)
check(p.maxY == screen.maxY && p.midX == n.rect.midX, "panel anchored to top")
check(Logic.clock(65) == "1:05" && Logic.clock(3661) == "1:01:01" && Logic.clock(-3) == "0:00", "clock format")
check(Logic.dayProgress(minuteNow: 810, startMinute: 540, endMinute: 1080) == 0.5, "day progress")
check(Logic.dayProgress(minuteNow: 100, startMinute: 600, endMinute: 600) == 0, "empty workday")
check(["rm -rf x", "sudo rm a", "ls; rm a", "echo hi > f", "git reset --hard"].allSatisfy(Logic.isDestructive), "destructive detected")
check(!Logic.isDestructive("ls -la") && !Logic.isDestructive("git status"), "safe commands")
let h = Logic.hsl(r: 1, g: 0, b: 0)
check(h.h == 0 && h.s == 100 && h.l == 50, "hsl red")

let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
let a = Store(directory: dir)
a.data.snippets.append(Snippet(title: "t", content: "c"))
a.saveNow()
check(Store(directory: dir).data.snippets.first?.content == "c", "persistence round trip")
a.saveNow()
try? Data("garbage".utf8).write(to: dir.appendingPathComponent("data.json"))
check(Store(directory: dir).data.snippets.count == 1, "recovers from backup")
exit(failures == 0 ? 0 : 1)
