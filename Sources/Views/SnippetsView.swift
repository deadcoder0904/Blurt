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
        NavigationSplitView {
            List(filtered, selection: $selection) { snippet in
                VStack(alignment: .leading, spacing: 2) {
                    Text(activePrefix + snippet.trigger)
                        .font(.system(size: 13, weight: .medium).monospaced())
                    Text(snippet.body.replacingOccurrences(of: "\n", with: " "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .tag(snippet.id)
            }
            .searchable(text: $search, prompt: "Triggers and text")
            .navigationSplitViewColumnWidth(min: 220, ideal: 260)
            .toolbar {
                ToolbarItem {
                    Button {
                        beginNew()
                    } label: {
                        Label("New Snippet", systemImage: "plus")
                    }
                }
                ToolbarItem {
                    Button {
                        pendingDelete = true
                    } label: {
                        Label("Delete Snippet", systemImage: "minus")
                    }
                    .disabled(selection == nil)
                }
            }
        } detail: {
            if selection != nil || isNew {
                editor
            } else {
                ContentUnavailableView("No Snippet Selected", systemImage: "text.cursor", description: Text("Create a snippet or select one from the list."))
            }
        }
        .onChange(of: selection) { _, newValue in
            isNew = false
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

    private var editor: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text(activePrefix)
                    .font(.system(size: 13, weight: .semibold).monospaced())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Palette.insetFill))
                TextField("Trigger", text: $draftTrigger)
                    .textFieldStyle(.roundedBorder)
            }
            TextEditor(text: $draftBody)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor)))
            HStack {
                Text(countLabel)
                    .font(.caption)
                    .foregroundStyle(draftBody.count > limit && draftBody != existingBody ? .red : .secondary)
                Spacer()
                Button("Cancel", action: cancel)
                Button("Save", action: save)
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
