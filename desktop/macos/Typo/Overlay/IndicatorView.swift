import SwiftUI

/// Status indicator:
/// - Top on notched displays: a black Dynamic Island silhouette growing out of the physical notch.
/// - Top on non-notched displays, bottom, or near cursor: a floating Liquid Glass capsule, shown only while active.
struct IndicatorView: View {
  let refiner: Refiner
  let preferences: Preferences
  let quickPick: QuickPickState
  let layout: IndicatorLayout

  private enum Display: Equatable {
    case hidden
    case ready
    case working(label: String, since: Date)
    case succeeded(String)
    case failed(String)
  }

  private func display(for geometry: IndicatorGeometry, position: IndicatorPosition) -> Display {
    let mode = preferences.effectiveIndicatorMode
    guard mode != .silent else { return .hidden }
    if position == .cursor, quickPick.isOpen { return .hidden }
    switch refiner.phase {
    case .idle:
      return position == .top && geometry.hasNotch && mode == .pinned ? .ready : .hidden
    case let .working(label, since):
      return .working(label: label, since: since)
    case let .succeeded(message):
      return .succeeded(message)
    case let .failed(message):
      return .failed(message)
    }
  }

  var body: some View {
    let geometry = layout.geometry
    let position = preferences.indicatorPosition
    let display = display(for: geometry, position: position)

    Group {
      if position == .top, geometry.hasNotch {
        notchIndicator(display: display, geometry: geometry)
      }
      else {
        floatingPillIndicator(display: display, geometry: geometry, position: position)
      }
    }
    .frame(width: IndicatorController.panelSize.width, height: IndicatorController.panelSize.height, alignment: .top)
    .animation(.spring(response: 0.36, dampingFraction: 0.82), value: display)
  }

  private func notchIndicator(display: Display, geometry: IndicatorGeometry) -> some View {
    let size = notchSize(for: display, geometry: geometry)

    return VStack(spacing: 0) {
      ZStack(alignment: .top) {
        NotchShape()
          .fill(.black)
          .shadow(color: .black.opacity(display == .hidden ? 0 : 0.35), radius: 14, y: 6)

        notchContent(display)
          .padding(.top, geometry.topInset)
          .padding(.horizontal, NotchShape.earRadius + 14)
          .frame(width: size.width, height: size.height, alignment: .top)
          .opacity(display == .hidden ? 0 : 1)
      }
      .frame(width: size.width, height: size.height)
      Spacer(minLength: 0)
    }
    .environment(\.colorScheme, .dark)
  }

  private func floatingPillIndicator(display: Display, geometry: IndicatorGeometry, position: IndicatorPosition) -> some View {
    VStack(spacing: 0) {
      switch position {
      case .top:
        floatingPill(display: display, offsetY: -8)
          .padding(.top, geometry.topInset + 10)
        Spacer(minLength: 0)
      case .bottom:
        Spacer(minLength: 0)
        floatingPill(display: display, offsetY: 8)
          .padding(.bottom, 16)
      case .cursor:
        Spacer(minLength: 0)
        floatingPill(display: display, offsetY: 4)
        Spacer(minLength: 0)
      }
    }
  }

  @ViewBuilder
  private func floatingPill(display: Display, offsetY: CGFloat) -> some View {
    if display != .hidden {
      floatingPillContent(display)
        .padding(.horizontal, 14)
        .frame(height: IndicatorController.pillHeight)
        .liquidGlassSurface(in: Capsule())
        .shadow(color: .black.opacity(0.16), radius: 14, y: 6)
        .transition(.opacity.combined(with: .scale(scale: 0.92)).combined(with: .offset(y: offsetY)))
    }
  }

  private func notchSize(for display: Display, geometry: IndicatorGeometry) -> CGSize {
    let base = geometry.notchWidth + NotchShape.earRadius * 2
    switch display {
    case .hidden:
      return CGSize(width: base, height: geometry.topInset)
    case .ready:
      return CGSize(width: max(base + 40, 200), height: geometry.topInset + 28)
    case .working, .succeeded, .failed:
      return CGSize(width: max(base + 80, 300), height: geometry.topInset + 40)
    }
  }

  @ViewBuilder
  private func notchContent(_ display: Display) -> some View {
    switch display {
    case .hidden:
      EmptyView()
    case .ready:
      HStack(spacing: 6) {
        Circle().fill(.green).frame(width: 6, height: 6)
        Text("Ready")
      }
      .font(.system(size: 11, weight: .semibold))
      .foregroundStyle(.white)
      .frame(maxHeight: .infinity)
    case let .working(label, since):
      VStack(spacing: 7) {
        HStack(spacing: 8) {
          Spinner()
          Text(label).lineLimit(1)
          Spacer(minLength: 8)
          TimelineView(.periodic(from: since, by: 0.1)) { context in
            Text(String(format: "%.1fs", max(0, context.date.timeIntervalSince(since))))
              .monospacedDigit()
              .foregroundStyle(.white.opacity(0.6))
          }
        }
        IndeterminateBar()
      }
      .font(.system(size: 12, weight: .semibold))
      .foregroundStyle(.white)
      .padding(.top, 9)
    case let .succeeded(message):
      notchStatus(systemImage: "checkmark.circle.fill", tint: .green, message: message)
    case let .failed(message):
      notchStatus(systemImage: "exclamationmark.triangle.fill", tint: .orange, message: message)
    }
  }

  private func notchStatus(systemImage: String, tint: Color, message: String) -> some View {
    HStack(spacing: 8) {
      Image(systemName: systemImage).foregroundStyle(tint)
      Text(message).lineLimit(1)
      Spacer(minLength: 0)
    }
    .font(.system(size: 12, weight: .semibold))
    .foregroundStyle(.white)
    .frame(maxHeight: .infinity)
  }

  @ViewBuilder
  private func floatingPillContent(_ display: Display) -> some View {
    switch display {
    case .hidden, .ready:
      EmptyView()
    case let .working(label, since):
      HStack(spacing: 8) {
        Spinner(size: 12)
        Text(label)
          .font(.system(size: 12, weight: .medium))
          .lineLimit(1)
        TimelineView(.periodic(from: since, by: 0.1)) { context in
          Text(String(format: "%.1fs", max(0, context.date.timeIntervalSince(since))))
            .font(.system(size: 11.5, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
      }
    case let .succeeded(message):
      HStack(spacing: 7) {
        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        Text(message)
          .font(.system(size: 12, weight: .medium))
          .lineLimit(1)
      }
    case let .failed(message):
      HStack(spacing: 7) {
        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        Text(message)
          .font(.system(size: 12, weight: .medium))
          .lineLimit(1)
      }
    }
  }
}

/// A notch silhouette: flush with the top edge, with small outward "ears" and rounded bottom corners.
struct NotchShape: Shape {
  static let earRadius: CGFloat = 6
  var bottomRadius: CGFloat = 16

  func path(in rect: CGRect) -> Path {
    let ear = Self.earRadius
    let bottom = min(bottomRadius, (rect.height - ear) / 2, (rect.width - ear * 2) / 2)
    var path = Path()
    path.move(to: CGPoint(x: rect.minX, y: rect.minY))
    path.addQuadCurve(to: CGPoint(x: rect.minX + ear, y: rect.minY + ear), control: CGPoint(x: rect.minX + ear, y: rect.minY))
    path.addLine(to: CGPoint(x: rect.minX + ear, y: rect.maxY - bottom))
    path.addQuadCurve(to: CGPoint(x: rect.minX + ear + bottom, y: rect.maxY), control: CGPoint(x: rect.minX + ear, y: rect.maxY))
    path.addLine(to: CGPoint(x: rect.maxX - ear - bottom, y: rect.maxY))
    path.addQuadCurve(to: CGPoint(x: rect.maxX - ear, y: rect.maxY - bottom), control: CGPoint(x: rect.maxX - ear, y: rect.maxY))
    path.addLine(to: CGPoint(x: rect.maxX - ear, y: rect.minY + ear))
    path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.maxX - ear, y: rect.minY))
    path.closeSubpath()
    return path
  }
}

/// A small accent-colored arc that spins.
struct Spinner: View {
  var size: CGFloat = 11
  @State private var spinning = false

  var body: some View {
    Circle()
      .trim(from: 0, to: 0.72)
      .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 2, lineCap: .round))
      .frame(width: size, height: size)
      .rotationEffect(.degrees(spinning ? 360 : 0))
      .animation(.linear(duration: 0.8).repeatForever(autoreverses: false), value: spinning)
      .onAppear { spinning = true }
  }
}

/// A thin track with an accent segment sliding across it; there is no real progress to report.
struct IndeterminateBar: View {
  @State private var offset: CGFloat = -1

  var body: some View {
    GeometryReader { proxy in
      let width = proxy.size.width
      Capsule().fill(.white.opacity(0.15))
        .overlay(alignment: .leading) {
          Capsule().fill(Color.accentColor)
            .frame(width: width * 0.4)
            .offset(x: offset * width)
        }
        .clipShape(Capsule())
    }
    .frame(height: 3)
    .onAppear {
      withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { offset = 0.6 }
    }
  }
}
