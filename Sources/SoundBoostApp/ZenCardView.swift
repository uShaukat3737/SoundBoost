import SoundBoostCore
import SwiftUI

/// One feature on the Zen page, using the same controls as Advanced mode.
struct ZenCardView: View {
    /// Cards that still make sense while SoundBoost is off.
    static let worksWhileOff: Set<ZenCard> = [.output, .profiles, .fileBoost]

    let card: ZenCard
    @Bindable var model: AppModel

    var body: some View {
        content.zenAvailability(card, model: model)
    }

    @ViewBuilder private var content: some View {
        switch card {
        case .boost: BoostSection(boostDB: $model.settings.boostDB, headroomDB: { model.engine.headroomDB })
        case .preamp: PreampRow(preampDB: $model.settings.preampDB)
        case .equalizer: EqualizerSection(model: model)
        case .headphones: HeadphoneSection(model: model)
        case .output: OutputSection(model: model)
        case .surround: SurroundSection(surround: $model.settings.surround)
        case .nightMode: effect(\.nightMode)
        case .ambience: effect(\.ambience)
        case .spatial: effect(\.spatial)
        case .width: effect(\.width)
        case .reverb: effect(\.reverb)
        case .delay: effect(\.delay)
        case .clarity: effect(\.clarity)
        case .multiband: effect(\.multiband)
        case .pitch: PitchRow(enabled: $model.settings.pitchEnabled, semitones: $model.settings.pitchSemitones)
        case .balance: BalanceRow(balance: $model.settings.balance)
        case .appVolume: AppsTab(model: model)
        case .profiles: ProfilesSection(model: model)
        case .fileBoost: FileBoostSection(job: model.fileBoost, choose: model.chooseFilesToBoost)
        }
    }

    private func effect(_ keyPath: WritableKeyPath<AudioSettings, EffectSetting>) -> some View {
        EffectRow(title: LocalizedStringKey(card.title), icon: card.icon,
                  setting: Binding(get: { model.settings[keyPath: keyPath] }, set: { model.settings[keyPath: keyPath] = $0 }))
    }
}
