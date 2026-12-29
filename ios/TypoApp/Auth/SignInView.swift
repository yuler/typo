import SwiftUI
import TypoCore

struct SignInView: View {
  @EnvironmentObject private var store: AppStore
  @Environment(\.openURL) private var openURL

  @State private var isAuthorizing = false
  @State private var userCode: String?
  @State private var statusText: String?
  @State private var showOptions = false
  @State private var manualToken = ""
  @State private var pollingTask: Task<Void, Never>?

  private var trimmedToken: String {
    manualToken.trimmingCharacters(in: .whitespacesAndNewlines)
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(spacing: 28) {
          Spacer(minLength: 48)

          VStack(spacing: 14) {
            Image("AppLogo")
              .resizable()
              .scaledToFit()
              .frame(width: 76, height: 76)
              .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
              .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                  .stroke(TypoTheme.border, lineWidth: 1)
              )
              .shadow(color: .black.opacity(0.08), radius: 8, y: 3)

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
            .disabled(isAuthorizing || store.isSigningIn)

            DisclosureGroup("其他登录方式（Token）", isExpanded: $showOptions) {
              VStack(alignment: .leading, spacing: 12) {
                Button {
                  store.updateBaseURL(store.apiBaseURLString)
                  openURL(store.personalAccessTokenCreateURL)
                } label: {
                  HStack(spacing: 8) {
                    Label("在浏览器中创建 Personal Token", systemImage: "arrow.up.right.square")
                      .font(.footnote.weight(.medium))
                    Spacer()
                    Image(systemName: "chevron.right")
                      .font(.caption2)
                      .foregroundStyle(TypoTheme.muted)
                  }
                  .padding(.horizontal, 12)
                  .padding(.vertical, 10)
                  .background(TypoTheme.surface, in: RoundedRectangle(cornerRadius: 10))
                  .overlay(
                    RoundedRectangle(cornerRadius: 10)
                      .stroke(TypoTheme.border, lineWidth: 1)
                  )
                }
                .buttonStyle(.plain)

                SecureField("粘贴 Personal Access Token", text: $manualToken)
                  .textInputAutocapitalization(.never)
                  .autocorrectionDisabled()
                  .textFieldStyle(.roundedBorder)

                Button {
                  store.updateBaseURL(store.apiBaseURLString)
                  Task { await store.completeSignIn(token: trimmedToken) }
                } label: {
                  HStack(spacing: 8) {
                    if store.isSigningIn {
                      ProgressView()
                    }
                    Text(store.isSigningIn ? "验证 Token 中…" : "使用 Token 登录")
                      .fontWeight(.medium)
                  }
                  .frame(maxWidth: .infinity)
                  .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
                .disabled(trimmedToken.isEmpty || store.isSigningIn || isAuthorizing)

                Divider()
                  .padding(.vertical, 2)

                VStack(alignment: .leading, spacing: 4) {
                  Text("服务端地址")
                    .font(.caption)
                    .foregroundStyle(TypoTheme.muted)
                  TextField("API 地址", text: $store.apiBaseURLString)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                      store.updateBaseURL(store.apiBaseURLString)
                    }
                }
              }
              .padding(.top, 12)
            }
            .font(.footnote)
            .foregroundStyle(TypoTheme.muted)
            .padding(14)
            .background(TypoTheme.surface, in: RoundedRectangle(cornerRadius: 14))
            .overlay(
              RoundedRectangle(cornerRadius: 14)
                .stroke(TypoTheme.border, lineWidth: 1)
            )
          }

          Spacer(minLength: 24)
        }
        .padding(24)
      }
      .scrollDismissesKeyboard(.interactively)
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
