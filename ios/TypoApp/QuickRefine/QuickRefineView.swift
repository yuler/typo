import SwiftUI
import TypoCore
#if canImport(UIKit)
import UIKit
#endif

struct QuickRefineView: View {
  @EnvironmentObject private var store: AppStore

  @State private var inputText = ""
  @State private var isSubmitting = false
  @State private var result: RefineDistillResponse?
  @State private var errorMessage: String?
  @State private var copied = false

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 18) {
          Text("粘贴或输入英文/中英混合句子，立即润色并自动提炼可复盘卡片。")
            .font(.subheadline)
            .foregroundStyle(TypoTheme.muted)

          VStack(alignment: .leading, spacing: 10) {
            TextEditor(text: $inputText)
              .frame(minHeight: 130)
              .padding(10)
              .scrollContentBackground(.hidden)
              .background(TypoTheme.surface, in: RoundedRectangle(cornerRadius: 14))
              .overlay(
                RoundedRectangle(cornerRadius: 14)
                  .stroke(TypoTheme.border, lineWidth: 1)
              )

            HStack {
              #if canImport(UIKit)
              Button("从剪贴板粘贴") {
                if let clipboard = UIPasteboard.general.string {
                  inputText = clipboard
                }
              }
              .font(.footnote)
              .buttonStyle(.bordered)
              #endif

              Spacer()

              if !inputText.isEmpty {
                Button("清空") {
                  inputText = ""
                  result = nil
                  errorMessage = nil
                }
                .font(.footnote)
                .foregroundStyle(TypoTheme.muted)
              }
            }
          }

          Button {
            runRefine()
          } label: {
            HStack(spacing: 8) {
              if isSubmitting {
                ProgressView().tint(.white)
              }
              Text(isSubmitting ? "润色并提炼中…" : "纠错并提炼卡片")
                .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
          }
          .buttonStyle(.borderedProminent)
          .disabled(isSubmitting || inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

          if let errorMessage {
            Text(errorMessage)
              .font(.footnote)
              .foregroundStyle(TypoTheme.error)
          }

          if let result {
            VStack(alignment: .leading, spacing: 12) {
              HStack {
                Text("润色结果")
                  .font(.caption.weight(.semibold))
                  .foregroundStyle(TypoTheme.muted)
                Spacer()
                #if canImport(UIKit)
                Button(copied ? "已复制" : "复制") {
                  UIPasteboard.general.string = result.refinedText
                  copied = true
                }
                .font(.caption.weight(.semibold))
                #endif
              }

              Text(result.refinedText)
                .font(.body)
                .textSelection(.enabled)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TypoTheme.surface, in: RoundedRectangle(cornerRadius: 14))
            .overlay(
              RoundedRectangle(cornerRadius: 14)
                .stroke(TypoTheme.border, lineWidth: 1)
            )

            if !result.cards.isEmpty {
              VStack(alignment: .leading, spacing: 10) {
                Text("已自动沉淀 \(result.cards.count) 张复盘卡")
                  .font(.caption.weight(.semibold))
                  .foregroundStyle(TypoTheme.muted)

                ForEach(result.cards) { card in
                  VStack(alignment: .leading, spacing: 6) {
                    Text(card.category.displayName)
                      .font(.caption2.weight(.semibold))
                      .foregroundStyle(TypoTheme.muted)
                    Text(card.front)
                      .font(.subheadline.weight(.medium))
                    Text(card.back)
                      .font(.subheadline.weight(.bold))
                    if let explanation = card.explanation, !explanation.isEmpty {
                      Text(explanation)
                        .font(.caption)
                        .foregroundStyle(TypoTheme.muted)
                    }
                  }
                  .padding(14)
                  .frame(maxWidth: .infinity, alignment: .leading)
                  .background(TypoTheme.surface, in: RoundedRectangle(cornerRadius: 12))
                }
              }
            }
          }
        }
        .padding(20)
      }
      .background(TypoTheme.background.ignoresSafeArea())
      .navigationTitle("即时纠错")
    }
  }

  private func runRefine() {
    let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }

    isSubmitting = true
    errorMessage = nil
    copied = false

    Task {
      defer { isSubmitting = false }
      do {
        result = try await store.refineAndDistill(text: trimmed)
      } catch {
        errorMessage = error.localizedDescription
      }
    }
  }
}
