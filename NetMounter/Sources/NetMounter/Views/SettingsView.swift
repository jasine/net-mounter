import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(\.locale) private var locale
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var launchStatusMessage: LocalizedStringKey?
    @State private var showDiagnosticInfo = false
    @AppStorage(AppLanguage.storageKey) private var language = AppLanguage.system.rawValue
    @AppStorage(DiagnosticsService.consentKey) private var diagnosticsEnabled = DiagnosticsService.defaultEnabled
    #if DEBUG
    @State private var diagnosticTestSent = false
    #endif

    var body: some View {
        ZStack {
            LiquidGlassBackground()
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Text("Settings", bundle: .module)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Text("Done", bundle: .module)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.thinMaterial, in: .capsule)
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 12)

                ScrollView {
                    VStack(spacing: 16) {
                        SettingsCard(title: "General", systemImage: "switch.2") {
                            Toggle(isOn: Binding(
                                get: { launchAtLogin },
                                set: { newValue in
                                    launchAtLogin = newValue
                                    toggleLaunchAtLogin(enabled: newValue)
                                }
                            )) {
                                Text("Launch at Login", bundle: .module)
                            }
                            .toggleStyle(.switch)

                            Toggle(isOn: Binding(
                                get: { UpdateService.shared.automaticallyUpdates },
                                set: { newValue in
                                    UpdateService.shared.setAutomaticallyUpdates(newValue)
                                }
                            )) {
                                Text("Automatically Install Updates", bundle: .module)
                            }
                            .toggleStyle(.switch)

                            HStack {
                                Text("Language", bundle: .module)
                                Spacer()
                                Picker("Language", selection: $language) {
                                    Text("System", bundle: .module)
                                        .tag(AppLanguage.system.rawValue)
                                    Text("English")
                                        .tag(AppLanguage.english.rawValue)
                                    Text("简体中文")
                                        .tag(AppLanguage.simplifiedChinese.rawValue)
                                }
                                .pickerStyle(.segmented)
                                .labelsHidden()
                                .frame(width: 244)
                                .accessibilityLabel(Text("Language", bundle: .module))
                            }

                            if let launchStatusMessage {
                                Text(launchStatusMessage, bundle: .module)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }

                        SettingsCard(title: "Diagnostics", systemImage: "waveform.path.ecg") {
                            HStack(alignment: .firstTextBaseline, spacing: 12) {
                                Button {
                                    print("diagnostic help clicked")
                                    showDiagnosticInfo = true
                                } label: {
                                    HStack(spacing: 5) {
                                        Text("Share diagnostic data", bundle: .module)
                                        Image(systemName: "questionmark.circle")
                                    }
                                    .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("About diagnostic data", bundle: .module))
                                .help(diagnosticDescription)
                                .popover(isPresented: $showDiagnosticInfo) {
                                    VStack(alignment: .leading, spacing: 12) {
                                        Text("About diagnostic data", bundle: .module)
                                            .font(.headline)
                                        diagnosticDescription
                                            .font(.callout)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .padding()
                                    .frame(width: 320)
                                    .environment(\.locale, locale)
                                }

                                Spacer()

                                Toggle(isOn: $diagnosticsEnabled) {}
                                    .labelsHidden()
                                    .toggleStyle(.switch)
                                    .accessibilityLabel(Text("Share diagnostic data", bundle: .module))
                                    .onChange(of: diagnosticsEnabled) { _, enabled in
                                        DiagnosticsService.shared.setEnabled(enabled)
                                        #if DEBUG
                                        diagnosticTestSent = false
                                        #endif
                                    }
                            }

                            #if DEBUG
                            if diagnosticsEnabled {
                                VStack(alignment: .leading, spacing: 8) {
                                    Button {
                                        DiagnosticsService.shared.sendTestEvent()
                                        diagnosticTestSent = true
                                    } label: {
                                        Text("Send diagnostic test", bundle: .module)
                                    }
                                    .buttonStyle(.borderless)

                                    if diagnosticTestSent {
                                        Text("Diagnostic test queued. Delivery depends on network availability.", bundle: .module)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                            #endif
                        }

                        SettingsCard(title: "About", systemImage: "server.rack") {
                            HStack(spacing: 14) {
                                Image(systemName: "server.rack")
                                    .font(.title2.weight(.medium))
                                    .foregroundStyle(.cyan)
                                    .frame(width: 44, height: 44)
                                    .background(.white.opacity(0.08), in: .circle)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("NetMounter")
                                        .font(.system(.title3, design: .rounded, weight: .semibold))
                                    Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "Unknown")", bundle: .module)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()
                            }

                            Text("A lightweight, menu bar based net auto mounter for macOS.")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)

                            HStack(spacing: 10) {
                                Link(destination: URL(string: "https://github.com/jasine/net-mounter")!) {
                                    Label {
                                        Text("Homepage", bundle: .module)
                                    } icon: {
                                        Image(systemName: "house")
                                    }
                                        .lineLimit(1)
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(Color.accentColor)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(.thinMaterial, in: .capsule)

                                Link(destination: URL(string: "https://github.com/jasine/net-mounter/issues")!) {
                                    Label {
                                        Text("Feedback", bundle: .module)
                                    } icon: {
                                        Image(systemName: "exclamationmark.bubble")
                                    }
                                        .lineLimit(1)
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(Color.accentColor)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(.thinMaterial, in: .capsule)

                                Spacer()
                            }
                            .font(.callout)
                            .padding(.top, 2)

                            HStack(spacing: 10) {
                                Button {
                                    UpdateService.shared.checkForUpdates()
                                } label: {
                                    Label {
                                        Text("Check for Updates…", bundle: .module)
                                    } icon: {
                                        Image(systemName: "arrow.clockwise.circle")
                                    }
                                        .lineLimit(1)
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(Color.accentColor)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(.thinMaterial, in: .capsule)

                                Spacer()

                                Button(role: .destructive) {
                                    dismiss()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                        NSApplication.shared.terminate(nil)
                                    }
                                } label: {
                                    Label {
                                        Text("Quit NetMounter", bundle: .module)
                                    } icon: {
                                        Image(systemName: "power")
                                    }
                                        .lineLimit(1)
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(.red)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(.thinMaterial, in: .capsule)
                            }
                            .font(.callout)
                            .padding(.top, 2)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 20)
                }
            }
        }
        .environment(\.locale, AppLanguage(rawValue: language)?.locale(for: locale) ?? locale)
        .frame(width: 400, height: 480)
    }

    private var diagnosticDescription: Text {
        Text("Enabled by default; you can turn this off. Sends crash reports, error codes, app/OS versions and operation timing to Sentry in the US. Passwords, usernames, server addresses, share paths and MAC addresses are excluded. Sentry processes the connection IP address; IP and inferred location are scrubbed on the server. Turning this off stops new collection and attempts to delete the local diagnostic cache. Reports already queued may still be delivered; reports already sent cannot be recalled.", bundle: .module)
    }

    private func toggleLaunchAtLogin(enabled: Bool) {
        let diagnostic = DiagnosticsService.shared.begin(.loginItem)
        let service = SMAppService.mainApp
        do {
            if enabled {
                try service.register()
                launchStatusMessage = "Launch at login enabled."
            } else {
                try service.unregister()
                launchStatusMessage = "Launch at login disabled."
            }
            diagnostic.finish()
        } catch {
            diagnostic.finish(error: error)
            launchStatusMessage = "Error: \(error.localizedDescription)"
            launchAtLogin = !enabled // revert toggle
        }
    }
}

private struct SettingsCard<Content: View>: View {
    let title: LocalizedStringKey
    let systemImage: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label {
                Text(title, bundle: .module)
            } icon: {
                Image(systemName: systemImage)
            }
                .font(.headline)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 14) {
                content
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: .rect(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(.white.opacity(0.18), lineWidth: 1)
            }
        }
    }
}
