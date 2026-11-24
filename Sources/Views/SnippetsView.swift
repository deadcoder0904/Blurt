import Defaults
import SwiftUI

struct SnippetsView: View {
    @Environment(SnippetStore.self) private var store
    @Default(.triggerPrefix) private var triggerPrefix
    @State private var selection: UUID?
    @State private var search = ""
    @State private var draftTrigger = ""
    @State private var draftBody = ""
    @State private var isNew = false
    @State private var errorMessage: String?
    @State private var pendingDelete = false

    private var activePrefix: String {
        triggerPrefix.isEmpty ? "/" : triggerPrefix
    }

    private var filtered: [Snippet] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return store.snippets }
        let strippedQuery: String = {
            if !activePrefix.isEmpty && query.hasPrefix(activePrefix) {
                return String(query.dropFirst(activePrefix.count))
            }
            return query
        }()
        return store.snippets.filter {
            $0.trigger.localizedCaseInsensitiveContains(query)
                || (!strippedQuery.isEmpty && $0.trigger.localizedCaseInsensitiveContains(strippedQuery))
                || (activePrefix + $0.trigger).localizedCaseInsensitiveContains(query)
                || $0.body.localizedCaseInsensitiveContains(query)
        }
    }

    private var existingBody: String? {
        guard let selection else { return nil }
        return store.snippets.first { $0.id == selection }?.body
    }

    private var limit: Int { DefaultsCharacterLimit.current }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 260)
                .background(Palette.cardFill)

            Rectangle()
                .fill(Palette.stroke)
                .frame(width: 1)

            Group {
                if selection != nil || isNew {
                    editor
                } else {
                    emptyState
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.contentFill)
        }
        .tint(Palette.brand)
        .onChange(of: selection) { _, newValue in
            if newValue != nil {
                isNew = false
            }
            load(newValue)
        }
        .alert("Delete snippet?", isPresented: $pendingDelete) {
            Button("Delete", role: .destructive, action: deleteSelected)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the selected snippet.")
        }
        .alert("Can't save snippet", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private var sidebar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(Palette.secondaryInk)
                    TextField("Triggers and text", text: $search)
                        .foregroundStyle(Palette.ink)
                    if !search.isEmpty {
                        Button {
                            search = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11.5))
                                .foregroundStyle(Palette.secondaryInk)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .dgTextFieldBox(height: 28)

                sidebarIconButton(systemName: "plus", help: "New Snippet", disabled: false, action: beginNew)
                sidebarIconButton(systemName: "minus", help: "Delete Snippet", disabled: selection == nil) {
                    pendingDelete = true
                }
            }
            .padding(10)

            Rectangle()
                .fill(Palette.stroke)
                .frame(height: 1)

            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(filtered) { snippet in
                        snippetRow(for: snippet)
                    }
                }
                .padding(6)
            }

            Rectangle()
                .fill(Palette.stroke)
                .frame(height: 1)

            HStack {
                Text("\(filtered.count) snippet\(filtered.count == 1 ? "" : "s")")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(Palette.secondaryInk)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
        }
    }

    private func snippetRow(for snippet: Snippet) -> some View {
        let isSelected = (selection == snippet.id)
        let preview = snippet.body
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return Button {
            selection = snippet.id
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 0) {
                    Text(activePrefix)
                        .foregroundStyle(isSelected ? Color.white.opacity(0.72) : Palette.secondaryInk)
                    Text(snippet.trigger)
                        .foregroundStyle(isSelected ? Color.white : Palette.ink)
                }
                .font(.system(size: 12.5, weight: .semibold).monospaced())
                .lineLimit(1)

                Text(preview)
                    .font(.system(size: 11.5))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.84) : Palette.secondaryInk)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? Palette.brand : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func sidebarIconButton(
        systemName: String,
        help: String,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(disabled ? Palette.secondaryInk.opacity(0.45) : Palette.ink)
                .frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Palette.inputFill))
                .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Palette.strokeStrong, lineWidth: 0.75))
                .contentShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .help(help)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "text.cursor")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(Palette.secondaryInk)
            Text("No Snippet Selected")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Palette.ink)
            Text("Create a snippet or select one from the list.")
                .font(.system(size: 12.5))
                .foregroundStyle(Palette.secondaryInk)
            Button("New Snippet", action: beginNew)
                .buttonStyle(DGProminentButtonStyle())
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text(activePrefix)
                    .font(.system(size: 13, weight: .semibold).monospaced())
                    .foregroundStyle(Palette.secondaryInk)
                    .padding(.horizontal, 9)
                    .frame(height: 30)
                    .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Palette.inputFill))
                    .overlay(RoundedRectangle(cornerRadius: 7, style: .continuous).strokeBorder(Palette.strokeStrong, lineWidth: 0.75))
                TextField("Trigger", text: $draftTrigger)
                    .font(.system(size: 13, weight: .medium).monospaced())
                    .foregroundStyle(Palette.ink)
                    .dgTextFieldBox(height: 30)
            }
            TextEditor(text: $draftBody)
                .font(.body)
                .foregroundStyle(Palette.ink)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Palette.inputFill))
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Palette.strokeStrong, lineWidth: 0.75))
            HStack {
                Text(countLabel)
                    .font(.caption)
                    .foregroundStyle(draftBody.count > limit && draftBody != existingBody ? Palette.distraction : Palette.secondaryInk)
                Spacer()
                Button("Cancel", action: cancel)
                    .buttonStyle(DGSecondaryButtonStyle())
                Button("Save", action: save)
                    .buttonStyle(DGProminentButtonStyle())
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canSave)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var countLabel: String {
        "\(draftBody.count) / \(limit)"
    }

    private var canSave: Bool {
        let trigger = draftTrigger.trimmingCharacters(in: .whitespacesAndNewlines)
        if trigger.isEmpty { return false }
        if draftBody.count > limit, draftBody != existingBody { return false }
        return true
    }

    private func beginNew() {
        selection = nil
        isNew = true
        draftTrigger = ""
        draftBody = ""
    }

    private func load(_ id: UUID?) {
        guard let id, let snippet = store.snippets.first(where: { $0.id == id }) else {
            if !isNew {
                draftTrigger = ""
                draftBody = ""
            }
            return
        }
        draftTrigger = snippet.trigger
        draftBody = snippet.body
    }

    private func cancel() {
        if isNew {
            isNew = false
            draftTrigger = ""
            draftBody = ""
            return
        }
        load(selection)
    }

    private func save() {
        do {
            if isNew {
                let snippet = try store.add(trigger: draftTrigger, body: draftBody)
                isNew = false
                selection = snippet.id
            } else if let selection {
                try store.update(id: selection, trigger: draftTrigger, body: draftBody)
                load(selection)
            }
        } catch SnippetEditError.emptyTrigger {
            errorMessage = "Enter a trigger."
        } catch SnippetEditError.duplicateTrigger {
            errorMessage = "A snippet already uses that trigger."
        } catch SnippetEditError.bodyTooLong(let limit) {
            errorMessage = "The text is longer than the \(limit) character limit. Raise the limit in Settings to save it."
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteSelected() {
        guard let selection else { return }
        store.delete(id: selection)
        self.selection = nil
        draftTrigger = ""
        draftBody = ""
    }
}

private enum DefaultsCharacterLimit {
    static var current: Int { Defaults[.characterLimit] }
}
