import SwiftUI
import TypoCore

struct SettingsView: View {
  @EnvironmentObject private var store: AppStore

  private var reminderDateBinding: Binding<Date> {
    Binding(
      get: {
        var components = DateComponents()
        components.hour = store.reminderHour
        components.minute = store.reminderMinute
        return Calendar.current.date(from: components) ?? Date()
      },
      set: { newDate in
        let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
        store.reminderHour = comps.hour ?? 9
        store.reminderMinute = comps.minute ?? 0
      }
    )
  }

  var body: some View {
    NavigationStack {
      Form {
        Section("账号") {
          if store.isDemoMode {
            LabeledContent("状态", value: "示例模式")
            Button("登录 Typo 账号") {
              store.signOut()
            }
          } else {
            LabeledContent("邮箱", value: store.session?.email ?? "已登录")
            LabeledContent("服务端", value: store.apiBaseURLString)
          }
        }

        Section("每日轻量提醒") {
          Toggle("开启每日本地提醒", isOn: $store.reminderEnabled)
          if store.reminderEnabled {
            DatePicker("提醒时间", selection: reminderDateBinding, displayedComponents: .hourAndMinute)
          }
          Text("仅在有待复习卡片时触发一次本地通知，不会制造红点焦虑。")
            .font(.caption)
            .foregroundStyle(TypoTheme.muted)
        }

        if !store.isDemoMode {
          Section("历史数据提炼") {
            LabeledContent("待提炼记录", value: "\(store.dailyMeta.pendingCompletionsCount)")
            Button {
              Task { await store.distillPendingHistory() }
            } label: {
              HStack {
                Text(store.isDistilling ? "提炼中…" : "立即提炼一批历史记录")
                Spacer()
                if store.isDistilling {
                  ProgressView()
                }
              }
            }
            .disabled(store.isDistilling)
          }

          Section {
            Button("退出登录", role: .destructive) {
              store.signOut()
            }
          }
        }
      }
      .navigationTitle("设置")
    }
  }
}
