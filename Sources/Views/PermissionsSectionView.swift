import AppKit
import Defaults
import KeyboardShortcuts
import LaunchAtLogin
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Trigger Prefix Card (Advanced Tab)

extension AdvancedSettingsView {
    @ViewBuilder
    var triggerPrefixCard: some View {
        let activePrefix = triggerPrefix.isEmpty ? "/" : triggerPrefix
        let keyLabel = ExpansionKeyOption(rawValue: expansionKeyCode)?.label ?? "Tab"

        VStack(alignment: .leading, spacing: 12) {
            if !enabled {
                HStack(spacing: 8) {
                    Image(systemName: "pause.circle.fill")
                        .foregroundStyle(Palette.reward)
                    Text("Blurt expansion is currently paused.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary)
                    Spacer()
                    Button("Turn Blurt On") {
                        enabled = true
                        ExpansionController.shared.refreshConfig()
                    }
                    .buttonStyle(DGProminentButtonStyle())
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Palette.reward.opacity(0.12)))
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Palette.reward.opacity(0.35), lineWidth: 0.75))
            }

            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trigger prefix")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("Type this before any snippet name to trigger it.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text("\(activePrefix)eng  ·  press \(keyLabel)")
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 28)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Palette.insetFill))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Palette.strokeStrong, lineWidth: 0.75))
            }

            HStack(spacing: 6) {
                ForEach(Self.prefixPresets) { preset in
                    let isSelected = (!isEditingCustomPrefix && triggerPrefix == preset.prefix)
                    Button {
                        withAnimation(.easeInOut(duration: 0.14)) {
                            isEditingCustomPrefix = false
                            triggerPrefix = preset.prefix
                            customPrefixText = preset.prefix
                        }
                    } label: {
                        VStack(spacing: 2) {
                            Text(preset.prefix)
                                .font(.system(size: 13, weight: isSelected ? .bold : .semibold).monospaced())
                                .foregroundStyle(isSelected ? Color.white : Palette.ink)
                                .lineLimit(1)
                            Text(preset.name)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(isSelected ? Color.white.opacity(0.84) : Palette.secondaryInk)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(isSelected ? Palette.brand : Palette.inputFill))
                        .overlay(
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(isSelected ? Color.white.opacity(0.16) : Palette.stroke, lineWidth: 0.75)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                let hasCustomNonPreset = !Self.prefixPresets.contains(where: { $0.prefix == triggerPrefix })
                Button {
                    withAnimation(.easeInOut(duration: 0.14)) {
                        isEditingCustomPrefix = true
                        customPrefixText = triggerPrefix
                    }
                } label: {
                    VStack(spacing: 2) {
                        HStack(spacing: 3) {
                            Image(systemName: isCustomPrefixActive && hasCustomNonPreset ? "checkmark" : "plus")
                                .font(.system(size: 10, weight: .bold))
                            Text(isCustomPrefixActive && hasCustomNonPreset ? triggerPrefix : "Custom")
                                .font(.system(size: 12.5, weight: isCustomPrefixActive ? .bold : .semibold))
                                .lineLimit(1)
                        }
                        .foregroundStyle(isCustomPrefixActive ? Color.white : Palette.ink)

                        Text("1–8 chars")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(isCustomPrefixActive ? Color.white.opacity(0.84) : Palette.secondaryInk)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .fixedSize(horizontal: true, vertical: false)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(isCustomPrefixActive ? Palette.brand : Palette.inputFill))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .strokeBorder(isCustomPrefixActive ? Color.white.opacity(0.16) : Palette.stroke, lineWidth: 0.75)
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
            }

            if isCustomPrefixActive {
                HStack(spacing: 8) {
                    Text("Custom prefix:")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)

                    TextField("", text: $customPrefixText)
                        .labelsHidden()
                        .multilineTextAlignment(.center)
                        .dgTextFieldBox()
                        .frame(width: 84)
                        .onSubmit { applyCustomPrefix() }
                        .onChange(of: customPrefixText) { _, newValue in
                            let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !trimmed.isEmpty {
                                let clamped = String(trimmed.prefix(8))
                                if triggerPrefix != clamped {
                                    triggerPrefix = clamped
                                }
                            }
                        }

                    Text("Example: \((customPrefixText.isEmpty ? "/" : String(customPrefixText.prefix(8))))eng → Translate to English")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)

                    Spacer()

                    Button("Apply") { applyCustomPrefix() }
                        .buttonStyle(DGProminentButtonStyle())
                }
                .padding(.top, 2)
            }
        }
        .padding(.vertical, 4)
    }

    private func applyCustomPrefix() {
        let trimmed = customPrefixText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let prefix = String(trimmed.prefix(8))
        triggerPrefix = prefix
        customPrefixText = prefix
        if Self.prefixPresets.contains(where: { $0.prefix == prefix }) {
            isEditingCustomPrefix = false
        }
    }
}

// MARK: - Permissions Sub-Tab (General Tab)

extension GeneralSettingsView {
    @ViewBuilder
    var permissionsSections: some View {
        Section {
            HStack(spacing: 10) {
                IconTile(
                    systemImage: "keyboard.badge.eye",
                    tone: hasInputMonitoring ? Palette.brand : Palette.reward,
                    size: 28
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("Input Monitoring")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(
                        hasInputMonitoring
                            ? "Authorized to detect your trigger prefix while you type in any app."
                            : "Required in System Settings → Privacy & Security → Input Monitoring to watch for triggers."
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if hasInputMonitoring {
                    readyStatusPill
                } else {
                    Button("Grant Access…") {
                        SystemPermissions.requestInputMonitoring()
                        refreshStatus()
                    }
                    .buttonStyle(DGProminentButtonStyle())
                    .fixedSize()
                }
            }
            .padding(.vertical, 3)

            HStack(spacing: 10) {
                IconTile(
                    systemImage: "accessibility",
                    tone: hasAccessibility ? Palette.brand : Palette.reward,
                    size: 28
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("Accessibility Access")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(
                        hasAccessibility
                            ? "Authorized to locate the text cursor and insert expanded snippets."
                            : "Required in System Settings → Privacy & Security → Accessibility to insert snippets."
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if hasAccessibility {
                    readyStatusPill
                } else {
                    Button("Grant Access…") {
                        SystemPermissions.resetAndPromptAccessibility()
                        refreshStatus()
                    }
                    .buttonStyle(DGProminentButtonStyle())
                    .fixedSize()
                }
            }
            .padding(.vertical, 3)
        } header: {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("System Permissions")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("macOS privacy permissions used by Blurt to detect triggers and expand snippets.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .textCase(nil)
                Spacer()
                modeSelectionPicker
            }
        }

        Section {
            HStack(spacing: 10) {
                IconTile(
                    systemImage: "bolt.horizontal.circle",
                    tone: isTapActive ? Palette.focus : Palette.reward,
                    size: 28
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("Keystroke Expansion Engine")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(
                        isTapActive
                            ? "Session event tap is connected and watching for your trigger prefix."
                            : "Waiting for Input Monitoring permission to connect the keystroke event tap."
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if isTapActive {
                    TonePill(
                        text: "Active",
                        systemImage: "checkmark.circle.fill",
                        tone: Palette.focus,
                        font: .system(size: 11.5, weight: .semibold)
                    )
                    .fixedSize()
                } else {
                    Button("Reconnect") {
                        ExpansionController.shared.start()
                        refreshStatus()
                    }
                    .buttonStyle(DGProminentButtonStyle())
                    .fixedSize()
                }
            }
            .padding(.vertical, 3)

            HStack(spacing: 10) {
                IconTile(
                    systemImage: "lock.shield",
                    tone: Palette.focus,
                    size: 28
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("100% Local On-Device Privacy")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.primary)
                    Text("Keystrokes are matched in-memory only while a prefix is open and are never saved or sent anywhere.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                TonePill(
                    text: "Private",
                    systemImage: "checkmark.shield.fill",
                    tone: Palette.focus,
                    font: .system(size: 11.5, weight: .semibold)
                )
                .fixedSize()
            }
            .padding(.vertical, 3)
        } header: {
            VStack(alignment: .leading, spacing: 2) {
                Text("Engine & Privacy Status")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                Text("All snippet expansion runs locally on your Mac with zero network activity.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .textCase(nil)
        }
    }

    private var readyStatusPill: some View {
        TonePill(
            text: "Ready",
            systemImage: "checkmark.circle.fill",
            tone: Palette.brand,
            font: .system(size: 11.5, weight: .semibold)
        )
        .fixedSize()
    }
}

// MARK: - 4. Backup & Reset Tab

struct BackupSettingsView: View {
    @State private var transferStatusMessage: String?
    @State private var confirmResetSnippets = false
    @State private var confirmResetSettings = false
    @State private var notice: String?

    var body: some View {
        Form {
            Section {
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Portable Snippet Library")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.primary)
                        Text("Import or export your saved snippets as a portable JSON file.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        if let message = transferStatusMessage, !message.isEmpty {
                            Text(message)
                                .font(.caption)
                                .foregroundStyle(Palette.focus)
                        }
                    }
                    Spacer()
                    Button(action: importSnippets) {
                        Label("Import…", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(DGSecondaryButtonStyle())

                    Button(action: exportSnippets) {
                        Label("Export…", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(DGSecondaryButtonStyle())
                }

                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Built-in starter snippets")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.primary)
                        Text("Replace your saved snippets with the 28 bundled starter snippets.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Reset Snippets…", role: .destructive) {
                        confirmResetSnippets = true
                    }
                    .buttonStyle(DGSecondaryButtonStyle())
                }

                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Restore default preferences")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.primary)
                        Text("Restore prefix, expansion key, limits, and shortcuts. Snippets stay untouched.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Reset Settings…", role: .destructive) {
                        confirmResetSettings = true
                    }
                    .buttonStyle(DGSecondaryButtonStyle())
                }
            } header: {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Backup & Reset")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("Back up your snippets to JSON or restore Blurt to its factory defaults.")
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
        .frame(width: 640, height: 320)
        .alert("Reset snippets?", isPresented: $confirmResetSnippets) {
            Button("Reset", role: .destructive) {
                SnippetStore.shared.resetToBundled()
                transferStatusMessage = "Restored built-in starter snippets."
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This replaces every saved snippet with the built-in set.")
        }
        .alert("Reset settings?", isPresented: $confirmResetSettings) {
            Button("Reset", role: .destructive) { resetSettings() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This restores every preference. Snippets stay as they are.")
        }
        .alert("Blurt", isPresented: Binding(
            get: { notice != nil },
            set: { if !$0 { notice = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(notice ?? "")
        }
    }

    private func resetSettings() {
        Defaults[.enabled] = true
        Defaults[.triggerPrefix] = BlurtDefaults.triggerPrefix
        Defaults[.expansionKeyCode] = BlurtDefaults.expansionKeyCode
        Defaults[.suggestionsEnabled] = true
        Defaults[.suggestionLimit] = BlurtDefaults.suggestionLimit
        Defaults[.characterLimit] = BlurtDefaults.characterLimit
        LaunchAtLogin.isEnabled = false
        KeyboardShortcuts.reset(.showSnippets)
        KeyboardShortcuts.reset(.toggleBlurt)
        ExpansionController.shared.refreshConfig()
        transferStatusMessage = "Restored default settings."
    }

    private func importSnippets() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                let data = try Data(contentsOf: url)
                let count = try SnippetStore.shared.importData(data)
                transferStatusMessage = "Imported \(count) snippets."
            } catch {
                notice = "That file could not be read as snippets."
            }
        }
    }

    private func exportSnippets() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Blurt.snippets.json"
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                let data = try SnippetStore.shared.exportData()
                try data.write(to: url)
                transferStatusMessage = "Exported \(SnippetStore.shared.snippets.count) snippets."
            } catch {
                notice = "Blurt could not export snippets."
            }
        }
    }
}
