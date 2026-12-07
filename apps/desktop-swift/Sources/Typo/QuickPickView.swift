import SwiftUI

struct QuickPickView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(app.quickPickSelection.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                 ? String(localized: "No selection")
                 : app.quickPickSelection)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            TextField(String(localized: "Search slash prompts"), text: $app.quickPickQuery)
                .textFieldStyle(.roundedBorder)
                .onSubmit { app.confirmQuickPick() }

            if app.quickPickState == .search {
                List(Array(app.filteredQuickPickPrompts.enumerated()), id: \.offset) { index, prompt in
                    Button {
                        app.quickPickIndex = index
                        app.confirmQuickPick()
                    } label: {
                        VStack(alignment: .leading) {
                            Text(prompt.key.hasPrefix("/") ? prompt.key : "/\(prompt.key)").fontWeight(.semibold)
                            Text(prompt.value).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                        }
                    }
                    .listRowBackground(index == app.quickPickIndex ? Color.accentColor.opacity(0.15) : Color.clear)
                }
            } else if app.quickPickState == .processing {
                Text(String(localized: "Processing…"))
            } else if app.quickPickState == .result {
                ScrollView {
                    Text(app.quickPickResult)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                HStack {
                    Button(String(localized: "Insert")) { app.insertQuickPickResult() }
                        .keyboardShortcut(.defaultAction)
                    Button(String(localized: "Copy")) { app.copyQuickPickResult() }
                    Spacer()
                    Button(String(localized: "Close")) { app.hideQuickPick() }
                }
            } else if app.quickPickState == .error {
                Text(app.quickPickError).foregroundStyle(.red)
            }
        }
        .padding(14)
        .frame(width: 380, height: 440)
    }
}
