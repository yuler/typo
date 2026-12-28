import SwiftUI
import TypoKit

/// Daily review: one card at a time, flip to see the fix, then Again / Mastered / Dismiss.
struct FlashcardsWindow: View {
  @Environment(AppModel.self) private var model
  /// The card showing its back; a new card always starts face up.
  @State private var flippedID: Flashcard.ID?
  @FocusState private var focused: Bool

  private var store: FlashcardStore { model.flashcards }

  private var isFlipped: Bool { flippedID != nil && flippedID == store.current?.id }

  var body: some View {
    VStack(spacing: 0) {
      if let error = store.error {
        ErrorBanner(message: error) { Task { await store.reload() } }
      }
      if model.account.isSignedIn && store.hasLoaded && (store.languages.count >= 2 || store.current != nil) {
        header
      }
      content
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .frame(minWidth: 460, minHeight: 380)
    .focusable()
    .focusEffectDisabled()
    .focused($focused)
    .onKeyPress(.space) {
      guard store.current != nil else { return .ignored }
      flip()
      return .handled
    }
    .toolbar {
      ToolbarItem(placement: .primaryAction) {
        Button {
          Task { await store.reload() }
        } label: {
          Label("Reload", systemImage: "arrow.clockwise")
        }
        .help("Reload")
        .keyboardShortcut("r", modifiers: .command)
        .disabled(!model.account.isSignedIn || store.isLoading || store.isReviewing)
      }
    }
    .onAppear { focused = true }
    .onChange(of: store.deckVersion) { flippedID = nil }
    .task(id: model.account.isSignedIn) { await store.reload() }
  }

  // MARK: Sections

  private var header: some View {
    HStack(spacing: 10) {
      if store.languages.count >= 2 {
        Picker("Language", selection: Binding(get: { store.language }, set: { value in Task { await store.select(language: value) } })) {
          Text("All").tag(String?.none)
          ForEach(store.languages, id: \.self) { code in
            Text(verbatim: code).tag(String?.some(code))
          }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .disabled(store.isLoading || store.isReviewing)
      }
      Spacer()
      if store.current != nil {
        Text(verbatim: "\(store.index + 1) / \(store.cards.count)")
          .font(.system(size: 12, weight: .medium))
          .monospacedDigit()
          .foregroundStyle(.secondary)
      }
    }
    .padding(.horizontal, 20)
    .padding(.top, 14)
  }

  @ViewBuilder
  private var content: some View {
    if !model.account.isSignedIn {
      ContentUnavailableView {
        Label("Sign in to review flashcards", systemImage: "person.crop.circle.badge.plus")
      } description: {
        Text("Flashcards are made from your Typo Cloud history.")
      } actions: {
        SignInControls()
      }
    }
    else if !store.hasLoaded || (store.isLoading && store.cards.isEmpty) {
      ProgressView()
    }
    else if let card = store.current {
      review(card)
    }
    else if store.isFinished {
      ContentUnavailableView {
        Label("Today's cards are done", systemImage: "checkmark.seal")
      } description: {
        Text("\(store.meta.masteredCount) cards mastered so far.")
      }
    }
    else if store.meta.pendingCompletionsCount > 0 {
      ContentUnavailableView {
        Label("No cards yet", systemImage: "rectangle.on.rectangle.angled")
      } description: {
        Text("\(store.meta.pendingCompletionsCount) records will be turned into cards tonight.")
      }
    }
    else {
      ContentUnavailableView {
        Label("No cards yet", systemImage: "rectangle.on.rectangle.angled")
      } description: {
        Text("Cards are distilled nightly from your refinements.")
      }
    }
  }

  private func review(_ card: Flashcard) -> some View {
    VStack(spacing: 16) {
      CardFace(card: card, isFlipped: isFlipped)
        .onTapGesture { flip() }
      actions
        .frame(height: 32)
    }
    .padding(.horizontal, 20)
    .padding(.top, 12)
    .padding(.bottom, 20)
    .animation(.snappy, value: isFlipped)
  }

  @ViewBuilder
  private var actions: some View {
    if isFlipped {
      HStack(spacing: 10) {
        Button { decide(.again) } label: {
          Label("Again", systemImage: "arrow.counterclockwise").frame(minWidth: 96)
        }
        Button { decide(.master) } label: {
          Label("Mastered", systemImage: "checkmark").frame(minWidth: 96)
        }
        .buttonStyle(.borderedProminent)
        .tint(.green)
        Button { decide(.dismiss) } label: {
          Label("Dismiss", systemImage: "xmark").frame(minWidth: 96)
        }
      }
      .controlSize(.large)
      .disabled(store.isReviewing || store.isLoading)
    }
    else {
      Button { flip() } label: {
        Text("Show answer").frame(minWidth: 120)
      }
      .controlSize(.large)
    }
  }

  private func flip() {
    flippedID = isFlipped ? nil : store.current?.id
  }

  private func decide(_ decision: FlashcardDecision) {
    Task { await store.review(decision) }
  }
}

// MARK: Card

private struct CardFace: View {
  let card: Flashcard
  let isFlipped: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 6) {
        TagView(text: CategoryText.label(for: card.category))
        if !card.language.isEmpty {
          TagView(text: card.language, style: .plain)
        }
        Spacer(minLength: 0)
      }
      Text(verbatim: card.front)
        .font(.system(size: 19, weight: .semibold))
        .lineSpacing(3)
        .frame(maxWidth: .infinity, alignment: .leading)
      if isFlipped {
        Divider()
        Text(verbatim: card.back)
          .font(.system(size: 17))
          .lineSpacing(3)
          .frame(maxWidth: .infinity, alignment: .leading)
        if let explanation = card.explanation, !explanation.isEmpty {
          Text(verbatim: explanation)
            .font(.system(size: 12.5))
            .lineSpacing(2)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      Spacer(minLength: 0)
      if !isFlipped {
        Text("Click or press Space to flip")
          .font(.system(size: 11))
          .foregroundStyle(.tertiary)
          .frame(maxWidth: .infinity)
      }
    }
    .padding(20)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    .overlay(
      RoundedRectangle(cornerRadius: 14, style: .continuous)
        .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5)
    )
    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
  }
}

enum CategoryText {
  static func label(for category: String) -> String {
    switch category {
    case "grammar": String(localized: "Grammar")
    case "expression": String(localized: "Expression")
    case "spelling": String(localized: "Spelling")
    case "vocabulary": String(localized: "Vocabulary")
    default: category
    }
  }
}
