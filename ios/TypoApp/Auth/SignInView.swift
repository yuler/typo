import SwiftUI
import TypoCore

struct SignInView: View {
  @EnvironmentObject private var store: AppStore
  @Environment(\.openURL) private var openURL

  @State private var isAuthorizing = false
  @State private var userCode: String?
  @State private var statusText: String?
  @State private var showAdvanced = false
  @State private var manualToken = ""
  @State private var pollingTask: Task<Void, Never>?

  var body: some View {
    NavigationStack {
      VStack(spacing: 28) {
        Spacer()

        VStack(spacing: 12) {
          Image(systemName: "text.badge.checkmark")
            .font(.system(size: 44, weight: .semibold))
            .foregroundStyle(TypoTheme.primary)

          Text("Typo")
            .font(.largeTitle.bold())
            .tracking(-0.5)

          Text("每天 30 秒，复盘你真实犯过的英文错题")
            .font(.subheadline)
            .foregroundStyle(TypoTheme.muted)
            .multilineTextAlignment(.center)
        }

        if let userCode {
          VStack(spacing: 8) {
            Text("确认验证码")
              .font(.caption)
              .foregroundStyle(TypoTheme.muted)
            Text(userCode)
              .font(.title2.monospaced().bold())
              .padding(.horizontal, 16)
              .padding(.vertical, 8)
              .background(TypoTheme.surface, in: RoundedRectangle(cornerRadius: 10))
          }
        }

        if let statusText {
          Text(statusText)
            .font(.footnote)
            .foregroundStyle(TypoTheme.muted)
            .multilineTextAlignment(.center)
        }

        if let error = store.errorMessage {
          Text(error)
            .font(.footnote)
            .foregroundStyle(TypoTheme.error)
            .multilineTextAlignment(.center)
        }

        VStack(spacing: 12) {
          Button {
            startDeviceSignIn()
          } label: {
            HStack(spacing: 8) {
              if isAuthorizing {
                ProgressView()
                  .tint(.white)
              }
              Text(isAuthorizing ? "等待浏览器授权…" : "使用 Typo 账号登录")
                .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
          }
          .buttonStyle(.borderedProminent)
          .disabled(isAuthorizing)

          Button {
            store.enterDemoMode()
          } label: {
            Text("先看看示例卡片")
              .frame(maxWidth: .infinity)
              .padding(.vertical, 12)
          }
          .buttonStyle(.bordered)
        }

        DisclosureGroup("高级选项（自定义服务端 / Token）", isExpanded: $showAdvanced) {
          VStack(alignment: .leading, spacing: 12) {
            TextField("API 地址", text: $store.apiBaseURLString)
              .textInputAutocapitalization(.never)
              .autocorrectionDisabled()
              .keyboardType(.URL)
              .textFieldStyle(.roundedBorder)
              .onSubmit {
                store.updateBaseURL(store.apiBaseURLString)
              }

            SecureField("直接粘贴 Bearer Token（可选）", text: $manualToken)
              .textInputAutocapitalization(.never)
              .autocorrectionDisabled()
              .textFieldStyle(.roundedBorder)

            if !manualToken.isEmpty {
              Button("使用 Token 登录") {
                store.updateBaseURL(store.apiBaseURLString)
                Task { await store.completeSignIn(token: manualToken.trimmingCharacters(in: .whitespacesAndNewlines)) }
              }
              .buttonStyle(.bordered)
            }
          }
          .padding(.top, 8)
        }
        .font(.footnote)
        .foregroundStyle(TypoTheme.muted)

        Spacer()
      }
      .padding(24)
      .background(TypoTheme.background.ignoresSafeArea())
      .onDisappear {
        pollingTask?.cancel()
      }
    }
  }

  private func startDeviceSignIn() {
    pollingTask?.cancel()
    store.updateBaseURL(store.apiBaseURLString)
    isAuthorizing = true
    store.errorMessage = nil
    statusText = "正在向服务端申请登录链接…"

    pollingTask = Task {
      do {
        let auth = try await store.apiClient.startDeviceAuthorization()
        userCode = auth.userCode
        statusText = "请在打开的浏览器中确认授权，完成后返回 App。"

        if let url = URL(string: auth.verificationUri) {
          openURL(url)
        }

        let intervalSeconds = max(auth.interval, 3)
        let deadline = Date().addingTimeInterval(TimeInterval(auth.expiresIn))

        while !Task.isCancelled && Date() < deadline {
          try await Task.sleep(for: .seconds(intervalSeconds))
          do {
            let tokenResponse = try await store.apiClient.pollDeviceToken(deviceCode: auth.deviceCode)
            await store.completeSignIn(token: tokenResponse.accessToken)
            isAuthorizing = false
            return
          } catch let apiError as TypoAPIError {
            switch apiError {
            case .authorizationPending, .slowDown:
              continue
            default:
              throw apiError
            }
          }
        }

        if !Task.isCancelled {
          statusText = nil
          store.errorMessage = TypoAPIError.expiredToken.errorDescription
        }
      } catch {
        if !Task.isCancelled {
          statusText = nil
          store.errorMessage = error.localizedDescription
        }
      }
      isAuthorizing = false
    }
  }
}
