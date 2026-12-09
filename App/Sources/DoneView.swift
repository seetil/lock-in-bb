import LockInCore
import SwiftUI

/// Full screen after ticking something off: DONE., how the day is going, the streak, the goal it moved forward,
/// what's next, and an optional note.
struct DoneView: View {
    let taskId: String
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var note = ""
    @State private var shown = false

    var body: some View {
        ZStack(alignment: .top) {
            Theme.bg.ignoresSafeArea()
            // Lime behind the top edge, so pulling down never shows a gap.
            Theme.accent.frame(height: 240).ignoresSafeArea(edges: .top)
            if let task = store.planner.task(taskId) {
                content(task)
            }
        }
        .onAppear {
            if reduceMotion { shown = true } else { withAnimation(.spring(response: 0.45, dampingFraction: 0.6)) { shown = true } }
        }
    }

    private func content(_ task: TaskItem) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(task.title).capsLabel(Theme.onAccent2).lineLimit(2)
                    Text("Done.")
                        .font(.display(130))
                        .textCase(.uppercase)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .scaleEffect(shown ? 1 : 0.6, anchor: .bottomLeading)
                        .opacity(shown ? 1 : 0)
                        .accessibilityAddTraits(.isHeader)
                    Text(headline(task)).font(.barlow(22, .extrabold, relativeTo: .title2))
                }
                .foregroundColor(Theme.onAccent)
                .frame(maxWidth: .infinity, minHeight: 300, alignment: .bottomLeading)
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
                .background(Theme.accent)

                VStack(spacing: 12) {
                    streakCard
                    if let pid = task.parentId, let parent = store.planner.task(pid) {
                        parentCard(parent)
                    }
                    if task.level == .day, let next = store.planner.oneThing(today: store.today) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Up next").capsLabel()
                            Text(next.title).font(.barlow(19, .extrabold))
                        }
                        .card()
                        .accessibilityElement(children: .combine)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Add a note (optional)").font(.barlow(14, .medium)).foregroundColor(Theme.text2)
                        TextField("How did it go?", text: $note, axis: .vertical)
                            .lineLimit(1...4)
                            .padding(12)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.fill, lineWidth: 1))
                            .accessibilityLabel("Note")
                    }
                    .padding(.top, 4)
                    Button("Keep going", action: close)
                        .buttonStyle(PrimaryButtonStyle())
                        .padding(.top, 8)
                }
                .padding(20)
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var streakCard: some View {
        let s = store.planner.streak(today: store.today)
        return HStack(spacing: 12) {
            Image(systemName: "flame.fill").font(.system(size: 26)).foregroundColor(Theme.flame)
            VStack(alignment: .leading, spacing: 2) {
                Text("Streak safe: \(s.current) day\(s.current == 1 ? "" : "s")").font(.barlow(17, .extrabold))
                Text(s.current >= s.best ? "Your best run yet. Keep stacking." : "Best is \(s.best). Keep stacking.")
                    .font(.barlow(14, .medium)).foregroundColor(Theme.text2)
            }
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private func parentCard(_ parent: TaskItem) -> some View {
        let p = store.planner.progress(of: parent.id)
        let left = p.total - p.done
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(parent.title).font(.barlow(17, .bold))
                Spacer()
                Text("\(p.done)/\(p.total)").font(.barlow(17, .extrabold)).foregroundColor(Theme.accent)
            }
            ProgressBar(fraction: p.fraction)
            Text(p.isComplete ? "Every step done. Tick off the \(parent.level.rawValue) goal too."
                              : "\(left) more to finish this \(parent.level.rawValue) goal.")
                .font(.barlow(14, .bold)).foregroundColor(p.isComplete ? Theme.accent : Theme.text2)
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private func headline(_ task: TaskItem) -> String {
        let today = Period(.day, containing: store.today)
        if task.level == .day && task.start == today.start.iso {
            let s = store.planner.summary(of: today)
            let left = s.total - s.done
            return left == 0 ? "Today’s list is clear." : "\(s.done) down today. \(left) to go."
        }
        guard let period = task.period else { return "Nice work." }
        let s = store.planner.summary(of: period)
        return "\(s.done) of \(s.total) done for \(period.title(today: store.today).lowercased())."
    }

    private func close() {
        let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        // If saving the note fails, the error shows once this screen has gone.
        if !text.isEmpty { store.perform { try $0.setComment(taskId, text) } }
        dismiss()
    }
}
