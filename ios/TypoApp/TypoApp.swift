import SwiftUI
import TypoCore

@main
struct TypoApp: App {
  @StateObject private var store = AppStore()

  var body: some Scene {
    WindowGroup {
      RootView()
        .environmentObject(store)
        .task {
          await store.bootstrap()
        }
    }
  }
}

struct RootView: View {
  @EnvironmentObject private var store: AppStore

  var body: some View {
    Group {
      if store.isAuthenticated || store.isDemoMode {
        MainTabView()
      } else {
        SignInView()
      }
    }
    .tint(TypoTheme.primary)
  }
}

struct MainTabView: View {
  @EnvironmentObject private var store: AppStore

  var body: some View {
    TabView {
      DailyDeckView()
        .tabItem {
          Label("今日", systemImage: "rectangle.stack")
        }

      QuickRefineView()
        .tabItem {
          Label("纠错", systemImage: "sparkles")
        }

      LibraryView()
        .tabItem {
          Label("卡片库", systemImage: "books.vertical")
        }

      SettingsView()
        .tabItem {
          Label("设置", systemImage: "gearshape")
        }
    }
  }
}

enum TypoTheme {
  static let primary = Color.primary
  static let background = Color(uiColor: .systemGroupedBackground)
  static let surface = Color(uiColor: .secondarySystemGroupedBackground)
  static let border = Color(uiColor: .separator).opacity(0.35)
  static let muted = Color.secondary
  static let success = Color(red: 0.29, green: 0.87, blue: 0.50) // #4ADE80
  static let info = Color(red: 0.38, green: 0.65, blue: 0.98)    // #60A5FA
  static let error = Color(red: 0.97, green: 0.44, blue: 0.44)   // #F87171
}
