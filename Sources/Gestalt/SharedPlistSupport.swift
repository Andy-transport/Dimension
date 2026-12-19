// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 huamidev (GestaltX), adapted for Dimension.
// Minimal plist import validation (the GestaltX share-extension inbox is not
// integrated; Dimension imports through the system file picker instead).
import Foundation

struct SharedPlistError: LocalizedError {
    let key: String
    let retryable: Bool
    init(key: String, retryable: Bool = false) { self.key = key; self.retryable = retryable }
    var errorDescription: String? { NSLocalizedString(key, comment: "") }
}

enum SharedPlistInbox {
    static let maximumByteCount = 16 * 1024 * 1024

    static func validate(_ data: Data) throws {
        guard data.count <= maximumByteCount else {
            throw SharedPlistError(key: "Choose a plist smaller than 16 MB.")
        }
        guard let root = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              root["CacheExtra"] is [String: Any] else {
            throw SharedPlistError(key: "Choose a MobileGestalt plist with a CacheExtra dictionary.")
        }
    }

    /// Read a user-picked document with its security scope, size-capped and
    /// validated as a MobileGestalt plist before returning the bytes.
    static func readDocumentAsync(at url: URL) async throws -> Data {
        try Task.checkCancellation()
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let values = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard values.isRegularFile != false else {
            throw SharedPlistError(key: "The shared plist could not be read. Share it again.")
        }
        guard (values.fileSize ?? 0) <= maximumByteCount else {
            throw SharedPlistError(key: "Choose a plist smaller than 16 MB.")
        }
        var coordinationError: NSError?
        var result: Result<Data, Error>?
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &coordinationError) { readableURL in
            result = Result {
                let data = try Data(contentsOf: readableURL)
                try validate(data)
                return data
            }
        }
        if let coordinationError { throw coordinationError }
        guard let result else {
            throw SharedPlistError(key: "The shared plist could not be read. Share it again.")
        }
        return try result.get()
    }
}
