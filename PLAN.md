# SoundBoost: plan

A volume booster, equalizer and effects processor for all system audio, running from
the menu bar. Written from scratch with no third-party dependencies.

## Scope (this build)

- System-wide audio capture with Core Audio process taps (macOS 14.2+), so no
  kernel extension or virtual driver is needed
- Volume boost (up to 200%, VLC-style) feeding an always-on peak limiter, so it doesn't clip
- 10-band EQ (32 Hz to 16 kHz, ±12 dB) with built-in presets
- Effects: Night Mode, Ambience, Spatial, Pitch, Reverb, Delay, Stereo Width, Balance
- Output device picker ("System default" follows macOS)
- Settings saved between launches

Added in v0.2 (from NOT_BUILT.md): Auto EQ import, custom presets with import/export,
global hotkeys + overlay, File Boost, start at login, sample-rate control,
Multiband / Clarity / Phase invert, sleep when idle, AirPlay pause, unsupported-output
warning, Touch Bar, uninstall, and 11 languages.

Added in v0.3: preamp, 31-band EQ (two `AUNBandEQ` units), 3D Surround (stereo → 5.0 upmix into
`AUSpatialMixer` at ±30°/0°/±110°, 1.5 m, HRTF for headphones), Audio Profiles,
per-app volume (one muted process tap per adjusted app, mixed back with its gain; the
global tap excludes those processes), and EQ presets that follow the playing app.

Added in v0.4: customizable hotkeys (overrides stored per action, validated and de-duplicated
on load), a show-window hotkey (status item + popover instead of `MenuBarExtra`), File Boost
for video (decode audio with `AVAssetReader` → File Boost → passthrough remux with
`AVMutableComposition`), and the AutoEq index from GitHub as the headphone list (cached
7 days, offline fallback, HTTPS only, names validated against the index; one entry per model,
taking the most trusted lab's measurement).

## How it works

```
all apps ──► process tap (original muted) ──► private aggregate device
                                                   │ IOProc (real-time thread)
                                                   ▼
Headphone EQ → EQ → Clarity → Pitch → Night Mode → Multiband → Spatial → Width → Balance
  → Phase invert → Ambience → Reverb → Delay → Boost → Limiter   (skipped while asleep)
                                                   │
                                                   ▼
                                         chosen output device
```

| Effect     | Implementation                                     |
|------------|----------------------------------------------------|
| EQ         | Apple `AUNBandEQ`, 10 parametric bands             |
| Pitch      | Apple `AUNewTimePitch` (cents)                     |
| Night Mode | Apple `AUDynamicsProcessor` (compression)          |
| Spatial    | Swift: delayed side channel (Haas-style widening)  |
| Width      | Swift: mid/side scaling                            |
| Balance    | Swift: balance law, centre at full level           |
| Ambience   | Apple `AUReverb2`, short room and low mix          |
| Reverb     | Apple `AUReverb2`, larger hall                     |
| Delay      | Apple `AUDelay`                                    |
| Boost      | Swift: dB → linear gain                            |
| Headphone EQ | Apple `AUNBandEQ`, up to 16 bands from an AutoEq profile |
| Clarity    | Apple `AUNBandEQ`: 3 kHz presence + 6 kHz shelf     |
| Multiband  | Apple `AUMultibandCompressor`                      |
| Phase inv. | Swift: negate right channel                        |
| Limiter    | Swift brickwall (Apple's AUPeakLimiter loses level when overdriven) |

Disabled effects are skipped on the audio thread rather than rendered with zero mix.

## Layout

- `Sources/SoundBoostCore`: settings, presets, DSP, effect chain, Core Audio tap.
  The DSP and settings are unit-tested.
- `Sources/SoundBoostApp`: SwiftUI `MenuBarExtra` UI.
- `scripts/test.sh`: runs `swift test` with only the Command Line Tools installed.
- `scripts/build-app.sh`: builds `build/SoundBoost.app` (ad-hoc signed).
- `scripts/check-localizations.py`: every language has every key and matching placeholders.

## Verification

- `scripts/test.sh`: unit tests for the settings, presets, stereo DSP, buffer
  conversion and the offline effect chain (real Apple audio units)
- Manual: run the app, play audio, move the boost and EQ sliders

## Not built

See [NOT_BUILT.md](NOT_BUILT.md).
