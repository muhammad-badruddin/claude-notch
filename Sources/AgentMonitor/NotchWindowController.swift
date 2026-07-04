import AppKit
import SwiftUI

/// Draws a small always-visible bar flanking the physical notch, and grows
/// downward into a detail panel on hover. DynamicNotchKit only offers transient
/// popovers (no persistent compact state), so this is hand-rolled on NSPanel.
@MainActor
final class NotchWindowController: NSObject {
    private var panel: NSPanel!
    private var hostingView: NSHostingView<NotchRootView>!
    private var isExpanded = false
    private var hoverTimer: Timer?

    private let usage: UsageService
    private let activity: ActivityService

    private let screen: NSScreen
    private let compactHeight: CGFloat
    private let expandedHeight: CGFloat = 270
    private let notchWidth: CGFloat
    private let sideMargin: CGFloat = 110

    init(usage: UsageService, activity: ActivityService) {
        self.usage = usage
        self.activity = activity

        // NSScreen.main tracks keyboard focus, not the built-in display — this
        // panel never becomes key, so explicitly find the screen with a notch.
        let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main ?? NSScreen.screens[0]
        self.screen = screen
        let insets = screen.safeAreaInsets
        self.compactHeight = max(insets.top, 30)

        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            self.notchWidth = right.minX - left.maxX
        } else {
            self.notchWidth = 0
        }

        super.init()
        setupPanel()
    }

    private func setupPanel() {
        let width = notchWidth + sideMargin * 2
        let frame = NSRect(
            x: screen.frame.midX - width / 2,
            y: screen.frame.maxY - compactHeight,
            width: width,
            height: compactHeight
        )

        panel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.hasShadow = false

        let root = NotchRootView(isExpanded: false, notchWidth: notchWidth, compactHeight: compactHeight, usage: usage, activity: activity)
        hostingView = NSHostingView(rootView: root)
        hostingView.frame = NSRect(x: 0, y: 0, width: width, height: compactHeight)
        hostingView.autoresizingMask = [.width, .height]
        panel.contentView = hostingView

        panel.orderFrontRegardless()

        // NSTrackingArea is unreliable on borderless non-activating panels that
        // never become key; poll cursor position instead (cheap, always correct).
        hoverTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkHover() }
        }
    }

    private func checkHover() {
        setExpanded(panel.frame.contains(NSEvent.mouseLocation))
    }

    private func setExpanded(_ expanded: Bool) {
        guard expanded != isExpanded else { return }
        isExpanded = expanded

        let width = notchWidth + sideMargin * 2
        let height = expanded ? expandedHeight : compactHeight
        let newFrame = NSRect(
            x: screen.frame.midX - width / 2,
            y: screen.frame.maxY - height,
            width: width,
            height: height
        )

        hostingView.rootView = NotchRootView(isExpanded: expanded, notchWidth: notchWidth, compactHeight: compactHeight, usage: usage, activity: activity)

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(newFrame, display: true)
        }
    }
}
