import LockInCore
import SwiftUI

/// The main screen: tasks for a day, week, month or year.
struct PlannerView: View {
    @EnvironmentObject private var store: Store
    @State private var level: Level = .day
    /// Steps back (negative) or forward from the period containing today.
    @State private var offset = 0
    @State private var adding = false
    @State private var completing: TaskItem?
    @State private var deleting: TaskItem?
    @State private var showingSettings = false

    private var period: Period { Period(level, containing: store.today).shifted(by: offset) }

    var body: some View {
        let p = period
        let tasks = store.planner.tasks(in: p)
        let leftOver = offset == 0 ? store.planner.leftOver(before: p) : []
        List {
            Section {
                Picker("Show", selection: $level) {
                    ForEach(Level.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .onChange(of: level) { _ in offset = 0 }
                stepper(p)
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)

            if level == .day && offset == 0 {
                Section { CheckInCard(level: $level) }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
            }

            if !leftOver.isEmpty {
                Section {
                    ForEach(leftOver) { t in
                        TaskRow(task: t, showsPeriod: true, onToggle: { toggle(t) })
                            .swipeActions(edge: .leading) {
                                Button { move(t, to: p) } label: { Label("Move here", systemImage: "arrow.down.to.line") }
                                    .tint(Theme.accent)
                            }
                            .swipeActions(edge: .trailing) { deleteButton(t) }
                    }
                } header: {
                    Text("Still to do from before")
                } footer: {
                    Text("Swipe right to move one to \(p.title(today: store.today).lowercased()).")
                }
            }

            Section {
                if tasks.isEmpty {
                    Text(emptyText(p)).foregroundColor(Theme.text2).padding(.vertical, 8)
                }
                ForEach(tasks) { t in
                    TaskRow(task: t, onToggle: { toggle(t) })
                        .swipeActions(edge: .trailing) { deleteButton(t) }
                }
                Button { adding = true } label: {
                    Label("Add a \(level.rawValue) task", systemImage: "plus.circle.fill").font(.body.weight(.semibold))
                }
                .frame(minHeight: 44)
            } header: {
                if !tasks.isEmpty {
                    let s = store.planner.summary(of: p)
                    Text("\(s.done) of \(s.total) done")
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Lock in bb")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                    .accessibilityLabel("Settings and backup")
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { adding = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Add a task")
            }
        }
        .sheet(isPresented: $adding) { AddTaskSheet(period: p) }
        .sheet(item: $completing) { t in CommentSheet(task: t, mode: .complete) }
        .sheet(isPresented: $showingSettings) { SettingsView() }
        .deleteDialog(for: $deleting)
    }

    private func stepper(_ p: Period) -> some View {
        HStack {
            Button { offset -= 1 } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                .buttonStyle(.borderless)
                .accessibilityLabel("Previous \(level.rawValue)")
            Spacer()
            VStack(spacing: 2) {
                Text(p.title(today: store.today)).font(.title3.bold()).foregroundColor(Theme.text)
                Text(p.dateText).font(.footnote).foregroundColor(Theme.text2)
            }
            .accessibilityElement(children: .combine)
            Spacer()
            Button { offset += 1 } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                .buttonStyle(.borderless)
                .accessibilityLabel("Next \(level.rawValue)")
        }
        .overlay(alignment: .bottom) {
            if offset != 0 {
                Button("Back to \(Period(level, containing: store.today).title(today: store.today).lowercased())") { offset = 0 }
                    .font(.footnote.weight(.semibold))
                    .buttonStyle(.borderless)
                    .offset(y: 22)
            }
        }
        .padding(.bottom, offset != 0 ? 18 : 0)
    }

    private func emptyText(_ p: Period) -> String {
        switch level {
        case .day: return offset < 0 ? "Nothing was planned for this day." : "Nothing planned yet. What would make today a win?"
        case .week: return "No goals for this week yet."
        case .month: return "No goals for this month yet."
        case .year: return "No big goals for this year yet."
        }
    }

    private func toggle(_ t: TaskItem) {
        if t.isDone {
            store.perform { try $0.reopen(t.id) }
        } else {
            completing = t
        }
    }

    private func move(_ t: TaskItem, to p: Period) {
        store.perform { try $0.move(t.id, to: p) }
    }

    private func deleteButton(_ t: TaskItem) -> some View {
        Button(role: .destructive) { deleting = t } label: { Label("Delete", systemImage: "trash") }
    }
}

/// The morning check-in: how this week, month and year are going.
struct CheckInCard: View {
    @Binding var level: Level
    @EnvironmentObject private var store: Store

    var body: some View {
        HStack(spacing: 10) {
            ForEach([Level.week, .month, .year]) { l in
                let s = store.planner.summary(of: Period(l, containing: store.today))
                Button { level = l } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("This \(l.rawValue)").font(.caption.weight(.semibold)).foregroundColor(Theme.text2)
                        Text(s.total == 0 ? "–" : "\(s.done)/\(s.total)").font(.title3.bold()).foregroundColor(Theme.text)
                        ProgressBar(fraction: s.fraction, colour: l.colour)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.radiusControl, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(s.total == 0 ? "This \(l.rawValue): no goals" : "This \(l.rawValue): \(s.done) of \(s.total) done")
                .accessibilityHint("Shows this \(l.rawValue)")
            }
        }
    }
}

/// One task in a list: tick box, title, what it counts towards, and progress of its steps.
struct TaskRow: View {
    let task: TaskItem
    var showsPeriod = false
    var showsParent = true
    let onToggle: () -> Void
    @EnvironmentObject private var store: Store

    var body: some View {
        let progress = store.planner.progress(of: task.id)
        HStack(alignment: .top, spacing: 12) {
            Button(action: onToggle) {
                Image(systemName: task.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundColor(task.isDone ? Theme.positive : Theme.controlOff)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(task.isDone ? "Done. Tap to mark as not done." : "Tick off")

            NavigationLink {
                TaskDetailView(taskId: task.id)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(task.title)
                        .foregroundColor(task.isDone ? Theme.text2 : Theme.text)
                        .strikethrough(task.isDone, color: Theme.text2)
                    if showsPeriod, let p = task.period {
                        Text(p.title(today: store.today)).font(.footnote).foregroundColor(Theme.caution)
                    }
                    if showsParent, let pid = task.parentId, let parent = store.planner.task(pid) {
                        Label(parent.title, systemImage: "arrow.turn.right.up")
                            .font(.footnote).foregroundColor(parent.level.colour).lineLimit(1)
                    }
                    if progress.total > 0 {
                        HStack(spacing: 8) {
                            ProgressBar(fraction: progress.fraction, colour: task.level.colour)
                            Text("\(progress.done)/\(progress.total)").font(.footnote.monospacedDigit()).foregroundColor(Theme.text2)
                        }
                    }
                    if task.isDone && !task.comment.isEmpty {
                        Text("“\(task.comment)”").font(.footnote).italic().foregroundColor(Theme.text2).lineLimit(2)
                    }
                }
                .padding(.vertical, 2)
            }
        }
    }
}

struct ProgressBar: View {
    let fraction: Double
    var colour: Color = Theme.accent

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.fill)
                if fraction > 0.001 {
                    Capsule().fill(colour).frame(width: max(6, geo.size.width * min(1, fraction)))
                }
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Asks before deleting; a task with steps can be deleted with or without them.
    func deleteDialog(for task: Binding<TaskItem?>, onDeleted: @escaping () -> Void = {}) -> some View {
        modifier(DeleteDialog(task: task, onDeleted: onDeleted))
    }
}

private struct DeleteDialog: ViewModifier {
    @Binding var task: TaskItem?
    let onDeleted: () -> Void
    @EnvironmentObject private var store: Store

    func body(content: Content) -> some View {
        let steps = task.map { store.planner.descendants(of: $0.id).count } ?? 0
        content.confirmationDialog(task.map { "Delete “\($0.title)”?" } ?? "Delete?",
                                   isPresented: Binding(get: { task != nil }, set: { if !$0 { task = nil } }),
                                   titleVisibility: .visible) {
            if let t = task {
                if steps > 0 {
                    Button("Delete it and its \(steps) step\(steps == 1 ? "" : "s")", role: .destructive) {
                        if store.perform({ $0.delete(t.id, .withSteps) }) { onDeleted() }
                    }
                    Button("Delete it, keep the steps") {
                        if store.perform({ $0.delete(t.id, .keepSteps) }) { onDeleted() }
                    }
                } else {
                    Button("Delete", role: .destructive) {
                        if store.perform({ $0.delete(t.id, .withSteps) }) { onDeleted() }
                    }
                }
            }
        } message: {
            Text(steps > 0 ? "It has steps below it." : "This can't be undone.")
        }
    }
}
