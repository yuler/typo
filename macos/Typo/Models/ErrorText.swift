import Foundation
import TypoKit

/// User-facing wording for errors shown in the indicator, Quick Pick and Settings.
enum ErrorText {
  static func describe(_ error: Error) -> String {
    switch error {
    case let error as CliError:
      describe(error)
    case let error as RefineError:
      error.message
    default:
      error.localizedDescription
    }
  }

  static func describe(_ error: CliError) -> String {
    switch error {
    case let .missingCLI(message):
      message
    case let .nonZeroExit(code, message, _):
      switch code {
      case "unauthorized":
        String(localized: "Your session has ended. Sign in again.")
      case "rate_limited":
        String(localized: "Free limit reached. Sign in to keep going.")
      case "upgrade_required":
        String(localized: "Update the typo CLI to keep using it.")
      case "empty_selection":
        String(localized: "No text selected")
      case "network_error":
        String(localized: "Can't reach Typo Cloud. Check your connection.")
      default:
        message
      }
    case .decoding:
      String(localized: "The typo CLI sent an unexpected response.")
    case .cancelled:
      String(localized: "Cancelled")
    }
  }
}

enum RefineError: Error {
  case noSelection
  case emptyResult
  case needsAccessibility
  case needsCLI

  var message: String {
    switch self {
    case .noSelection: String(localized: "No text selected")
    case .emptyResult: String(localized: "Typo Cloud returned nothing")
    case .needsAccessibility: String(localized: "Allow Accessibility access first")
    case .needsCLI: String(localized: "Install the typo CLI first")
    }
  }
}
