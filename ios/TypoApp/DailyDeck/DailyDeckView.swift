import SwiftUI
import TypoCore

struct DailyDeckView: View {
  @EnvironmentObject private var store: AppStore
  @State private var isFlipped = false

  var body: some View {
    NavigationStack {
      ZStack {
        TypoTheme.background.ignoresSafeArea()

        VStack(spacing: 20) {
          if store.isDemoMode {
            demoBanner
          }

          if let banner = store.statusBanner {
            Text(banner)
              .font(.footnote)
              .foregroundStyle(TypoTheme.muted)
              .padding(.horizontal, 14)
              .padding(.vertical, 8)
              .background(TypoTheme.surface, in: Capsule())
          }

          if store.isLoadingDeck && store.dailyCards.isEmpty {
            Spacer()
            ProgressView("加载今日卡片…")
            Spacer()
          } else if let current = store.dailyCards.first {
            deckProgressHeader
            Spacer(minLength: 8)
            cardSurface(current)
            Spacer(minLength: 8)
            actionBar(for: current)
          } else {
            emptyOrDoneState
          }
        }
        .padding(20)
      }
      .navigationTitle("今日复盘")
      .toolbar {
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            Task { await store.refreshDailyDeck() }
          } label: {
            Image(systemName: "arrow.clockwise")
          }
          .disabled(store.isLoadingDeck)
        }
      }
    }
  }

  private var demoBanner: some View {
    HStack {
      Text("示例模式 · 登录后同步你的真实错题")
        .font(.caption)
        .foregroundStyle(TypoTheme.muted)
      Spacer()
      Button("去登录") {
        store.signOut()
      }
      .font(.caption.weight(.semibold))
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 10)
    .background(TypoTheme.surface, in: RoundedRectangle(cornerRadius: 12))
  }

  private var deckProgressHeader: some View {
    HStack {
      Text("今日剩余 \(store.dailyCards.count) 张")
        .font(.subheadline.weight(.medium))
        .foregroundStyle(TypoTheme.muted)

      Spacer()

      HStack(spacing: 12) {
        Label("\(store.dailyMeta.reviewedTodayCount)", systemImage: "checkmark.circle")
        Label("\(store.dailyMeta.masteredCount)", systemImage: "star")
      }
      .font(.caption.monospacedDigit())
      .foregroundStyle(TypoTheme.muted)
    }
  }

  private func cardSurface(_ card: ReviewCard) -> some View {
    VStack(alignment: .leading, spacing: 20) {
      HStack(spacing: 8) {
        Text(card.category.displayName)
          .font(.caption.weight(.semibold))
          .padding(.horizontal, 10)
          .padding(.vertical, 4)
          .background(TypoTheme.primary.opacity(0.08), in: Capsule())

        if card.occurrencesCount > 1 {
          Text("重复 \(card.occurrencesCount) 次")
            .font(.caption.weight(.semibold))
            .foregroundStyle(TypoTheme.error)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(TypoTheme.error.opacity(0.12), in: Capsule())
        }

        Spacer()

        Text(isFlipped ? "答案" : "点击翻面")
          .font(.caption)
          .foregroundStyle(TypoTheme.muted)
      }

      VStack(alignment: .leading, spacing: 14) {
        Text(card.front)
          .font(.title3.weight(.semibold))
          .fixedSize(horizontal: false, vertical: true)

        if isFlipped {
          Divider()

          Text(card.back)
            .font(.title3.weight(.bold))
            .foregroundStyle(TypoTheme.primary)
            .fixedSize(horizontal: false, vertical: true)

          if let explanation = card.explanation, !explanation.isEmpty {
            Text(explanation)
              .font(.subheadline)
              .foregroundStyle(TypoTheme.muted)
              .fixedSize(horizontal: false, vertical: true)
          }
        }
      }

      Spacer(minLength: 0)
    }
    .padding(22)
    .frame(maxWidth: .infinity, minHeight: 280, alignment: .topLeading)
    .background(TypoTheme.surface, in: RoundedRectangle(cornerRadius: 18))
    .overlay(
      RoundedRectangle(cornerRadius: 18)
        .stroke(TypoTheme.border, lineWidth: 1)
    )
    .contentShape(RoundedRectangle(cornerRadius: 18))
    .onTapGesture {
      withAnimation(.snappy(duration: 0.22)) {
        isFlipped.toggle()
      }
    }
  }

  private func actionBar(for card: ReviewCard) -> some View {
    Group {
      if isFlipped {
        HStack(spacing: 12) {
          Button {
            handleDecision(card, .dismiss)
          } label: {
            Text("误判")
              .font(.subheadline.weight(.medium))
              .frame(maxWidth: .infinity)
              .padding(.vertical, 14)
          }
          .buttonStyle(.bordered)
          .tint(TypoTheme.error)

          Button {
            handleDecision(card, .again)
          } label: {
            Text("再看")
              .font(.subheadline.weight(.medium))
              .frame(maxWidth: .infinity)
              .padding(.vertical, 14)
          }
          .buttonStyle(.bordered)

          Button {
            handleDecision(card, .master)
          } label: {
            Text("记住了")
              .font(.subheadline.weight(.semibold))
              .frame(maxWidth: .infinity)
              .padding(.vertical, 14)
          }
          .buttonStyle(.borderedProminent)
        }
      } else {
        Button {
          withAnimation(.snappy(duration: 0.22)) {
            isFlipped = true
          }
        } label: {
          Text("查看答案")
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .buttonStyle(.borderedProminent)
      }
    }
  }

  private var emptyOrDoneState: some View {
    VStack(spacing: 16) {
      Spacer()

      Image(systemName: "checkmark.seal")
        .font(.system(size: 44))
        .foregroundStyle(TypoTheme.success)

      Text("今日复盘已完成")
        .font(.title3.bold())

      Text("没有待复习的卡片，不堆复习债。桌面端使用 Typo 后，系统每晚会自动为你提炼次日精华卡。")
        .font(.subheadline)
        .foregroundStyle(TypoTheme.muted)
        .multilineTextAlignment(.center)

      if !store.isDemoMode && store.dailyMeta.pendingCompletionsCount > 0 {
        Button {
          Task { await store.distillPendingHistory() }
        } label: {
          HStack(spacing: 8) {
            if store.isDistilling {
              ProgressView()
            }
            Text("立即提炼 \(store.dailyMeta.pendingCompletionsCount) 条待处理记录")
          }
          .padding(.horizontal, 16)
          .padding(.vertical, 10)
        }
        .buttonStyle(.borderedProminent)
        .disabled(store.isDistilling)
      }

      Spacer()
    }
    .padding(.horizontal, 16)
  }

  private func handleDecision(_ card: ReviewCard, _ decision: ReviewDecision) {
    isFlipped = false
    Task {
      await store.submitReview(card: card, decision: decision)
    }
  }
}
