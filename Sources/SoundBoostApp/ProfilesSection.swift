import SoundBoostCore
import SwiftUI

/// Audio Profiles: save the whole sound setup under a name and switch between setups.
struct ProfilesSection: View {
    @Bindable var model: AppModel
    @State private var name = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            SectionTitle(text: "Audio Profiles")
            ForEach(model.settings.profiles) { profile in
                HStack {
                    Text(profile.name)
                    Spacer()
                    Button("Load") { model.loadProfile(profile) }.controlSize(.small)
                    Button("Delete") { model.deleteProfile(named: profile.name) }.controlSize(.small)
                }
            }
            HStack {
                TextField("Profile name", text: $name).textFieldStyle(.roundedBorder).onSubmit(save)
                Button("Save current", action: save).disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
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
                Image(systemName: "person.crop.circle")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Load an audio profile")
        }
    }
}
