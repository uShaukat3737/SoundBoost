# SoundBoost

A free menu bar app that makes **everything your Mac plays louder and better**: a volume
boost past 100%, a 10- or 31-band equalizer, headphone correction, 3D Surround, effects,
and volume per app.

Click the SoundBoost icon (sliders between two curved lines) in your menu bar to open it, or press **⌃⌘O** from any app.

No account, no tracking, no ads. Your audio never leaves your Mac.

## Features

- **Volume boost** up to 200% (like VLC) with a limiter, so it gets louder without distorting
- **Equalizer:** 10 or 31 bands, 12 built-in presets, your own presets (import/export), preamp
- **Headphone EQ:** search thousands of headphone models and correct their sound
  (from the open-source AutoEq project), or import an AutoEq `ParametricEQ.txt`
- **3D Surround:** virtual 5.0 speakers around you, for headphones or speakers
- **Effects:** Night Mode, Ambience, Spatial, Width, Reverb, Delay, Clarity, Multiband,
  Pitch, Balance, Phase invert
- **Per-app volume** (0–150%) and an **EQ preset that switches with the app** that's playing
- **Audio Profiles:** save and switch whole setups ("Movies", "Music", "Calls")
- **File Boost:** apply your sound to audio and video files
- **Zen mode:** only the features you use every day, arranged the way you like
  (Customize… → drag them in). **Advanced** mode shows everything.
- **Hotkeys** (all re-assignable in Settings) with an on-screen overlay
- Output device and sample-rate control, start at login, sleep when idle, AirPlay-aware,
  Touch Bar controls, 12 languages

| Hotkey | Action |
|---|---|
| ⌃⌘O | Show SoundBoost |
| ⌃⌘B | SoundBoost on/off |
| ⌃⌘= / ⌃⌘- | Boost up / down |
| ⌃⌘E | Equalizer on/off |
| ⌃⌘P | Next EQ preset |
| ⌃⌘S | 3D Surround on/off |

## Requirements

- macOS 15 Sequoia or newer
- Any Mac (Apple Silicon or Intel)

## Install

There are two ways. Pick one.

| | Option A: Download the DMG | Option B: Clone and run `install.sh` |
|---|---|---|
| Best for | Most people | People comfortable with Terminal |
| Needs | Nothing | Apple Command Line Tools |
| macOS security warning | Yes, once (steps below) | No |

### Option A: Download the DMG

1. Download **SoundBoost.dmg** from the [latest release](https://github.com/uShaukat3737/SoundBoost/releases/latest).
2. Open the DMG and drag **SoundBoost** into **Applications**.
3. Open SoundBoost from Applications. The first time, macOS blocks it. That's expected; follow the steps below once.

#### First launch: "SoundBoost" Not Opened

SoundBoost is free and isn't signed with a paid Apple Developer ID, so macOS shows a
warning the first time:

1. Click **Done**. Don't click "Move to Bin", which deletes the app.
2. Open **System Settings → Privacy & Security** and scroll down to the **Security** section.
3. Next to **"SoundBoost" was blocked to protect your Mac.**, click **Open Anyway**.
4. A second warning, **Open "SoundBoost"?**, appears. Click **Open Anyway**.
5. Enter your Mac password (or use Touch ID) to confirm.

Prefer Terminal? This one command replaces steps 1–5:

```sh
xattr -dr com.apple.quarantine /Applications/SoundBoost.app
```

### Option B: Clone and run `install.sh`

This builds SoundBoost on your own Mac from the source code in this repo, so macOS shows
no security warning.

```sh
git clone https://github.com/uShaukat3737/SoundBoost.git
cd SoundBoost
./install.sh
```

The script builds `SoundBoost.app`, copies it into **Applications** and opens it. If it
says you need the Command Line Tools, run `xcode-select --install`, wait for that to
finish, then run `./install.sh` again.

To update later, run `git pull` and then `./install.sh` again.

### Allow audio access

On first launch macOS asks to let SoundBoost record **System Audio**. Click **Allow**:
SoundBoost needs it to process your Mac's sound. If you dismissed the prompt, turn it on in
**System Settings → Privacy & Security → Screen & System Audio Recording**.

While SoundBoost is on, it plays the processed sound and mutes the original. Turn it off
(or quit it) and normal audio comes straight back.

## Uninstall

Open SoundBoost → **Advanced** → **Settings** → **Uninstall SoundBoost…**. It removes its
settings, login item and audio permission, and moves the app to the Bin.

## Privacy

SoundBoost processes audio on your Mac only. It goes online for one thing: the headphone
list is downloaded from the open-source [AutoEq](https://github.com/jaakkopasanen/AutoEq)
project (refreshed weekly), and a headphone's settings are downloaded when you pick it.

## Troubleshooting

- **No sound:** turn SoundBoost off or quit it; normal audio returns immediately. Then
  check the audio permission above.
- **AirPlay:** processing pauses automatically while you play to AirPlay, and resumes after.
- **Logs:** `log stream --predicate 'subsystem == "local.soundboost"' --info`

## Build from source (developers)

Needs macOS 15+ and Swift 6 (the Command Line Tools are enough; Xcode isn't needed).

```sh
./scripts/test.sh            # run the tests
./scripts/build-app.sh       # build build/SoundBoost.app (Apple Silicon + Intel)
./scripts/dmg.sh             # build build/SoundBoost.dmg
./scripts/make-icon.sh       # regenerate the app icon from scripts/draw-icon.swift
python3 -I scripts/check-localizations.py   # translation check
```

Each rebuild is ad-hoc signed, so macOS may ask for the audio permission again after rebuilding.

See [PLAN.md](PLAN.md) for how it works and [NOT_BUILT.md](NOT_BUILT.md) for what's not
built yet (open for implementation).

## License

[MIT](LICENSE). Free for everyone.
