import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let usageService = UsageService()
    private let activityService = ActivityService()
    private var notchController: NotchWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        usageService.start()
        activityService.start()
        notchController = NotchWindowController(usage: usageService, activity: activityService)
    }
}

let app = NSApplication.shared
var globalDelegate: AppDelegate?
MainActor.assumeIsolated {
    globalDelegate = AppDelegate()
    app.delegate = globalDelegate
}
app.run()
