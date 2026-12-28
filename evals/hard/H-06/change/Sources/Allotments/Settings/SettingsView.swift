import SwiftUI

struct SettingsView: View {
    let session: Session
    @AppStorage("settings.largeText") private var largeText = false
    @State private var asking = false
    @State private var problem: String?

    var body: some View {
        Form {
            Toggle("Large text", isOn: $largeText)
            if let member = session.member { LabeledContent("Signed in", value: member.name) }
            Button("Sign out") {
                if session.canLeave() { leave() } else { asking = true }
            }
            if let problem { Text(problem) }
        }
        .confirmationDialog("You still have a tool.", isPresented: $asking) {
            Button("Sign out anyway", role: .destructive) { leave() }
        }
    }

    private func leave() {
        do {
            try session.signOut()
        } catch {
            problem = "Signing out did not work."
        }
    }
}
