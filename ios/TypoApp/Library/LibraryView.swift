import SwiftUI
import TypoCore

struct LibraryView: View {
  @EnvironmentObject private var store: AppStore
  @State private var selectedStatus: CardStatus = .active
  @State private var selectedCategory: CardCategory?

  var body: some View {
    NavigationStack {
      VStack(spacing: 0) {
        VStack(spacing: 10) {
          Picker("状态", selection: $selectedStatus) {
            ForEach(CardStatus.allCases, id: \.self) { status in
              Text(status.displayName).tag(status)
            }
          }
          .pickerStyle(.segmented)

          ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
              categoryChip(title: "全部", isSelected: selectedCategory == nil) {
                selectedCategory = nil
              }
              ForEach(CardCategory.allCases) { category in
                categoryChip(title: category.displayName, isSelected: selectedCategory == category) {
                  selectedCategory = category
                }
              }
            }
          }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)

        if store.isLoadingLibrary && store.libraryCards.isEmpty {
          Spacer()
          ProgressView()
          Spacer()
        } else if store.libraryCards.isEmpty {
          ContentUnavailableView(
            "暂无卡片",
            systemImage: "tray",
            description: Text("该筛选条件下还没有复盘卡片")
          )
        } else {
          List {
            ForEach(store.libraryCards) { card in
              VStack(alignment: .leading, spacing: 6) {
                HStack {
                  Text(card.category.shortLabel)
                    .font(.caption2.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(TypoTheme.primary.opacity(0.08), in: Capsule())

                  if card.occurrencesCount > 1 {
                    Text("×\(card.occurrencesCount)")
                      .font(.caption2.monospacedDigit().weight(.semibold))
                      .foregroundStyle(TypoTheme.error)
                  }

                  Spacer()
                }

                Text(card.front)
                  .font(.subheadline.weight(.medium))
                Text(card.back)
                  .font(.subheadline.weight(.semibold))
                if let explanation = card.explanation, !explanation.isEmpty {
                  Text(explanation)
                    .font(.caption)
                    .foregroundStyle(TypoTheme.muted)
                }
              }
              .padding(.vertical, 4)
            }
            .onDelete { offsets in
              for index in offsets {
                let card = store.libraryCards[index]
                Task { await store.deleteCard(card) }
              }
            }
          }
          .listStyle(.insetGrouped)
          .refreshable {
            await store.loadLibrary(status: selectedStatus, category: selectedCategory)
          }
        }
      }
      .background(TypoTheme.background.ignoresSafeArea())
      .navigationTitle("卡片库")
      .task(id: "\(selectedStatus.rawValue)-\(selectedCategory?.rawValue ?? "all")") {
        await store.loadLibrary(status: selectedStatus, category: selectedCategory)
      }
    }
  }

  private func categoryChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Text(title)
        .font(.caption.weight(.medium))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(isSelected ? TypoTheme.primary : TypoTheme.surface, in: Capsule())
        .foregroundStyle(isSelected ? Color(uiColor: .systemBackground) : TypoTheme.primary)
    }
    .buttonStyle(.plain)
  }
}
