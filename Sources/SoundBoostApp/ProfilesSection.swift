import SoundBoostCore
import SwiftUI

/// Audio Profiles: save the whole sound setup under a name and switch between setups.
struct ProfilesSection: View {
    @Bindable var model: AppModel
    @State private var name = ""
    @State private var deleting: AudioProfile?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionTitle(text: "Audio Profiles")
            ForEach(model.settings.profiles) { profile in
                HStack {
                    Text(profile.name)
                    Spacer()
                    Button("Load") { model.loadProfile(profile) }.controlSize(.small)
                    Button("Delete") { deleting = profile }.controlSize(.small)
                }
            }
            HStack {
                TextField("Profile name", text: $name).textFieldStyle(.roundedBorder).onSubmit(save)
                Button("Save current", action: save).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .confirmationDialog("Delete profile \"\(deleting?.name ?? "")\"?", isPresented: isDeleting, presenting: deleting) { profile in
            Button("Delete", role: .destructive) { model.deleteProfile(named: profile.name) }
        }
    }

    private var isDeleting: Binding<Bool> {
        Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })
    }

    private func save() {
        model.saveProfile(named: name)
        if model.notice == nil { name = "" }
    }
}

/// Quick profile switching from the panel header.
struct ProfileMenu: View {
    @Bindable var model: AppModel

    var body: some View {
        if !model.settings.profiles.isEmpty {
            Menu {
                ForEach(model.settings.profiles) { profile in
                    Button(profile.name) { model.loadProfile(profile) }
                }
            } label: {
                Label("Audio Profiles", systemImage: "person.crop.circle").labelStyle(.iconOnly)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Load an audio profile")
        }
    }
}
