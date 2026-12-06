import Foundation
import CoreGraphics

/// Pure geometry, kept free of AppKit so it can be unit tested.
enum NotchGeometry {
    static func notchRect(screen: CGRect, topInset: CGFloat, leftAreaWidth: CGFloat?, rightAreaWidth: CGFloat?,
                          fallbackWidth: CGFloat, fallbackHeight: CGFloat) -> (rect: CGRect, hasNotch: Bool) {
        if topInset > 0, let l = leftAreaWidth, let r = rightAreaWidth, screen.width - l - r > 0 {
            let w = screen.width - l - r
            return (CGRect(x: screen.minX + l, y: screen.maxY - topInset, width: w, height: topInset), true)
        }
        return (CGRect(x: screen.midX - fallbackWidth / 2, y: screen.maxY - fallbackHeight,
                       width: fallbackWidth, height: fallbackHeight), false)
    }

    /// Frame of a panel of `size`, centred on the notch and attached to the top edge, clamped to the screen.
    static func panelFrame(size: CGSize, notch: CGRect, screen: CGRect) -> CGRect {
        let w = min(size.width, screen.width)
        let x = min(max(notch.midX - w / 2, screen.minX), screen.maxX - w)
        return CGRect(x: x, y: screen.maxY - size.height, width: w, height: size.height)
    }
}
