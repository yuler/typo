import SwiftUI

struct IndicatorView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
            Text(label)
                .lineLimit(1)
                .frame(maxWidth: 240, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: Capsule())
        .padding(8)
    }

    private var color: Color {
        switch app.indicatorState {
        case .processing: return .accentColor
        case .result: return .green
        case .error: return .red
        case .idle: return .secondary
        }
    }

    private var label: String {
        switch app.indicatorState {
        case .processing:
            let prefix = app.indicatorCommand.isEmpty ? "" : "\(app.indicatorCommand) · "
            return prefix + String(localized: "Processing…")
        case .result: return String(localized: "Done")
        case .error: return app.indicatorError.isEmpty ? String(localized: "Something went wrong") : app.indicatorError
        case .idle: return String(localized: "Ready")
        }
    }
}
