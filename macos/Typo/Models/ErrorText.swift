import Foundation
import TypoKit

/// User-facing wording for errors shown in the indicator, Quick Pick and Settings.
enum ErrorText {
  static func describe(_ error: Error) -> String {
    switch error {
    case let error as APIError:
      describe(error)
    case let error as RefineError:
      error.message
    default:
      error.localizedDescription
    }
  }

  static func describe(_ error: APIError) -> String {
    switch error {
    case .unauthorized:
      String(localized: "Your session has ended. Sign in again.")
    case .rateLimited:
      String(localized: "Free limit reached. Sign in to keep going.")
    case let .upgradeRequired(minimum):
      upgradeMessage(minimum)
    case let .server(_, message):
      message ?? String(localized: "Typo Cloud returned an error.")
    case .transport:
      String(localized: "Can't reach Typo Cloud. Check your connection.")
    case .decoding:
      String(localized: "Typo Cloud sent an unexpected response.")
    }
  }

  private static func upgradeMessage(_ minimum: String?) -> String {
    guard let minimum else { return String(localized: "Update typo to keep using it.") }
    return String(localized: "Update typo to \(minimum) or later.")
  }
}

enum RefineError: Error {
  case noSelection
  case emptyResult
  case needsAccessibility

  var message: String {
    switch self {
    case .noSelection: String(localized: "No text selected")
    case .emptyResult: String(localized: "Typo Cloud returned nothing")
    case .needsAccessibility: String(localized: "Allow Accessibility access first")
    }
  }
}
