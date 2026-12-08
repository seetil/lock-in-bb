import LockInCore
import SwiftUI

/// One task: its progress, its steps, what it counts towards, its comment.
struct TaskDetailView: View {
    let taskId: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var addingStep = false
    @State private var completing: TaskItem?
    @State private var editingComment = false
    @State private var renaming = false
    @State private var newTitle = ""
    @State private var deleting: TaskItem?

    var body: some View {
        if let task = store.planner.task(taskId) {
            content(task)
        } else {
            Text("This task has been deleted.").foregroundColor(Theme.text2)
        }
    }

    private func content(_ task: TaskItem) -> some View {
        let steps = store.planner.children(of: task.id)
        let progress = store.planner.progress(of: task.id)
        let deep = store.planner.deepProgress(of: task.id)
        return List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label(levelLine(task), systemImage: task.level.systemImage)
                        .font(.footnote.weight(.semibold)).foregroundColor(task.level.colour)
                    Text(task.title).font(.title2.bold()).foregroundColor(Theme.text)
                    statusButton(task)
                }
                .padding(.vertical, 4)
            }

            if let childLevel = task.level.child {
                Section {
                    if progress.total > 0 {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("\(progress.done) of \(progress.total) \(childLevel.rawValue) steps done")
                                    .font(.headline).foregroundColor(Theme.text)
                                Spacer()
                                Text("\(Int((progress.fraction * 100).rounded()))%").font(.headline.monospacedDigit())
                                    .foregroundColor(task.level.colour)
                            }
                            ProgressBar(fraction: progress.fraction, colour: task.level.colour)
                            if deep.total > progress.total {
                                Text("\(deep.done) of \(deep.total) tasks done at every level below")
                                    .font(.footnote).foregroundColor(Theme.text2)
                            }
                            if progress.isComplete && !task.isDone {
                                Text("Every step is done – tick this off too?").font(.footnote.weight(.semibold))
                                    .foregroundColor(Theme.positive)
                            }
                        }
                        .padding(.vertical, 4)
                        .accessibilityElement(children: .combine)
                    }
                    ForEach(steps) { s in
                        TaskRow(task: s, showsPeriod: true, showsParent: false, onToggle: { toggle(s) })
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) { deleting = s } label: { Label("Delete", systemImage: "trash") }
                            }
                    }
                    Button { addingStep = true } label: {
                        Label("Add a \(childLevel.rawValue) step", systemImage: "plus.circle.fill").font(.body.weight(.semibold))
                    }
                    .frame(minHeight: 44)
                } header: {
                    Text("Steps")
                } footer: {
                    if steps.isEmpty {
                        Text("Break this into \(childLevel.rawValue) tasks to track progress.")
                    }
                }
            }

            if task.level.parent != nil {
                Section("Counts towards") { parentRow(task) }
            }

            Section("Comment") {
                if task.comment.isEmpty {
                    Button("Add a comment") { editingComment = true }
                } else {
                    Text(task.comment).foregroundColor(Theme.text)
                    Button("Edit comment") { editingComment = true }
                }
            }

            Section {
                if !task.isDone, let p = task.period {
                    let current = Period(task.level, containing: store.today)
                    if p.end < current.start {
                        Button("Move to \(current.title(today: store.today).lowercased())") {
                            store.perform { try $0.move(task.id, to: current) }
                        }
                    }
                }
                Button("Rename") {
                    newTitle = task.title
                    renaming = true
                }
                Button("Delete task", role: .destructive) { deleting = task }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(task.level.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $addingStep) { AddTaskSheet(parent: task, today: store.today) }
        .sheet(item: $completing) { t in CommentSheet(task: t, mode: .complete) }
        .sheet(isPresented: $editingComment) { CommentSheet(task: task, mode: .edit) }
        .alert("Rename task", isPresented: $renaming) {
            TextField("Name", text: $newTitle)
            Button("Save") { store.perform { try $0.rename(task.id, to: newTitle) } }
            Button("Cancel", role: .cancel) {}
        }
        .deleteDialog(for: $deleting) {
            if store.planner.task(taskId) == nil { dismiss() }
        }
    }

    private func levelLine(_ task: TaskItem) -> String {
        guard let p = task.period else { return task.level.title }
        let title = p.title(today: store.today)
        return title == p.dateText ? title : "\(title) · \(p.dateText)"
    }

    @ViewBuilder
    private func statusButton(_ task: TaskItem) -> some View {
        if let done = task.completedOn.flatMap(Day.init(iso:)) {
            HStack {
                Label("Done \(done.weekdayText)", systemImage: "checkmark.circle.fill").foregroundColor(Theme.positive)
                Spacer()
                Button("Mark as not done") { store.perform { try $0.reopen(task.id) } }
                    .font(.footnote).buttonStyle(.borderless)
            }
        } else {
            Button { completing = task } label: {
                Label("Tick off", systemImage: "checkmark.circle").frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.top, 4)
        }
    }

    @ViewBuilder
    private func parentRow(_ task: TaskItem) -> some View {
        let candidates = task.period.map { store.planner.parentCandidates(for: $0) } ?? []
        if let pid = task.parentId, let parent = store.planner.task(pid) {
            NavigationLink {
                TaskDetailView(taskId: parent.id)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(parent.title).foregroundColor(Theme.text)
                    let pp = store.planner.progress(of: parent.id)
                    Text("\(pp.done) of \(pp.total) steps done").font(.footnote).foregroundColor(Theme.text2)
                }
            }
        } else {
            Text("Not linked to a \(task.level.parent?.rawValue ?? "") goal").foregroundColor(Theme.text2)
        }
        if !candidates.isEmpty {
            Menu(task.parentId == nil ? "Link to a goal" : "Change") {
                ForEach(candidates) { c in
                    Button(c.title) { store.perform { try $0.setParent(task.id, to: c.id) } }
                }
                if task.parentId != nil {
                    Button("Unlink", role: .destructive) { store.perform { try $0.setParent(task.id, to: nil) } }
                }
            }
        }
    }

    private func toggle(_ t: TaskItem) {
        if t.isDone {
            store.perform { try $0.reopen(t.id) }
        } else {
            completing = t
        }
    }
}
