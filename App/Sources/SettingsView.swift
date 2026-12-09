import LockInCore
import SwiftUI
import UniformTypeIdentifiers

/// Backup and restore, and what's stored where.
struct SettingsView: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var exporting = false
    @State private var backup: BackupFile?
    @State private var importing = false
    @State private var importingPlan = false
    @State private var confirmErase = false

    var body: some View {
        let tasks = store.planner.tasks
        NavigationStack {
            List {
                Section {
                    LabeledContent("Tasks", value: "\(tasks.count)")
                    LabeledContent("Done", value: "\(tasks.filter(\.isDone).count)")
                    LabeledContent("Best streak", value: "\(store.planner.streak(today: store.today).best) days")
                } footer: {
                    Text("Your tasks are saved only on this iPhone, and in your iPhone's own iCloud backup if that's turned on. Nothing is sent anywhere else.")
                }
                Section {
                    Button("Save a backup to Files") {
                        if let data = store.backupData() {
                            backup = BackupFile(data: data)
                            exporting = true
                        }
                    }
                    Button("Restore a backup") { importing = true }
                } footer: {
                    Text("A backup is one file with all your tasks. Restoring one replaces the tasks on this iPhone.")
                }
                Section {
                    Button("Import a plan") { importingPlan = true }
                        .planImporter(isPresented: $importingPlan)
                } footer: {
                    Text("Adds the goals and tasks from a plan file to the ones you already have, keeping their dates and links. Nothing is replaced.")
                }
                Section {
                    Button("Erase all tasks", role: .destructive) { confirmErase = true }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .fileExporter(isPresented: $exporting, document: backup, contentType: .json,
                          defaultFilename: "Lock in bb backup \(store.today.iso)") { result in
                if case .failure = result { store.lastError = "The backup couldn't be saved." }
            }
            .backupImporter(isPresented: $importing)
            .confirmationDialog("Erase all \(tasks.count) tasks?", isPresented: $confirmErase, titleVisibility: .visible) {
                Button("Erase", role: .destructive) { store.eraseAll() }
            } message: {
                Text("Backups you saved in Files are kept.")
            }
        }
    }
}

/// The backup file handed to the Files app.
struct BackupFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let d = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        data = d
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

extension View {
    /// Picks a backup file, checks it, and asks before replacing the tasks on this iPhone.
    func backupImporter(isPresented: Binding<Bool>) -> some View {
        modifier(BackupImporter(isPresented: isPresented))
    }
}

private struct BackupImporter: ViewModifier {
    @Binding var isPresented: Bool
    @EnvironmentObject private var store: Store
    @State private var pending: Planner?

    func body(content: Content) -> some View {
        content
            .fileImporter(isPresented: $isPresented, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url): read(url)
                case .failure: store.lastError = "That file couldn't be opened."
                }
            }
            .confirmationDialog("Restore this backup?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
                                titleVisibility: .visible) {
                Button("Replace my tasks", role: .destructive) {
                    if let p = pending { store.restore(p) }
                    pending = nil
                }
            } message: {
                Text("The backup has \(pending?.tasks.count ?? 0) tasks. The \(store.planner.tasks.count) tasks on this iPhone will be replaced.")
            }
    }

    private func read(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let values = try url.resourceValues(forKeys: [.fileSizeKey])
            if let size = values.fileSize, size > PlannerCodec.maxFileBytes { throw PlannerError("The file is too big.") }
            pending = try PlannerCodec.decode(try Data(contentsOf: url))
        } catch let e as PlannerError {
            store.lastError = e.message
        } catch {
            store.lastError = "That file couldn't be read."
        }
    }
}

extension View {
    /// Picks a plan file, checks it, and asks before adding its tasks to the ones on this iPhone.
    func planImporter(isPresented: Binding<Bool>) -> some View {
        modifier(PlanImporter(isPresented: isPresented))
    }
}

private struct PlanImporter: ViewModifier {
    @Binding var isPresented: Bool
    @EnvironmentObject private var store: Store
    @State private var pending: Planner?
    @State private var added: Int?

    func body(content: Content) -> some View {
        content
            .fileImporter(isPresented: $isPresented, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url): read(url)
                case .failure: store.lastError = "That file couldn't be opened."
                }
            }
            .confirmationDialog("Import this plan?", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
                                titleVisibility: .visible) {
                Button("Add \(pending?.tasks.count ?? 0) goals and tasks") {
                    if let p = pending, store.perform({ try $0.importPlan(p) }) { added = p.tasks.count }
                    pending = nil
                }
            } message: {
                Text("They're added to your \(store.planner.tasks.count) tasks; nothing is replaced. Importing the same plan twice adds it twice.")
            }
            .alert("Plan imported", isPresented: Binding(get: { added != nil }, set: { if !$0 { added = nil } })) {
                Button("OK", role: .cancel) { added = nil }
            } message: {
                Text("\(added ?? 0) goals and tasks added. Find them on the Year, Month and Week tabs.")
            }
    }

    private func read(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let values = try url.resourceValues(forKeys: [.fileSizeKey])
            if let size = values.fileSize, size > PlannerCodec.maxFileBytes { throw PlannerError("The file is too big.") }
            let plan = try PlannerCodec.decode(try Data(contentsOf: url))
            guard !plan.tasks.isEmpty else { throw PlannerError("That plan has no tasks in it.") }
            pending = plan
        } catch let e as PlannerError {
            store.lastError = e.message
        } catch {
            store.lastError = "That file couldn't be read."
        }
    }
}
