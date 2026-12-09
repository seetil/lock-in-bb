import LockInCore
import SwiftUI

/// Add a task to a period, optionally counting towards a task one level up.
struct AddTaskSheet: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @FocusState private var titleFocused: Bool

    /// Periods the task can go in (one, unless adding a step to a goal).
    private let choices: [Period]
    /// Set when adding a step from a goal: the link is fixed.
    private let fixedParent: TaskItem?
    @State private var title = ""
    @State private var periodIndex: Int
    @State private var parentId: String?

    /// Add from the main screen, for the period on screen.
    init(period: Period) {
        choices = [period]
        fixedParent = nil
        _periodIndex = State(initialValue: 0)
        _parentId = State(initialValue: nil)
    }

    /// Add a step to a goal: choose which of its days / weeks / months.
    init(parent: TaskItem, today: Day) {
        let periods = parent.period?.children ?? []
        choices = periods
        fixedParent = parent
        let todays = periods.firstIndex { $0.contains(today) } ?? 0
        _periodIndex = State(initialValue: todays)
        _parentId = State(initialValue: parent.id)
    }

    private var period: Period? { choices.indices.contains(periodIndex) ? choices[periodIndex] : nil }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What do you want to get done?", text: $title)
                        .focused($titleFocused)
                        .submitLabel(.done)
                        .onSubmit(save)
                }
                if let p = period {
                    Section("When") {
                        if choices.count > 1 {
                            Picker("\(p.level.title)", selection: $periodIndex) {
                                ForEach(choices.indices, id: \.self) { i in
                                    Text(choices[i].shortName).tag(i)
                                }
                            }
                        } else {
                            Text("\(p.title(today: store.today)) · \(p.dateText)").foregroundColor(Theme.text2)
                        }
                    }
                    if let parent = fixedParent {
                        Section("Counts towards") {
                            Text("→ \(parent.title)").foregroundColor(Theme.text)
                        }
                    } else if p.level.parent != nil {
                        let candidates = store.planner.parentCandidates(for: p)
                        Section {
                            Picker("Counts towards", selection: $parentId) {
                                Text("Nothing").tag(String?.none)
                                ForEach(candidates) { c in
                                    Text(c.title).tag(Optional(c.id))
                                }
                            }
                        } footer: {
                            if candidates.isEmpty, let up = p.level.parent {
                                Text("Add a \(up.rawValue) goal first if you want this to count towards one.")
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(fixedParent == nil ? "New \(choices.first?.level.rawValue ?? "") task" : "New step")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", action: save).disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { titleFocused = true }
        }
    }

    private func save() {
        guard let p = period, !title.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let ok = store.perform { try $0.add(title: title, in: p, parentId: parentId, today: store.today) }
        if ok { dismiss() }
    }
}

/// Edit a task's comment, or a goal's why.
struct CommentSheet: View {
    enum Mode { case comment, why }

    let task: TaskItem
    let mode: Mode
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var text: String

    init(task: TaskItem, mode: Mode) {
        self.task = task
        self.mode = mode
        _text = State(initialValue: mode == .comment ? task.comment : (task.why ?? ""))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(task.title).font(.barlow(17, .bold))
                }
                Section {
                    TextField(mode == .comment ? "Comment" : "Why does this matter to you?", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                } footer: {
                    if mode == .why {
                        Text("When it gets hard, this is what you’ll see. Make it personal.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(mode == .comment ? "Comment" : "Your why")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save", action: save) }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        let ok: Bool
        switch mode {
        case .comment: ok = store.perform { try $0.setComment(task.id, text) }
        case .why: ok = store.perform { try $0.setWhy(task.id, text) }
        }
        if ok { dismiss() }
    }
}
