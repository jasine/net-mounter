import Foundation
import AppKit
import Sparkle

/// Thin wrapper around Sparkle's `SPUStandardUpdaterController`.
///
/// Sparkle is wired in but only activates when the bundle ships a non-empty
/// `SUFeedURL`. Until the first signed release is published, the controller
/// stays uninitialised and the "Check for Updates" UI shows a friendly notice
/// instead of a Sparkle error dialog.
@MainActor
final class UpdateService {
    static let shared = UpdateService()

    private static let automaticallyUpdatesKey = "AutomaticallyInstallUpdates"

    private var controller: SPUStandardUpdaterController?

    private init() {}

    /// True when `Info.plist` ships a usable `SUFeedURL`. Drives whether the
    /// "Check for Updates" entry actually invokes Sparkle or just shows an
    /// explanatory alert.
    var isConfigured: Bool {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String,
              !raw.isEmpty,
              URL(string: raw) != nil else { return false }
        return true
    }

    /// A single user-facing preference: automatically find, download, and
    /// install updates. Defaults to enabled.
    var automaticallyUpdates: Bool {
        if UserDefaults.standard.object(forKey: Self.automaticallyUpdatesKey) == nil {
            return true
        }
        return UserDefaults.standard.bool(forKey: Self.automaticallyUpdatesKey)
    }

    /// Start Sparkle's background updater. No-op when the feed URL is missing
    /// or invalid so development builds and pre-release builds stay quiet.
    func start() {
        guard controller == nil else { return }
        guard isConfigured else {
            NSLog("[UpdateService] SUFeedURL not configured; Sparkle disabled.")
            return
        }
        controller = SPUStandardUpdaterController(
            startingUpdater: false,
            updaterDelegate: nil,
            userDriverDelegate: nil
        )

        let enabled = automaticallyUpdates
        controller?.updater.automaticallyChecksForUpdates = enabled
        controller?.updater.automaticallyDownloadsUpdates = enabled
        controller?.startUpdater()
    }

    /// Entry point for the "Check for Updates…" UI. When the feed isn't
    /// configured, falls back to a localised notice instead of presenting a
    /// raw Sparkle error dialog.
    func checkForUpdates() {
        guard let controller else {
            presentUnconfiguredNotice()
            return
        }
        controller.checkForUpdates(nil)
    }

    func setAutomaticallyUpdates(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: Self.automaticallyUpdatesKey)
        if let controller {
            controller.updater.automaticallyChecksForUpdates = enabled
            controller.updater.automaticallyDownloadsUpdates = enabled
        }
    }

    private func presentUnconfiguredNotice() {
        let alert = NSAlert()
        alert.messageText = "Updates Not Configured"
        alert.informativeText = """
            Automatic update checks will be available once the next signed \
            release is published. In the meantime, please check the project \
            website for new versions.
            """
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
