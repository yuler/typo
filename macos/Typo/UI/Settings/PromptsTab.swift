import SwiftUI
import TypoKit

/// Default prompt, the slash prompt table, and an editor for the selected row.
struct PromptsTab: View {
  @Environment(AppModel.self) private var model
  @State private var selectedID: SlashPrompt.ID?
  @State private var draft: SlashPrompt?
  @State private var isNew = false

  private var library: PromptLibrary { model.prompts }

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(alignment: .top, spacing: 12) {
        Text("Default prompt:")
          .frame(width: 110, alignment: .trailing)
          .padding(.top, 4)
        DefaultPromptEditor()
      }

      VStack(spacing: 0) {
        Table(library.slashPrompts, selection: $selectedID) {
          TableColumn("Key") { prompt in
            Text(verbatim: prompt.key).font(.system(.body, design: .monospaced))
          }
          .width(80)
          TableColumn("Aliases") { prompt in
            Text(verbatim: prompt.aliases.joined(separator: ", ")).foregroundStyle(.secondary)
          }
          .width(120)
          TableColumn("Instruction") { prompt in
            Text(verbatim: prompt.summary).lineLimit(1)
          }
        }
        .tableStyle(.bordered(alternatesRowBackgrounds: true))
        .frame(height: 150)

        tableFooter
      }

      if let draft {
        PromptEditor(draft: draft, isNew: isNew) { saved in
          selectedID = saved?.id
          self.draft = saved
          isNew = false
        }
        .id(draft.id)
      }
      else {
        Text("Select a prompt to edit it, or add a new one.")
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, minHeight: 120)
      }

      HStack(spacing: 6) {
        Image(systemName: "lightbulb")
        Text("Tip: put /key at the start or end of the selected text to use that prompt.")
      }
      .font(.system(size: 11))
      .foregroundStyle(.secondary)

      if let error = library.syncError {
        Text(verbatim: error).font(.system(size: 11)).foregroundStyle(.orange)
      }
    }
    .padding(.horizontal, 24)
    .padding(.vertical, 20)
    .frame(height: 560, alignment: .top)
    .onChange(of: selectedID) { _, id in
      guard let id, let prompt = library.slashPrompts.first(where: { $0.id == id }) else { return }
      draft = prompt
      isNew = false
    }
    .task { await library.reload() }
  }

  private var tableFooter: some View {
    HStack(spacing: 0) {
      Button {
        selectedID = nil
        draft = SlashPrompt(key: "/", value: "")
        isNew = true
      } label: {
        Image(systemName: "plus").frame(width: 26, height: 22)
      }
      .disabled(!library.canAddPrompt)
      Divider().frame(height: 16)
      Button {
        guard let prompt = library.slashPrompts.first(where: { $0.id == selectedID }) else { return }
        Task {
          try? await library.delete(prompt)
          selectedID = nil
          draft = nil
        }
      } label: {
        Image(systemName: "minus").frame(width: 26, height: 22)
      }
      .disabled(selectedID == nil)
      Divider().frame(height: 16)
      Spacer()
      if library.isSyncing { ProgressView().controlSize(.mini).padding(.trailing, 8) }
      Text("\(library.slashPrompts.count) of \(SlashPrompt.maxCount)")
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .padding(.trailing, 10)
    }
    .buttonStyle(.borderless)
    .background(Color(nsColor: .controlBackgroundColor))
    .overlay(RoundedRectangle(cornerRadius: 0).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))
  }
}

private struct DefaultPromptEditor: View {
  @Environment(AppModel.self) private var model
  @State private var text = ""
  @State private var isSaving = false
  @State private var error: String?

  var body: some View {
    let saved = model.prompts.defaultPrompt
    VStack(alignment: .leading, spacing: 6) {
      TextEditor(text: $text)
        .font(.system(size: 12.5))
        .frame(height: 46)
        .scrollContentBackground(.hidden)
        .padding(4)
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))
        .overlay(alignment: .topLeading) {
          if text.isEmpty {
            Text("Used when the text has no /key. Leave empty for Typo's built-in prompt.")
              .font(.system(size: 12.5))
              .foregroundStyle(.tertiary)
              .padding(.horizontal, 9)
              .padding(.vertical, 4)
              .allowsHitTesting(false)
          }
        }
      if text != saved {
        HStack(spacing: 8) {
          Button("Save") {
            isSaving = true
            Task {
              do {
                try await model.prompts.setDefaultPrompt(text)
                error = nil
              }
              catch {
                self.error = ErrorText.describe(error)
              }
              isSaving = false
            }
          }
          .buttonStyle(.borderedProminent)
          .disabled(isSaving)
          Button("Revert") { text = saved }
          if let error { Text(verbatim: error).foregroundStyle(.orange) }
        }
        .controlSize(.small)
      }
    }
    .onAppear { text = saved }
    .onChange(of: saved) { _, value in text = value }
  }
}

private struct PromptEditor: View {
  @Environment(AppModel.self) private var model
  let isNew: Bool
  let onSaved: (SlashPrompt?) -> Void

  @State private var key: String
  @State private var aliases: String
  @State private var value: String
  @State private var error: String?
  @State private var isSaving = false
  private let original: SlashPrompt

  init(draft: SlashPrompt, isNew: Bool, onSaved: @escaping (SlashPrompt?) -> Void) {
    original = draft
    self.isNew = isNew
    self.onSaved = onSaved
    _key = State(initialValue: draft.key)
    _aliases = State(initialValue: draft.aliases.joined(separator: ", "))
    _value = State(initialValue: draft.value)
  }

  private var edited: SlashPrompt {
    var prompt = original
    prompt.key = key.trimmingCharacters(in: .whitespaces)
    prompt.aliases = aliases
      .split(whereSeparator: { $0 == "," || $0.isWhitespace })
      .map { String($0) }
      .filter { !$0.isEmpty }
    prompt.value = value
    return prompt
  }

  private var hasChanges: Bool { isNew || edited != original }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 10) {
        LabeledField("Key") {
          TextField("/key", text: $key).font(.system(.body, design: .monospaced))
        }
        .frame(width: 120)
        LabeledField("Aliases") {
          TextField("/k, /alias", text: $aliases).font(.system(.body, design: .monospaced))
        }
      }
      .textFieldStyle(.roundedBorder)

      LabeledField(isNew ? LocalizedStringKey("Instruction · new prompt") : LocalizedStringKey("Instruction · \(original.key)")) {
        TextEditor(text: $value)
          .font(.system(size: 12.5))
          .scrollContentBackground(.hidden)
          .padding(4)
          .frame(height: 96)
          .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
          .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))
      }

      HStack(spacing: 8) {
        if let error {
          Text(verbatim: error).font(.system(size: 11)).foregroundStyle(.orange).lineLimit(2)
        }
        Spacer()
        Button(isNew ? LocalizedStringKey("Discard") : LocalizedStringKey("Revert")) {
          if isNew {
            onSaved(nil)
          }
          else {
            key = original.key
            aliases = original.aliases.joined(separator: ", ")
            value = original.value
            error = nil
          }
        }
        .disabled(!hasChanges)
        Button(isNew ? LocalizedStringKey("Add") : LocalizedStringKey("Save")) { save() }
          .buttonStyle(.borderedProminent)
          .keyboardShortcut(.defaultAction)
          .disabled(!hasChanges || isSaving)
      }
      .controlSize(.small)
    }
  }

  private func save() {
    isSaving = true
    let prompt = edited
    Task {
      do {
        try await model.prompts.save(prompt)
        error = nil
        let saved = model.prompts.slashPrompts.first { $0.key == prompt.key }
        onSaved(saved)
      }
      catch {
        self.error = ErrorText.describe(error)
      }
      isSaving = false
    }
  }
}

private struct LabeledField<Content: View>: View {
  let label: LocalizedStringKey
  @ViewBuilder let content: Content

  init(_ label: LocalizedStringKey, @ViewBuilder content: () -> Content) {
    self.label = label
    self.content = content()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
      content
    }
  }
}
