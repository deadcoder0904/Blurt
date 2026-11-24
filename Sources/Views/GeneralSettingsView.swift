import AppKit
import Defaults
import KeyboardShortcuts
import LaunchAtLogin
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

// MARK: - 1. General Tab (Startup & Menu Bar + Permissions)

struct GeneralSettingsView: View {
    enum GeneralSubTab: String, CaseIterable, Identifiable {
        case basic = "Basic"
        case permissions = "Permissions"

        var id: String { rawValue }
    }

    @Default(.enabled) var enabled

    @State var selectedSubTab: GeneralSubTab = .basic
    @State var launchAtLoginEnabled: Bool = LaunchAtLogin.isEnabled
    @State var hasInputMonitoring: Bool = SystemPermissions.hasInputMonitoring
    @State var hasAccessibility: Bool = SystemPermissions.hasAccessibility
    @State var isTapActive: Bool = ExpansionController.shared.isTapInstalled

    var pendingPermissionsCount: Int {
        (!hasInputMonitoring ? 1 : 0) + (!hasAccessibility ? 1 : 0)
    }

    var modeSelectionPicker: some View {
        DGSegmentedControl(
            items: GeneralSubTab.allCases,
            selection: $selectedSubTab,
            title: { tab in
                switch tab {
                case .basic:
                    return "Basic"
                case .permissions:
                    return pendingPermissionsCount > 0 ? "Permissions (\(pendingPermissionsCount))" : "Permissions"
                }
            },
            expandToFill: false
        )
    }

    var body: some View {
        Form {
            switch selectedSubTab {
            case .basic:
                basicSections
            case .permissions:
                permissionsSections
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .listRowBackground(Palette.cardFill)
        .background(Palette.contentFill)
        .tint(Palette.brand)
        .frame(width: 640, height: 420)
        .onAppear { refreshStatus() }
        .onChange(of: selectedSubTab) { _, _ in refreshStatus() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshStatus()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            refreshStatus()
        }
        .onChange(of: enabled) { _, _ in ExpansionController.shared.refreshConfig() }
    }

    @ViewBuilder
    private var basicSections: some View {
        Section {
            Toggle(isOn: $enabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Expand snippets while typing")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text("Automatically replace triggers with saved snippets in any application.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            Toggle(isOn: $launchAtLoginEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Launch at login")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text("Automatically start Blurt in your menu bar when you log in to your Mac.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }
            .onChange(of: launchAtLoginEnabled) { _, newValue in
                LaunchAtLogin.isEnabled = newValue
                launchAtLoginEnabled = LaunchAtLogin.isEnabled
            }

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Open Snippets")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text("Global shortcut. Works while another app is in front. Default is Control-Option-S.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                KeyboardShortcuts.Recorder(for: .showSnippets) { newShortcut in
                    if let newShortcut, newShortcut == KeyboardShortcuts.getShortcut(for: .toggleBlurt) {
                        KeyboardShortcuts.reset(.toggleBlurt)
                    }
                }
            }

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Turn Blurt On / Off")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text("Global shortcut to pause or resume text expansion. Default is Control-Option-B.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                KeyboardShortcuts.Recorder(for: .toggleBlurt) { newShortcut in
                    if let newShortcut, newShortcut == KeyboardShortcuts.getShortcut(for: .showSnippets) {
                        KeyboardShortcuts.reset(.showSnippets)
                    }
                }
            }
        } header: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Startup & Menu Bar")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("Control how Blurt launches and appears in your macOS menu bar.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .textCase(nil)
                Spacer()
                modeSelectionPicker
            }
        }
    }

    func refreshStatus() {
        launchAtLoginEnabled = LaunchAtLogin.isEnabled
        hasInputMonitoring = SystemPermissions.hasInputMonitoring
        hasAccessibility = SystemPermissions.hasAccessibility
        if hasInputMonitoring && !ExpansionController.shared.isTapInstalled {
            ExpansionController.shared.start()
        }
        isTapActive = ExpansionController.shared.isTapInstalled
    }
}

// MARK: - 2. Advanced Tab (Trigger & Expansion + Suggestions & Character Limit)

struct AdvancedSettingsView: View {
    enum ExpansionKeyOption: Int, CaseIterable, Identifiable {
        case tab = 48
        case returnKey = 36
        case space = 49

        var id: Int { rawValue }

        var label: String {
            switch self {
            case .tab: return "Tab"
            case .returnKey: return "Return"
            case .space: return "Space"
            }
        }
    }

    struct PrefixPreset: Identifiable {
        let prefix: String
        let name: String
        var id: String { prefix }
    }

    static let prefixPresets: [PrefixPreset] = [
        PrefixPreset(prefix: "!", name: "Bang"),
        PrefixPreset(prefix: ":", name: "Colon"),
        PrefixPreset(prefix: "/", name: "Slash")
    ]

    @Default(.enabled) var enabled
    @Default(.triggerPrefix) var triggerPrefix
    @Default(.expansionKeyCode) var expansionKeyCode
    @Default(.suggestionsEnabled) var suggestionsEnabled
    @Default(.suggestionLimit) var suggestionLimit
    @Default(.characterLimit) var characterLimit

    @State var isEditingCustomPrefix: Bool = false
    @State var customPrefixText: String = ""

    var isCustomPrefixActive: Bool {
        isEditingCustomPrefix || !Self.prefixPresets.contains(where: { $0.prefix == triggerPrefix })
    }

    var expansionKeyBinding: Binding<ExpansionKeyOption> {
        Binding(
            get: { ExpansionKeyOption(rawValue: expansionKeyCode) ?? .tab },
            set: { expansionKeyCode = $0.rawValue }
        )
    }

    var body: some View {
        Form {
            Section {
                triggerPrefixCard

                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Expansion key")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.primary)
                        Text("Press this key after typing a trigger to insert the highlighted snippet.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    DGSegmentedControl(
                        items: ExpansionKeyOption.allCases,
                        selection: expansionKeyBinding,
                        title: { $0.label },
                        expandToFill: false
                    )
                }
            } header: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trigger & Expansion")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("Choose the prefix that starts a trigger and the key that expands it into text.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .textCase(nil)
            }

            Section {
                Toggle(isOn: $suggestionsEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Show suggestion menu while typing")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.primary)
                        Text("Pop up a list of matching snippets beside your cursor after typing the prefix.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }

                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Suggestions shown")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.primary)
                        Text("Maximum number of matching snippets visible at once (1–20).")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    TextField("", value: $suggestionLimit, format: .number)
                        .labelsHidden()
                        .multilineTextAlignment(.center)
                        .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                        .dgTextFieldBox()
                        .frame(width: 84)
                    Stepper("", value: $suggestionLimit, in: 1...20)
                        .labelsHidden()
                }
                .disabled(!suggestionsEnabled)

                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Snippet character limit")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.primary)
                        Text("Maximum length allowed when saving a new or edited snippet.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    TextField("", value: $characterLimit, format: .number)
                        .labelsHidden()
                        .multilineTextAlignment(.center)
                        .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                        .dgTextFieldBox()
                        .frame(width: 84)
                    Stepper("", value: $characterLimit, in: 100...200_000, step: 500)
                        .labelsHidden()
                }
            } header: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Suggestions & Character Limit")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("Fine-tune the live suggestion popup and maximum snippet length.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .textCase(nil)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .listRowBackground(Palette.cardFill)
        .background(Palette.contentFill)
        .tint(Palette.brand)
        .frame(width: 640, height: 500)
        .onAppear {
            customPrefixText = triggerPrefix
        }
        .onChange(of: expansionKeyCode) { _, _ in ExpansionController.shared.refreshConfig() }
        .onChange(of: triggerPrefix) { _, newValue in
            if newValue.count > 8 {
                triggerPrefix = String(newValue.prefix(8))
            }
            ExpansionController.shared.refreshConfig()
        }
        .onChange(of: suggestionsEnabled) { _, _ in ExpansionController.shared.refreshConfig() }
        .onChange(of: suggestionLimit) { _, newValue in
            let clamped = min(max(newValue, 1), 20)
            if clamped != newValue {
                suggestionLimit = clamped
            }
            ExpansionController.shared.refreshConfig()
        }
        .onChange(of: characterLimit) { _, newValue in
            let clamped = min(max(newValue, 100), 200_000)
            if clamped != newValue {
                characterLimit = clamped
            }
            ExpansionController.shared.refreshConfig()
        }
    }
}
