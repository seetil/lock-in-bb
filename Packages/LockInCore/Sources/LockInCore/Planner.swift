import Foundation

/// A to-do. It belongs to one day, week, month or year, and can be a step towards a task one level up
/// (a day task towards a week task, a week task towards a month task, a month task towards a year task).
public struct TaskItem: Codable, Equatable, Identifiable {
    public var id: String
    public var title: String
    public var level: Level
    /// ISO date the task's period starts on (a Monday for weeks, the 1st for months, 1 January for years).
    public var start: String
    /// The task one level up that this one counts towards.
    public var parentId: String?
    /// ISO date it was ticked off, or nil while it's still to do.
    public var completedOn: String?
    /// Optional note written when it was ticked off (or later).
    public var comment: String
    /// ISO date it was added.
    public var createdOn: String
    /// Goals only: the reason it matters ("To prove to myself I finish what I start").
    /// Optional, so files saved before it existed still load.
    public var why: String?
    /// How many periods it lasts when more than one (a 3-day task, a 2-month goal). Nil means one.
    public var span: Int?

    public init(id: String, title: String, level: Level, start: String, parentId: String? = nil,
                completedOn: String? = nil, comment: String = "", createdOn: String, why: String? = nil,
                span: Int? = nil) {
        self.id = id
        self.title = title
        self.level = level
        self.start = start
        self.parentId = parentId
        self.completedOn = completedOn
        self.comment = comment
        self.createdOn = createdOn
        self.why = why
        self.span = span
    }

    public var isDone: Bool { completedOn != nil }

    /// Its first period. Nil only if the stored date is unreadable (validation rejects such documents).
    public var period: Period? { Day(iso: start).map { Period(level, containing: $0) } }
}

/// How many of a task's steps are done.
public struct Progress: Equatable {
    public let done: Int
    public let total: Int

    public init(done: Int, total: Int) {
        self.done = done
        self.total = total
    }

    public var fraction: Double { total > 0 ? Double(done) / Double(total) : 0 }
    public var isComplete: Bool { total > 0 && done == total }
}

public struct PlannerError: Error, Equatable, CustomStringConvertible {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var description: String { message }
}

/// Every task, saved as one file. All changes go through the methods below so the links between
/// tasks always stay valid.
public struct Planner: Codable, Equatable {
    public static let currentVersion = 1
    public static let maxTasks = 20_000
    public static let maxTitleLength = 200
    public static let maxCommentLength = 2_000
    public static let maxWhyLength = 300

    public var version: Int
    /// In the order they were added.
    public private(set) var tasks: [TaskItem]
    /// The day task chosen as "the one thing" for a day. Optional, so older files still load.
    public internal(set) var focus: Focus?

    public init(tasks: [TaskItem] = []) {
        version = Planner.currentVersion
        self.tasks = tasks
    }

    // MARK: - Reading

    public func task(_ id: String) -> TaskItem? { tasks.first { $0.id == id } }

    /// Tasks of this period, including longer ones that cover it: still to do first, then done,
    /// each in the order they were added.
    public func tasks(in period: Period) -> [TaskItem] {
        let here = tasks.filter { $0.covers(period) }
        return here.filter { !$0.isDone } + here.filter(\.isDone)
    }

    /// Direct steps of a task: still to do first, then done.
    public func children(of id: String) -> [TaskItem] {
        let kids = tasks.filter { $0.parentId == id }
        let sorted = kids.sorted { a, b in
            if a.isDone != b.isDone { return !a.isDone }
            return (a.start, index(of: a.id) ?? 0) < (b.start, index(of: b.id) ?? 0)
        }
        return sorted
    }

    /// Every task below this one: its steps, their steps, and so on.
    public func descendants(of id: String) -> [TaskItem] {
        var result: [TaskItem] = []
        var queue = [id]
        var seen: Set<String> = [id]
        while !queue.isEmpty {
            let current = queue.removeFirst()
            for kid in tasks where kid.parentId == current && !seen.contains(kid.id) {
                seen.insert(kid.id)
                result.append(kid)
                queue.append(kid.id)
            }
        }
        return result
    }

    /// Done / total of the direct steps ("3 of 5 weeks done").
    public func progress(of id: String) -> Progress {
        let kids = tasks.filter { $0.parentId == id }
        return Progress(done: kids.filter(\.isDone).count, total: kids.count)
    }

    /// Done / total of every task below this one, all the way down to days.
    public func deepProgress(of id: String) -> Progress {
        let all = descendants(of: id)
        return Progress(done: all.filter(\.isDone).count, total: all.count)
    }

    /// The chain of parents above a task, nearest first.
    public func ancestors(of id: String) -> [TaskItem] {
        var result: [TaskItem] = []
        var current = task(id)?.parentId
        while let pid = current, let p = task(pid), !result.contains(where: { $0.id == pid }) {
            result.append(p)
            current = p.parentId
        }
        return result
    }

    /// Tasks a new task starting in `period` and lasting `length` periods could count towards:
    /// tasks one level up that share at least one day with it.
    public func parentCandidates(for period: Period, length: Int = 1) -> [TaskItem] {
        guard let up = period.level.parent else { return [] }
        let last = period.shifted(by: max(1, length) - 1)
        return tasks.filter { t in
            t.level == up && t.touches(from: period.start, to: last.end)
        }
    }

    /// Unfinished tasks at this level from periods that ended before `period` started, oldest first.
    public func leftOver(before period: Period) -> [TaskItem] {
        tasks.filter { t in
            guard t.level == period.level, !t.isDone, let last = t.lastPeriod else { return false }
            return last.end < period.start
        }
        .sorted { ($0.start, index(of: $0.id) ?? 0) < ($1.start, index(of: $1.id) ?? 0) }
    }

    /// Done / total of the tasks in a period.
    public func summary(of period: Period) -> Progress {
        let here = tasks(in: period)
        return Progress(done: here.filter(\.isDone).count, total: here.count)
    }

    // MARK: - Changing

    /// Adds a task and returns it.
    @discardableResult
    public mutating func add(title: String, in period: Period, length: Int = 1, parentId: String? = nil,
                             id: String = UUID().uuidString, today: Day) throws -> TaskItem {
        let clean = try Planner.cleanTitle(title)
        guard task(id) == nil else { throw PlannerError("That task already exists.") }
        guard tasks.count < Planner.maxTasks else { throw PlannerError("There are too many tasks. Delete some old ones first.") }
        try Planner.checkLength(length, period.level)
        let t = TaskItem(id: id, title: clean, level: period.level, start: period.start.iso, parentId: parentId,
                         createdOn: today.iso, span: length > 1 ? length : nil)
        if let pid = parentId { try checkParent(pid, for: t) }
        tasks.append(t)
        return t
    }

    /// Ticks a task off, with an optional comment (an empty one keeps any comment already there).
    public mutating func complete(_ id: String, on day: Day, comment: String = "") throws {
        let i = try indexOrThrow(id)
        let note = try Planner.cleanComment(comment)
        tasks[i].completedOn = day.iso
        if !note.isEmpty { tasks[i].comment = note }
    }

    /// Marks a task as still to do. Its comment is kept.
    public mutating func reopen(_ id: String) throws {
        let i = try indexOrThrow(id)
        tasks[i].completedOn = nil
    }

    public mutating func setComment(_ id: String, _ comment: String) throws {
        let i = try indexOrThrow(id)
        tasks[i].comment = try Planner.cleanComment(comment)
    }

    /// Sets a goal's why. Empty text removes it. Day tasks don't have one.
    public mutating func setWhy(_ id: String, _ why: String) throws {
        let i = try indexOrThrow(id)
        guard tasks[i].level != .day else { throw PlannerError("Only week, month and year goals have a why.") }
        let t = why.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count <= Planner.maxWhyLength else { throw PlannerError("That's too long (\(Planner.maxWhyLength) characters at most).") }
        tasks[i].why = t.isEmpty ? nil : t
    }

    public mutating func rename(_ id: String, to title: String) throws {
        let i = try indexOrThrow(id)
        tasks[i].title = try Planner.cleanTitle(title)
    }

    /// Links a task to a parent one level up, or unlinks it (nil).
    public mutating func setParent(_ id: String, to parentId: String?) throws {
        let i = try indexOrThrow(id)
        if let pid = parentId {
            try checkParent(pid, for: tasks[i])
        }
        tasks[i].parentId = parentId
    }

    /// Moves a task to another period of the same level (e.g. an unfinished day task to today).
    /// If its parent no longer overlaps, the link to the parent is removed; the same for its own steps.
    public mutating func move(_ id: String, to period: Period) throws {
        let i = try indexOrThrow(id)
        guard tasks[i].level == period.level else { throw PlannerError("A task can only move to another \(tasks[i].level.rawValue).") }
        tasks[i].start = period.start.iso
        unlinkWhatNoLongerFits(i)
    }

    /// Changes how many periods a task lasts. Links to a goal or steps that no longer share a day are removed.
    public mutating func setLength(_ id: String, _ length: Int) throws {
        let i = try indexOrThrow(id)
        try Planner.checkLength(length, tasks[i].level)
        tasks[i].span = length > 1 ? length : nil
        unlinkWhatNoLongerFits(i)
    }

    private mutating func unlinkWhatNoLongerFits(_ i: Int) {
        let t = tasks[i]
        if let pid = t.parentId, task(pid)?.touches(t) != true {
            tasks[i].parentId = nil
        }
        for k in tasks.indices where tasks[k].parentId == t.id {
            if !tasks[k].touches(t) { tasks[k].parentId = nil }
        }
    }

    /// Adds every task from a plan file (any Lock in bb file) to the tasks already here. Each gets a new id so
    /// nothing clashes, and links between the plan's tasks are kept. Ticks, comments and the plan's own
    /// "one thing" are not carried over. Returns how many tasks were added.
    @discardableResult
    public mutating func importPlan(_ plan: Planner, makeId: () -> String = { UUID().uuidString }) throws -> Int {
        guard tasks.count + plan.tasks.count <= Planner.maxTasks else {
            throw PlannerError("That would be too many tasks. Delete some old ones first.")
        }
        var used = Set(tasks.map(\.id))
        var newId: [String: String] = [:]
        for t in plan.tasks {
            var id = makeId()
            while used.contains(id) { id = makeId() }
            used.insert(id)
            newId[t.id] = id
        }
        var copy = self
        for t in plan.tasks {
            var c = t
            c.id = newId[t.id] ?? t.id
            c.parentId = t.parentId.flatMap { newId[$0] }
            c.completedOn = nil
            c.comment = ""
            copy.tasks.append(c)
        }
        try copy.validate()
        self = copy
        return plan.tasks.count
    }

    public enum DeleteMode {
        /// Delete the task and every task below it.
        case withSteps
        /// Delete only the task; its steps stay, no longer linked to anything.
        case keepSteps
    }

    /// Deletes a task. Returns how many tasks were deleted.
    @discardableResult
    public mutating func delete(_ id: String, _ mode: DeleteMode) -> Int {
        guard task(id) != nil else { return 0 }
        switch mode {
        case .withSteps:
            let gone = Set(descendants(of: id).map(\.id)).union([id])
            tasks.removeAll { gone.contains($0.id) }
            if let f = focus, gone.contains(f.taskId) { focus = nil }
            return gone.count
        case .keepSteps:
            tasks.removeAll { $0.id == id }
            for k in tasks.indices where tasks[k].parentId == id { tasks[k].parentId = nil }
            if focus?.taskId == id { focus = nil }
            return 1
        }
    }

    // MARK: - Checks

    /// Throws if the document can't be trusted: run on every load and save.
    public func validate() throws {
        guard version == Planner.currentVersion else {
            throw PlannerError(version > Planner.currentVersion
                ? "This was saved by a newer version of Lock in bb. Update the app first."
                : "This file isn't from Lock in bb.")
        }
        guard tasks.count <= Planner.maxTasks else { throw PlannerError("There are too many tasks.") }
        var byId: [String: TaskItem] = [:]
        for t in tasks {
            guard !t.id.isEmpty, t.id.count <= 64, !Planner.hasControlCharacters(t.id) else { throw PlannerError("A task has an invalid id.") }
            guard byId[t.id] == nil else { throw PlannerError("Two tasks have the same id.") }
            byId[t.id] = t
            guard (try? Planner.cleanTitle(t.title)) == t.title else { throw PlannerError("A task has an invalid title.") }
            guard t.comment.count <= Planner.maxCommentLength else { throw PlannerError("A comment is too long.") }
            if let w = t.why {
                guard t.level != .day, !w.isEmpty, w.count <= Planner.maxWhyLength else { throw PlannerError("A goal has an invalid why.") }
            }
            guard let p = t.period, p.start.iso == t.start else { throw PlannerError("A task has an invalid date.") }
            if let n = t.span { guard (2...t.level.maxLength).contains(n) else { throw PlannerError("A task has an invalid length.") } }
            guard Day(iso: t.createdOn) != nil else { throw PlannerError("A task has an invalid date.") }
            if let c = t.completedOn { guard Day(iso: c) != nil else { throw PlannerError("A task has an invalid date.") } }
        }
        if let f = focus {
            guard Day(iso: f.day) != nil, !f.taskId.isEmpty, f.taskId.count <= 64 else { throw PlannerError("The one thing is invalid.") }
        }
        for t in tasks {
            guard let pid = t.parentId else { continue }
            guard let parent = byId[pid], parent.level == t.level.parent, parent.touches(t) else {
                throw PlannerError("A task is linked to a parent that doesn't fit.")
            }
        }
    }

    private func checkParent(_ pid: String, for t: TaskItem) throws {
        guard let parent = task(pid) else { throw PlannerError("The task you chose to link to has gone.") }
        guard parent.level == t.level.parent else {
            throw PlannerError("A \(t.level.rawValue) task can only count towards a \(t.level.parent?.rawValue ?? "nothing") task.")
        }
        guard parent.touches(t) else {
            throw PlannerError("“\(parent.title)” is for a different \(parent.level.rawValue).")
        }
    }

    private func index(of id: String) -> Int? { tasks.firstIndex { $0.id == id } }

    private func indexOrThrow(_ id: String) throws -> Int {
        guard let i = index(of: id) else { throw PlannerError("That task has gone.") }
        return i
    }

    static func checkLength(_ length: Int, _ level: Level) throws {
        guard (1...level.maxLength).contains(length) else {
            throw PlannerError("A \(level.rawValue) task can last 1 to \(level.maxLength) \(level.rawValue)s.")
        }
    }

    static func cleanTitle(_ s: String) throws -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { throw PlannerError("Give the task a name.") }
        guard t.count <= maxTitleLength else { throw PlannerError("That name is too long (\(maxTitleLength) characters at most).") }
        guard !hasControlCharacters(t) else { throw PlannerError("That name has characters that can't be used.") }
        return t
    }

    static func cleanComment(_ s: String) throws -> String {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count <= maxCommentLength else { throw PlannerError("That comment is too long (\(maxCommentLength) characters at most).") }
        return t
    }

    static func hasControlCharacters(_ s: String) -> Bool {
        s.unicodeScalars.contains { $0.properties.generalCategory == .control }
    }
}

/// Reads and writes the saved file.
public enum PlannerCodec {
    public static let maxFileBytes = 20 * 1024 * 1024

    public static func encode(_ planner: Planner) throws -> Data {
        try planner.validate()
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        return try e.encode(planner)
    }

    public static func decode(_ data: Data) throws -> Planner {
        guard data.count <= maxFileBytes else { throw PlannerError("The file is too big.") }
        let planner: Planner
        do { planner = try JSONDecoder().decode(Planner.self, from: data) } catch {
            throw PlannerError("This isn't a Lock in bb file, or it's damaged.")
        }
        try planner.validate()
        return planner
    }
}
