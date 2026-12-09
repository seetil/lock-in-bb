import LockInCore
import SwiftUI

/// The main screen: tasks for a day, week, month or year, with the streak, the one thing and the pace on top.
struct PlannerView: View {
    @EnvironmentObject private var store: Store
    @State private var level: Level = .day
    /// Steps back (negative) or forward from the period containing today.
    @State private var steps = 0
    @State private var adding = false
    /// The task just ticked off: shows the full-screen DONE.
    @State private var celebrating: TaskItem?
    @State private var deleting: TaskItem?
    @State private var showingSettings = false

    private var period: Period { Period(level, containing: store.today).shifted(by: steps) }

    var body: some View {
        let p = period
        let tasks = store.planner.tasks(in: p)
        let leftOver = steps == 0 ? store.planner.leftOver(before: p) : []
        let isToday = level == .day && steps == 0
        let oneThing = isToday ? store.planner.oneThing(today: store.today) : nil
        List {
            Section {
                VStack(alignment: .leading, spacing: 16) {
                    TopBar()
                    LevelTabs(level: $level)
                    PeriodHeader(period: p, steps: $steps)
                }
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 4, trailing: 20))

            if isToday {
                Section {
                    ChainCard()
                    if let t = oneThing {
                        OneThingCard(task: t, onTick: { tick(t) })
                    }
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
            } else if steps == 0 {
                Section { PaceCard(period: p) }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: 20, bottom: 6, trailing: 20))
            }

            if !leftOver.isEmpty {
                Section {
                    ForEach(leftOver) { t in
                        TaskRow(task: t, showsPeriod: true, onToggle: { toggle(t) })
                            .swipeActions(edge: .leading) {
                                Button { move(t, to: p) } label: { Label("Move here", systemImage: "arrow.down.to.line") }
                                    .tint(Theme.flame)
                            }
                            .swipeActions(edge: .trailing) { deleteButton(t) }
                    }
                } header: {
                    Text("Still to do from before").capsLabel(Theme.flame)
                } footer: {
                    Text("Swipe right to move one to \(p.title(today: store.today).lowercased()).").foregroundColor(Theme.text2)
                }
                .listRowBackground(Theme.surface)
            }

            Section {
                if tasks.isEmpty {
                    Text(emptyText).foregroundColor(Theme.text2).padding(.vertical, 8)
                }
                ForEach(tasks) { t in
                    TaskRow(task: t, inPeriod: p, onToggle: { toggle(t) })
                        .swipeActions(edge: .trailing) { deleteButton(t) }
                        .contextMenu {
                            if isToday && !t.isDone && oneThing?.id != t.id {
                                Button { store.perform { try $0.setFocus(t.id, today: store.today) } } label: {
                                    Label("Make this the one thing", systemImage: "scope")
                                }
                            }
                        }
                }
                Button { adding = true } label: {
                    Label("Add a \(level.rawValue) \(level == .day ? "task" : "goal")", systemImage: "plus.circle.fill")
                        .font(.barlow(17, .bold))
                }
                .frame(minHeight: 44)
            } header: {
                HStack {
                    Text(isToday ? "Today" : "\(level.title) goals").capsLabel()
                    Spacer()
                    if !tasks.isEmpty {
                        let s = store.planner.summary(of: p)
                        (Text("\(s.done)").foregroundColor(Theme.text) + Text("/\(s.total) done").foregroundColor(Theme.text2))
                            .font(.barlow(15, .extrabold))
                    }
                }
            }
            .listRowBackground(Theme.surface)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("")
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
        .onChange(of: level) { _ in steps = 0 }
        .sheet(isPresented: $adding) { AddTaskSheet(period: p) }
        .sheet(isPresented: $showingSettings) { SettingsView() }
        .fullScreenCover(item: $celebrating) { t in DoneView(taskId: t.id) }
        .deleteDialog(for: $deleting)
    }

    private var emptyText: String {
        switch level {
        case .day: return steps < 0 ? "Nothing was planned for this day." : "Nothing planned. What’s the one thing that would make it a win?"
        case .week: return "No goals for this week yet. Set one and go get it."
        case .month: return "No goals for this month yet."
        case .year: return "No big goals for this year yet. Dream big."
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

    private func move(_ t: TaskItem, to p: Period) {
        store.perform { try $0.move(t.id, to: p) }
    }

    private func deleteButton(_ t: TaskItem) -> some View {
        Button(role: .destructive) { deleting = t } label: { Label("Delete", systemImage: "trash") }
    }
}

/// "LOCK IN." and the streak.
private struct TopBar: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        let streak = store.planner.streak(today: store.today)
        HStack(alignment: .firstTextBaseline) {
            Text("Lock in.").font(.display(34)).textCase(.uppercase).foregroundColor(Theme.accent)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "flame.fill").foregroundColor(Theme.flame)
                Text("\(streak.current)").font(.display(28))
                Text("day streak").capsLabel()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(streak.current) day streak")
        }
    }
}

/// DAY  WEEK  MONTH  YEAR, underlined.
private struct LevelTabs: View {
    @Binding var level: Level

    var body: some View {
        HStack(spacing: 22) {
            ForEach(Level.allCases) { l in
                let selected = l == level
                Button { level = l } label: {
                    Text(l.title)
                        .font(.barlow(15, .extrabold, relativeTo: .subheadline))
                        .tracking(1)
                        .textCase(.uppercase)
                        .foregroundColor(selected ? Theme.text : Theme.text2)
                        .padding(.vertical, 8)
                        .overlay(alignment: .bottom) {
                            if selected { Rectangle().fill(Theme.accent).frame(height: 3) }
                        }
                        .frame(minHeight: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            Spacer()
        }
    }
}

/// Arrows, the dates and days left, and the big period name.
private struct PeriodHeader: View {
    let period: Period
    @Binding var steps: Int
    @EnvironmentObject private var store: Store

    var body: some View {
        let left = period.daysLeft(today: store.today)
        HStack(alignment: .center, spacing: 4) {
            VStack(alignment: .leading, spacing: 4) {
                Text(subtitle(left)).capsLabel(steps == 0 ? Theme.text2 : Theme.flame)
                Text(period.title(today: store.today))
                    .font(.display(48))
                    .textCase(.uppercase)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                if steps != 0 {
                    Button("Back to \(Period(period.level, containing: store.today).title(today: store.today).lowercased())") { steps = 0 }
                        .font(.barlow(14, .bold))
                        .buttonStyle(.borderless)
                        .frame(minHeight: 32)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer()
            arrow("chevron.left", "Previous \(period.level.rawValue)") { steps -= 1 }
            arrow("chevron.right", "Next \(period.level.rawValue)") { steps += 1 }
        }
    }

    private func subtitle(_ left: Int) -> String {
        guard period.level != .day, steps == 0 else { return period.dateText }
        return "\(period.dateText) · \(left == 1 ? "last day" : "\(left) days left")"
    }

    private func arrow(_ image: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: image).font(.system(size: 16, weight: .bold))
                .frame(width: 44, height: 44)
                .background(Theme.surface, in: Circle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }
}

/// This week's days, lit up where something was ticked off, and what today needs.
private struct ChainCard: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        let streak = store.planner.streak(today: store.today)
        let active = store.planner.activeDays()
        let week = Period(.week, containing: store.today)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                ForEach(0..<7, id: \.self) { i in
                    dayCell(week.start.adding(days: i), letter: Array("MTWTFSS")[i], active: active)
                }
            }
            .accessibilityHidden(true)
            Text(message(streak)).font(.barlow(14, .medium)).foregroundColor(Theme.text2)
        }
        .accessibilityElement(children: .combine)
    }

    private func message(_ s: Streak) -> String {
        if s.todayDone { return s.current >= s.best && s.current > 1 ? "Streak safe for today. Your best run yet." : "Streak safe for today. Keep stacking." }
        if s.current == 0 { return "Tick one thing off today to start a streak." }
        return "Tick one thing off today to make it \(s.current + 1). Don’t break the chain."
    }

    @ViewBuilder
    private func dayCell(_ d: Day, letter: Character, active: Set<Day>) -> some View {
        let label = Text(String(letter)).font(.barlow(12, .extrabold))
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        Group {
            if active.contains(d) && d <= store.today {
                label.foregroundColor(Theme.onAccent).frame(maxWidth: .infinity, minHeight: 34).background(Theme.flame, in: shape)
            } else if d == store.today {
                label.foregroundColor(Theme.flame).frame(maxWidth: .infinity, minHeight: 34)
                    .overlay(shape.strokeBorder(Theme.flame, style: StrokeStyle(lineWidth: 2, dash: [4, 3])))
            } else {
                label.foregroundColor(d < store.today ? Theme.text2 : Theme.controlOff)
                    .frame(maxWidth: .infinity, minHeight: 34).background(Theme.surface, in: shape)
            }
        }
    }
}

/// The lime card: the task that matters most today.
private struct OneThingCard: View {
    let task: TaskItem
    let onTick: () -> Void
    @EnvironmentObject private var store: Store

    var body: some View {
        let chain = store.planner.ancestors(of: task.id)
        let others = store.planner.tasks(in: Period(.day, containing: store.today)).filter { !$0.isDone && $0.id != task.id }
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("The one thing").capsLabel(Theme.onAccent2)
                Spacer()
                if !others.isEmpty {
                    Menu {
                        ForEach(others) { o in
                            Button(o.title) { store.perform { try $0.setFocus(o.id, today: store.today) } }
                        }
                    } label: {
                        Text("Change").font(.barlow(14, .bold)).foregroundColor(Theme.onAccent).frame(minHeight: 32)
                    }
                    .accessibilityLabel("Change the one thing")
                }
            }
            Text(task.title)
                .font(.display(40))
                .textCase(.uppercase)
                .foregroundColor(Theme.onAccent)
                .lineLimit(3)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !chain.isEmpty {
                Text("→ " + chain.map(\.title).joined(separator: " → "))
                    .font(.barlow(14, .semibold))
                    .foregroundColor(Theme.onAccent)
                    .lineLimit(2)
            }
            Button(action: onTick) { Text("Tick it off") }
                .buttonStyle(PrimaryButtonStyle(background: Theme.onAccent, foreground: Theme.accent))
                .padding(.top, 6)
        }
        .padding(18)
        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Done so far against where you should be by today.
private struct PaceCard: View {
    let period: Period
    @EnvironmentObject private var store: Store

    var body: some View {
        let pace = store.planner.pace(of: period, today: store.today)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(pace.done)/\(pace.total)").font(.display(46))
                Spacer()
                Text(status(pace)).font(.barlow(16, .extrabold))
                    .foregroundColor(pace.behind > 0 ? Theme.flame : Theme.accent)
            }
            if pace.total > 0 {
                PaceBar(done: Double(pace.done) / Double(pace.total), marker: pace.elapsed)
                HStack {
                    Text("Done")
                    Spacer()
                    Text("Where you should be by today")
                }
                .font(.barlow(12, .medium))
                .foregroundColor(Theme.text2)
            }
            Text(message(pace)).font(.barlow(15, .semibold))
        }
        .card(padding: 18)
        .accessibilityElement(children: .combine)
    }

    private func status(_ p: Pace) -> String {
        if p.total == 0 { return "No goals yet" }
        if p.isComplete { return "All done" }
        if p.behind > 0 { return "\(p.behind) behind pace" }
        return p.isAhead ? "Ahead of pace" : "On pace"
    }

    private func message(_ p: Pace) -> String {
        let unit = period.level.rawValue
        if p.total == 0 { return "Set a goal for this \(unit) and go get it." }
        if p.isComplete { return "Every goal done. That’s how it’s done." }
        if p.behind > 0 { return "Finish \(p.behind) more to get back on track." }
        if p.isAhead { return "You’re ahead. Keep the pressure on." }
        return "Right where you should be. Keep it moving."
    }
}

private struct PaceBar: View {
    let done: Double
    let marker: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.fill).frame(height: 12)
                if done > 0.001 {
                    Capsule().fill(Theme.accent).frame(width: max(12, geo.size.width * min(1, done)), height: 12)
                }
                RoundedRectangle(cornerRadius: 2).fill(Theme.text)
                    .frame(width: 3, height: 24)
                    .offset(x: min(geo.size.width - 3, max(0, geo.size.width * marker - 1.5)))
            }
            .frame(height: 24)
        }
        .frame(height: 24)
        .accessibilityHidden(true)
    }
}

/// One task in a list: tick, title, what it counts towards, and progress of its steps.
struct TaskRow: View {
    let task: TaskItem
    var showsPeriod = false
    var showsParent = true
    /// The period being looked at: a longer task shows which of its days, weeks or months this is.
    var inPeriod: Period?
    let onToggle: () -> Void
    @EnvironmentObject private var store: Store

    var body: some View {
        let progress = store.planner.progress(of: task.id)
        HStack(alignment: .center, spacing: 12) {
            Button(action: onToggle) {
                ZStack {
                    if task.isDone {
                        Circle().fill(Theme.accent)
                        Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)).foregroundColor(Theme.onAccent)
                    } else {
                        Circle().strokeBorder(Theme.controlOff, lineWidth: 2)
                    }
                }
                .frame(width: 30, height: 30)
                .frame(width: 44, height: 44)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(task.isDone ? "Done. Tap to mark as not done." : "Tick off")

            NavigationLink {
                TaskDetailView(taskId: task.id)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(task.title)
                        .font(.barlow(17, .semibold))
                        .foregroundColor(task.isDone ? Theme.text2 : Theme.text)
                        .strikethrough(task.isDone, color: Theme.text2)
                    if showsPeriod {
                        Text(task.whenText(today: store.today)).font(.barlow(13, .semibold)).foregroundColor(Theme.flame)
                    }
                    if task.length > 1, let here = inPeriod, let i = task.periods.firstIndex(of: here) {
                        Text("\(task.level.title) \(i + 1) of \(task.length)").font(.barlow(13, .semibold)).foregroundColor(Theme.text2)
                    }
                    if showsParent, let pid = task.parentId, let parent = store.planner.task(pid) {
                        Text("→ \(parent.title)").font(.barlow(13, .medium)).foregroundColor(Theme.text2).lineLimit(1)
                    }
                    if progress.total > 0 {
                        HStack(spacing: 8) {
                            ProgressBar(fraction: progress.fraction)
                            Text("\(progress.done)/\(progress.total)").font(.barlow(13, .bold).monospacedDigit()).foregroundColor(Theme.text2)
                        }
                    }
                    if task.isDone && !task.comment.isEmpty {
                        Text("“\(task.comment)”").font(.barlow(13).italic()).foregroundColor(Theme.text2).lineLimit(2)
                    }
                }
                .padding(.vertical, 4)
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
                    Capsule().fill(colour).frame(width: max(8, geo.size.width * min(1, fraction)))
                }
            }
        }
        .frame(height: 8)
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
