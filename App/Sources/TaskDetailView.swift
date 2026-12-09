import LockInCore
import SwiftUI

/// One task or goal: the countdown, its why, its progress, its steps, what it counts towards, its comment.
struct TaskDetailView: View {
    let taskId: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var addingStep = false
    @State private var celebrating: TaskItem?
    @State private var editing: CommentSheet.Mode?
    @State private var renaming = false
    @State private var newTitle = ""
    @State private var deleting: TaskItem?

    var body: some View {
        if let task = store.planner.task(taskId) {
            content(task)
        } else {
            Text("This task has been deleted.").foregroundColor(Theme.text2)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.bg.ignoresSafeArea())
        }
    }

    private func content(_ task: TaskItem) -> some View {
        let steps = store.planner.children(of: task.id)
        let progress = store.planner.progress(of: task.id)
        let deep = store.planner.deepProgress(of: task.id)
        let isGoal = task.level != .day
        return List {
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text(kicker(task)).capsLabel(task.isDone ? Theme.accent : Theme.flame)
                    Text(task.title)
                        .font(.display(isGoal ? 52 : 44))
                        .textCase(.uppercase)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    statusButton(task).padding(.top, 6)
                }
                .padding(.vertical, 4)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))

            if isGoal {
                Section {
                    Button { editing = .why } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Your why").capsLabel()
                            if let why = task.why {
                                Text("“\(why)”").font(.barlow(20, .bold, relativeTo: .title3)).foregroundColor(Theme.text)
                                    .multilineTextAlignment(.leading)
                            } else {
                                Text("Add the reason this matters to you. It’s what you’ll see when it gets hard.")
                                    .font(.barlow(15, .medium)).foregroundColor(Theme.text2)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 6)
                    }
                    .accessibilityHint(task.why == nil ? "Adds your why" : "Edits your why")
                }
                .listRowBackground(Theme.surface)
            }

            Section {
                whenRow(task)
            } header: {
                Text("When").capsLabel()
            } footer: {
                if let pid = task.parentId, let parent = store.planner.task(pid) {
                    Text("Any \(task.level.rawValue) of “\(parent.title)”. To move it further, unlink it under Counts towards first.")
                        .foregroundColor(Theme.text2)
                } else if !steps.isEmpty {
                    Text("Steps outside the new dates stop counting towards it.").foregroundColor(Theme.text2)
                } else if task.length > 1 {
                    Text("It shows on every \(task.level.rawValue) it covers and is ticked off once.").foregroundColor(Theme.text2)
                }
            }
            .listRowBackground(Theme.surface)

            if let childLevel = task.level.child, progress.total > 0 {
                Section {
                    stats(task, progress: progress, childLevel: childLevel)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20))
            }

            if let childLevel = task.level.child {
                Section {
                    ForEach(steps) { s in
                        TaskRow(task: s, showsPeriod: true, showsParent: false, onToggle: { toggle(s) })
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) { deleting = s } label: { Label("Delete", systemImage: "trash") }
                            }
                    }
                    Button { addingStep = true } label: {
                        Label("Add a \(childLevel.rawValue) step", systemImage: "plus.circle.fill").font(.barlow(17, .bold))
                    }
                    .frame(minHeight: 44)
                } header: {
                    Text("The road").capsLabel()
                } footer: {
                    if steps.isEmpty {
                        Text("Break this into \(childLevel.rawValue) steps. Small wins add up.").foregroundColor(Theme.text2)
                    } else if deep.total > progress.total {
                        Text("\(deep.done) of \(deep.total) tasks done at every level below.").foregroundColor(Theme.text2)
                    }
                }
                .listRowBackground(Theme.surface)
            }

            if task.level.parent != nil {
                Section { parentRow(task) } header: { Text("Counts towards").capsLabel() }
                    .listRowBackground(Theme.surface)
            }

            Section {
                if task.comment.isEmpty {
                    Button("Add a comment") { editing = .comment }
                } else {
                    Text(task.comment).foregroundColor(Theme.text)
                    Button("Edit comment") { editing = .comment }
                }
            } header: { Text("Comment").capsLabel() }
            .listRowBackground(Theme.surface)

            Section {
                if !task.isDone, let p = task.period {
                    let current = Period(task.level, containing: store.today)
                    if p.end < current.start {
                        Button("Move to \(current.title(today: store.today).lowercased())") {
                            store.perform { try $0.move(task.id, to: current) }
                        }
                    }
                }
                if task.level == .day && !task.isDone && task.start == store.today.iso
                    && store.planner.oneThing(today: store.today)?.id != task.id {
                    Button("Make this today’s one thing") {
                        store.perform { try $0.setFocus(task.id, today: store.today) }
                    }
                }
                Button("Rename") {
                    newTitle = task.title
                    renaming = true
                }
                Button("Delete task", role: .destructive) { deleting = task }
            }
            .listRowBackground(Theme.surface)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(task.level.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $addingStep) { AddTaskSheet(parent: task, today: store.today) }
        .sheet(item: $editing) { mode in CommentSheet(task: task, mode: mode) }
        .fullScreenCover(item: $celebrating) { t in DoneView(taskId: t.id) }
        .alert("Rename task", isPresented: $renaming) {
            TextField("Name", text: $newTitle)
            Button("Save") { store.perform { try $0.rename(task.id, to: newTitle) } }
            Button("Cancel", role: .cancel) {}
        }
        .deleteDialog(for: $deleting) {
            if store.planner.task(taskId) == nil { dismiss() }
        }
    }

    /// Change which day, week, month or year a task is in. A step picks among its goal's periods, so it stays linked.
    @ViewBuilder
    private func whenRow(_ task: TaskItem) -> some View {
        if let p = task.period {
            if let pid = task.parentId, let parent = store.planner.task(pid), let pp = parent.period {
                let options = parent.childPeriods
                Picker(selection: Binding(get: { p }, set: { move(task, to: $0) })) {
                    ForEach(options, id: \.self) { o in
                        Text(o.shortName).tag(o)
                    }
                } label: {
                    Text(p.level.title)
                }
            } else if p.level == .day {
                DatePicker(selection: Binding(get: { p.start.localDate() },
                                              set: { move(task, to: Period(.day, containing: Day(date: $0))) }),
                           displayedComponents: .date) {
                    Text(p.title(today: store.today))
                }
            } else {
                HStack {
                    Button { move(task, to: p.shifted(by: -1)) } label: {
                        Image(systemName: "chevron.left").frame(width: 44, height: 44)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Previous \(p.level.rawValue)")
                    Spacer()
                    VStack(spacing: 2) {
                        Text(p.title(today: store.today)).font(.barlow(17, .bold))
                        if p.title(today: store.today) != p.dateText {
                            Text(p.dateText).font(.barlow(13)).foregroundColor(Theme.text2)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    Spacer()
                    Button { move(task, to: p.shifted(by: 1)) } label: {
                        Image(systemName: "chevron.right").frame(width: 44, height: 44)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Next \(p.level.rawValue)")
                }
            }
            Stepper(value: Binding(get: { task.length },
                                   set: { n in store.perform { try $0.setLength(task.id, n) } }),
                    in: 1...task.level.maxLength) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Lasts \(task.level.count(task.length))")
                    if task.length > 1 {
                        Text(task.whenText(today: store.today)).font(.barlow(13)).foregroundColor(Theme.text2)
                    }
                }
            }
        }
    }

    private func move(_ task: TaskItem, to p: Period) {
        guard task.period != p else { return }
        store.perform { try $0.move(task.id, to: p) }
    }

    /// "2026 goal · 142 days to go", "This week · 5 days to go", "Today", "Done Mon 7 Dec".
    private func kicker(_ task: TaskItem) -> String {
        guard let p = task.period else { return task.level.title }
        if task.length > 1 {
            let range = task.whenText(today: store.today)
            if task.isDone { return range }
            let left = task.daysLeft(today: store.today)
            return left == 0 ? "\(range) · time’s up" : left == 1 ? "\(range) · last day" : "\(range) · \(left) days to go"
        }
        let name: String
        switch task.level {
        case .day: name = p.title(today: store.today)
        case .week: name = "\(p.title(today: store.today)) goal"
        case .month: name = "\(p.start.monthYearText) goal"
        case .year: name = "\(p.start.year) goal"
        }
        if task.isDone { return name }
        guard task.level != .day else { return name == p.dateText ? name : "\(name) · \(p.dateText)" }
        let left = p.daysLeft(today: store.today)
        if left == 0 { return "\(name) · time’s up" }
        if left == 1 { return "\(name) · last day" }
        return "\(name) · \(left) days to go"
    }

    private func stats(_ task: TaskItem, progress: LockInCore.Progress, childLevel: Level) -> some View {
        HStack(spacing: 10) {
            tile("\(Int((progress.fraction * 100).rounded()))%", "of steps done", Theme.accent)
            tile("\(progress.done)/\(progress.total)", "\(childLevel.rawValue) steps", Theme.text)
            if !task.isDone, task.daysLeft(today: store.today) > 0 {
                tile("\(task.daysLeft(today: store.today))", "days left", Theme.flame)
            }
        }
    }

    private func tile(_ value: String, _ caption: String, _ colour: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.display(34)).foregroundColor(colour).lineLimit(1).minimumScaleFactor(0.6)
            Text(caption).font(.barlow(12, .medium)).foregroundColor(Theme.text2)
        }
        .card(padding: 14)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func statusButton(_ task: TaskItem) -> some View {
        if let done = task.completedOn.flatMap(Day.init(iso:)) {
            HStack {
                Label("Done \(done.weekdayText)", systemImage: "checkmark.circle.fill")
                    .font(.barlow(17, .bold)).foregroundColor(Theme.accent)
                Spacer()
                Button("Mark as not done") { store.perform { try $0.reopen(task.id) } }
                    .font(.barlow(14, .semibold)).buttonStyle(.borderless)
            }
        } else {
            let p = store.planner.progress(of: task.id)
            VStack(alignment: .leading, spacing: 8) {
                if p.isComplete {
                    Text("Every step is done. Finish it.").font(.barlow(15, .bold)).foregroundColor(Theme.accent)
                }
                Button { tick(task) } label: { Text("Tick it off") }
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
    }

    @ViewBuilder
    private func parentRow(_ task: TaskItem) -> some View {
        let candidates = task.period.map { store.planner.parentCandidates(for: $0, length: task.length) } ?? []
        if let pid = task.parentId, let parent = store.planner.task(pid) {
            NavigationLink {
                TaskDetailView(taskId: parent.id)
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(parent.title).font(.barlow(17, .bold)).foregroundColor(Theme.text)
                    let pp = store.planner.progress(of: parent.id)
                    ProgressBar(fraction: pp.fraction)
                    Text("\(pp.done) of \(pp.total) steps done").font(.barlow(13, .medium)).foregroundColor(Theme.text2)
                }
                .padding(.vertical, 4)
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
            tick(t)
        }
    }

    private func tick(_ t: TaskItem) {
        if store.complete(t.id) { celebrating = t }
    }
}

extension CommentSheet.Mode: Identifiable {
    var id: Self { self }
}
