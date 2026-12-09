import LockInCore
import SwiftUI
import UIKit

@main
struct LockInApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        AppFont.register()
        let nav = UINavigationBar.appearance()
        if let title = UIFont(name: AppFont.Weight.bold.rawValue, size: 17) {
            nav.titleTextAttributes = [.font: UIFontMetrics(forTextStyle: .headline).scaledFont(for: title)]
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(Theme.accent)
                .preferredColorScheme(.dark)
                .font(.barlow(17))
                .onChange(of: scenePhase) { phase in
                    if phase == .active { store.refreshToday() }
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: Store

    var body: some View {
        Group {
            if let message = store.loadFailure {
                LoadFailedView(message: message)
            } else {
                NavigationStack { PlannerView() }
            }
        }
        .alert("Something went wrong", isPresented: Binding(get: { store.lastError != nil },
                                                            set: { if !$0 { store.lastError = nil } })) {
            Button("OK", role: .cancel) { store.lastError = nil }
        } message: {
            Text(store.lastError ?? "")
        }
    }
}

/// Shown only if the saved file can't be read. Nothing is overwritten until the user chooses.
struct LoadFailedView: View {
    let message: String
    @EnvironmentObject private var store: Store
    @State private var importing = false
    @State private var confirmErase = false

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundColor(Theme.caution)
            Text("Lock in bb couldn't open your tasks.").font(.headline)
            Text(message).multilineTextAlignment(.center).foregroundColor(Theme.text2)
            Spacer()
            Button("Try again") { store.load() }.buttonStyle(PrimaryButtonStyle())
            Button("Restore a backup") { importing = true }.frame(maxWidth: .infinity, minHeight: 44)
            Button("Start again (erase tasks)", role: .destructive) { confirmErase = true }
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .padding(24)
        .background(Theme.bg.ignoresSafeArea())
        .backupImporter(isPresented: $importing)
        .confirmationDialog("Erase all tasks on this iPhone?", isPresented: $confirmErase, titleVisibility: .visible) {
            Button("Erase", role: .destructive) { store.eraseAll() }
        } message: {
            Text("Backups you saved in Files are kept.")
        }
    }
}
