import Foundation
import Supabase

struct ClockdErrorInfo: Sendable, Equatable {
    let code: String?
    let userMessage: String
    let isPermanent: Bool
}

enum PostgrestErrorMapper {
    static func map(_ error: Error, context: String = "") -> ClockdErrorInfo {
        if let pgError = error as? PostgrestError {
            return mapCode(pgError.code, message: pgError.message, context: context)
        }

        let nsError = error as NSError
        let message = error.localizedDescription

        // Inspect embedded Postgres codes if surfaced via message or userInfo
        for candidate in ["23505", "23514", "22023", "42501", "P0002"] {
            if message.contains(candidate) || "\(nsError.userInfo)".contains(candidate) {
                return mapCode(candidate, message: message, context: context)
            }
        }

        // Offline / network errors are retryable
        if nsError.domain == NSURLErrorDomain {
            return ClockdErrorInfo(
                code: "NETWORK",
                userMessage: "Offline or poor connection. Your workout is saved locally and will sync automatically.",
                isPermanent: false
            )
        }

        return ClockdErrorInfo(
            code: nil,
            userMessage: message,
            isPermanent: false
        )
    }

    static func mapCode(_ code: String?, message: String, context: String) -> ClockdErrorInfo {
        switch code {
        case "23505":
            if context.contains("username") {
                return ClockdErrorInfo(code: code, userMessage: "That username is already taken.", isPermanent: true)
            }
            if context.contains("session") {
                return ClockdErrorInfo(code: code, userMessage: "A workout session is already in progress.", isPermanent: true)
            }
            if context.contains("nudge") {
                return ClockdErrorInfo(code: code, userMessage: "Already nudged today.", isPermanent: true)
            }
            if context.contains("friend") {
                return ClockdErrorInfo(code: code, userMessage: "You are already friends or have a pending request.", isPermanent: true)
            }
            return ClockdErrorInfo(code: code, userMessage: "Duplicate entry already exists.", isPermanent: true)

        case "23514":
            return ClockdErrorInfo(
                code: code,
                userMessage: "Validation failed (\(message)). Check required photos, username format, or timer limits.",
                isPermanent: true
            )

        case "22023":
            return ClockdErrorInfo(
                code: code,
                userMessage: "Invalid time zone or cannot modify an already completed session.",
                isPermanent: true
            )

        case "42501":
            return ClockdErrorInfo(
                code: code,
                userMessage: "Permission denied by server policy. Please sign in again or review the item.",
                isPermanent: true
            )

        case "P0002":
            return ClockdErrorInfo(
                code: code,
                userMessage: "Invalid crew invite code.",
                isPermanent: true
            )

        default:
            return ClockdErrorInfo(
                code: code,
                userMessage: message.isEmpty ? "Unexpected server error." : message,
                isPermanent: false
            )
        }
    }
}
