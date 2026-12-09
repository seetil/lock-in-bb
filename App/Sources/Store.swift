import Foundation
import LockInCore
import SwiftUI
import UIKit

/// Holds the tasks, saves after every change, and reports problems.
@MainActor
final class Store: ObservableObject {
    @Published private(set) var planner = Planner()
    @Published private(set) var today: Day = Day(date: Date())
    /// Set when the saved file couldn't be read; nothing is saved over it until the user decides.
    @Published private(set) var loadFailure: String?
    @Published var lastError: String?

    private let storage: Storage

    init(storage: Storage = Storage()) {
        self.storage = storage
        load()
    }

    func load() {
        do {
            planner = try storage.load() ?? Planner()
            loadFailure = nil
        } catch {
            loadFailure = (error as? PlannerError)?.message ?? "The saved file couldn't be read."
        }
    }

    func refreshToday() {
        let now = Day(date: Date())
        if now != today { today = now }
    }

    /// Applies a change and saves it. Returns false (and shows the problem) if the change or the save failed;
    /// then nothing changes.
    @discardableResult
    func perform(_ change: (inout Planner) throws -> Void) -> Bool {
        guard loadFailure == nil else { return false }
        var copy = planner
        do {
            try change(&copy)
            try storage.save(copy)
            planner = copy
            return true
        } catch let e as PlannerError {
            lastError = e.message
        } catch {
            lastError = "Your change couldn't be saved. Try again."
        }
        return false
    }

    /// Ticks a task off today, with a success buzz. Returns false if it couldn't be saved.
    @discardableResult
    func complete(_ id: String) -> Bool {
        let ok = perform { try $0.complete(id, on: today) }
        if ok { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        return ok
    }

    /// Replaces everything with a restored backup.
    func restore(_ restored: Planner) {
        do {
            try storage.save(restored)
            planner = restored
            loadFailure = nil
        } catch {
            lastError = "The backup couldn't be saved on this iPhone."
        }
    }

    func eraseAll() {
        storage.erase()
        planner = Planner()
        loadFailure = nil
    }

    func backupData() -> Data? {
        do { return try PlannerCodec.encode(planner) } catch {
            lastError = "The backup couldn't be made."
            return nil
        }
    }
}

/// One JSON file in the app's private folder, protected while the iPhone is locked.
/// It's included in the iPhone's own (iCloud or computer) backup, so a new phone gets your tasks back.
struct Storage {
    var directory: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("LockInBB", isDirectory: true)

    private var fileURL: URL { directory.appendingPathComponent("tasks.json") }

    func load() throws -> Planner? {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        return try PlannerCodec.decode(try Data(contentsOf: fileURL))
    }

    func save(_ planner: Planner) throws {
        let data = try PlannerCodec.encode(planner)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func erase() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
