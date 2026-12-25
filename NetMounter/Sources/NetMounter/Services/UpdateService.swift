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

    private static let consentKey = "HasAnsweredAutomaticUpdateChecksPrompt"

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

    /// The user-facing automatic update preference. Sparkle persists this value
    /// itself; it is only available after the updater has been created.
    var automaticallyChecksForUpdates: Bool {
        controller?.updater.automaticallyChecksForUpdates ?? true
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

        if UserDefaults.standard.bool(forKey: Self.consentKey) {
            controller?.startUpdater()
        } else {
            Task { @MainActor [weak self] in
                self?.requestUpdateConsent()
            }
        }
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

    func setAutomaticallyChecksForUpdates(_ enabled: Bool) {
        UserDefaults.standard.set(true, forKey: Self.consentKey)
        if let controller {
            controller.updater.automaticallyChecksForUpdates = enabled
        }
    }

    private func requestUpdateConsent() {
        guard let controller else { return }
        let alert = NSAlert()
        alert.messageText = String(
            localized: "Automatically check for updates?",
            bundle: .module
        )
        alert.informativeText = String(
            localized: "NetMounter can check for updates automatically. You can change this in Settings.",
            bundle: .module
        )
        alert.alertStyle = .informational
        alert.addButton(withTitle: String(localized: "Enable", bundle: .module))
        alert.addButton(withTitle: String(localized: "Not Now", bundle: .module))

        let enabled = alert.runModal() == .alertFirstButtonReturn
        controller.updater.automaticallyChecksForUpdates = enabled
        UserDefaults.standard.set(true, forKey: Self.consentKey)
        controller.startUpdater()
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
