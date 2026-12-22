import Foundation
import Supabase

struct ClockdErrorInfo: Sendable, Equatable {
    let code: String?
    let userMessage: String
    let isPermanent: Bool
}

enum PostgrestErrorMapper {
    static func map(_ error: Error, context: String = "") -> ClockdErrorInfo {
        // 1. Network / transport errors are always retryable.
        if isNetworkError(error) {
            return ClockdErrorInfo(
                code: "NETWORK",
                userMessage: "Offline or poor connection. Your workout is saved locally and will sync automatically.",
                isPermanent: false
            )
        }

        // 2. PostgREST / Postgres errors: codes starting with 22, 23, 42, or P0 are permanent.
        if let pgError = error as? PostgrestError {
            let mapped = mapPostgresError(code: pgError.code, message: pgError.message, context: context)
            if mapped.isPermanent,
               !isPermanentPostgresCode(pgError.code),
               let httpStatus = extractHTTPStatusCode(from: pgError),
               httpStatus == 429 || (500...599).contains(httpStatus)
            {
                return ClockdErrorInfo(
                    code: "HTTP_\(httpStatus)",
                    userMessage: "Server temporarily unavailable (\(httpStatus)). Will retry automatically.",
                    isPermanent: false
                )
            }
            return mapped
        }

        // 3. Storage errors: 4xx (except 429) are permanent; 5xx and 429 are retryable.
        if let storageError = error as? StorageError {
            return mapStorageError(storageError)
        }

        // 4. Generic HTTP status check (retry only 5xx and 429).
        if let statusCode = extractHTTPStatusCode(from: error) {
            if statusCode == 429 || (500...599).contains(statusCode) {
                return ClockdErrorInfo(
                    code: "HTTP_\(statusCode)",
                    userMessage: "Server temporarily unavailable (\(statusCode)). Will retry automatically.",
                    isPermanent: false
                )
            }
            return ClockdErrorInfo(
                code: "HTTP_\(statusCode)",
                userMessage: error.localizedDescription,
                isPermanent: true
            )
        }

        // 5. Fallback: inspect embedded Postgres SQLSTATE codes in message.
        let message = error.localizedDescription
        if let embeddedCode = extractPostgresCode(from: message) {
            return mapPostgresError(code: embeddedCode, message: message, context: context)
        }

        // Only retry network errors, 5xx, and 429; everything else is treated as permanent.
        return ClockdErrorInfo(
            code: nil,
            userMessage: message.isEmpty ? "Operation rejected and cannot be retried automatically." : message,
            isPermanent: true
        )
    }

    static func isPermanentPostgresCode(_ code: String?) -> Bool {
        guard let code else { return false }
        return code.hasPrefix("22")
            || code.hasPrefix("23")
            || code.hasPrefix("42")
            || code.hasPrefix("P0")
    }

    private static func mapPostgresError(code: String?, message: String, context: String) -> ClockdErrorInfo {
        if let code, isPermanentPostgresCode(code) {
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
                    userMessage: message.isEmpty ? "Database rejected change (\(code))." : "\(message) (\(code))",
                    isPermanent: true
                )
            }
        }

        if let statusCode = extractStatusCode(from: message),
           statusCode == 429 || (500...599).contains(statusCode)
        {
            return ClockdErrorInfo(
                code: "HTTP_\(statusCode)",
                userMessage: "Server busy (\(statusCode)). Will retry automatically.",
                isPermanent: false
            )
        }

        return ClockdErrorInfo(
            code: code,
            userMessage: message.isEmpty ? "Database error." : message,
            isPermanent: true
        )
    }

    private static func mapStorageError(_ error: StorageError) -> ClockdErrorInfo {
        let statusInt = error.statusCode.flatMap(Int.init) ?? extractHTTPStatusCode(from: error)
        if let statusInt {
            if statusInt == 429 || (500...599).contains(statusInt) {
                return ClockdErrorInfo(
                    code: "STORAGE_\(statusInt)",
                    userMessage: "Storage temporarily unavailable (\(statusInt)). Will retry automatically.",
                    isPermanent: false
                )
            }
            if (400...499).contains(statusInt) {
                return ClockdErrorInfo(
                    code: "STORAGE_\(statusInt)",
                    userMessage: error.message.isEmpty ? "Storage rejected upload (\(statusInt))." : error.message,
                    isPermanent: true
                )
            }
        }

        return ClockdErrorInfo(
            code: error.statusCode.map { "STORAGE_\($0)" } ?? "STORAGE_ERROR",
            userMessage: error.message.isEmpty ? "Storage upload failed." : error.message,
            isPermanent: true
        )
    }

    private static func isNetworkError(_ error: Error) -> Bool {
        if error is URLError { return true }
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain || nsError.domain == NSPOSIXErrorDomain {
            return true
        }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? Error {
            return isNetworkError(underlying)
        }
        // Check reflected underlyingError on SDK error wrappers
        for child in Mirror(reflecting: error).children where child.label == "underlyingError" {
            if let wrapped = child.value as? Error, isNetworkError(wrapped) {
                return true
            }
        }
        return false
    }

    private static func extractHTTPStatusCode(from error: Error) -> Int? {
        for child in Mirror(reflecting: error).children {
            if child.label == "statusCode" {
                if let intVal = child.value as? Int { return intVal }
                if let strVal = child.value as? String, let intVal = Int(strVal) { return intVal }
            }
            if child.label == "response", let httpResp = child.value as? HTTPURLResponse {
                return httpResp.statusCode
            }
            if child.label == "serverError" {
                for sub in Mirror(reflecting: child.value).children where sub.label == "statusCode" {
                    if let intVal = sub.value as? Int { return intVal }
                    if let strVal = sub.value as? String, let intVal = Int(strVal) { return intVal }
                }
            }
        }
        return nil
    }

    private static func extractStatusCode(from text: String) -> Int? {
        let pattern = #"\b(429|5\d{2})\b"#
        guard let range = text.range(of: pattern, options: .regularExpression) else { return nil }
        return Int(text[range])
    }

    private static func extractPostgresCode(from text: String) -> String? {
        let pattern = #"\b((?:22|23|42|P0)[0-9A-Z]{3})\b"#
        guard let range = text.range(of: pattern, options: .regularExpression) else { return nil }
        return String(text[range])
    }
}
