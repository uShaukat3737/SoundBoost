import SoundBoostCore
import SwiftUI

/// Auto EQ: pick headphones from the built-in list, or import an AutoEq profile.
struct HeadphoneSection: View {
    static let resultsHeight: CGFloat = 150

    @Bindable var model: AppModel
    @State private var query = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header
            searchArea
        }
        .task { await model.loadHeadphoneListIfNeeded() }
    }

    private var header: some View {
        HStack {
            if let profile = model.settings.headphoneProfile {
                Toggle(isOn: $model.settings.headphoneEQEnabled) {
                    VStack(alignment: .leading) {
                        SectionTitle(text: "Headphone EQ")
                        Text(profile.name).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Button("Remove") { model.removeHeadphoneProfile() }.controlSize(.small)
            } else {
                SectionTitle(text: "Headphone EQ")
                Spacer()
            }
            Button("Import…") { model.importHeadphoneProfile() }.controlSize(.small)
                .help("Import an AutoEq ParametricEQ.txt for your headphones.")
        }
    }

    @ViewBuilder private var searchArea: some View {
        switch model.headphoneListState {
        case .notLoaded, .loading:
            ProgressView().controlSize(.small)
        case .unavailable:
            Text("Couldn't load the headphone list. Check your internet connection. You can still import an AutoEq file.")
                .font(.caption).foregroundStyle(.secondary)
        case .ready:
            TextField("Search \(model.headphoneCount) headphones", text: $query)
                .textFieldStyle(.roundedBorder)
            Text("From AutoEq; a profile downloads when you pick it.").font(.caption).foregroundStyle(.secondary)
            results
        }
    }

    @ViewBuilder private var results: some View {
        let matches = model.searchHeadphones(query)
        if !matches.isEmpty {
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(matches, id: \.self) { name in
                        Button(name) {
                            model.selectHeadphone(name)
                            query = ""
                        }
                        .buttonStyle(.borderless)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: Self.resultsHeight)
        }
    }
}
