# SoundBoost

A free menu bar app that makes **everything your Mac plays louder and better**: a volume
boost past 100%, a 10- or 31-band equalizer, headphone correction, 3D Surround, effects,
and volume per app.

Click the SoundBoost icon (sliders between two curved lines) in your menu bar to open it, or press **⌃⌘O** from any app.

No account, no tracking, no ads. Your audio never leaves your Mac.

## Features

### Sound

- **Volume boost:** makes everything louder, from 100% up to 200% (+18 dB, like VLC).
- **Limiter:** stops the boost from clipping. When a loud spike hits, it turns the sound
  down just enough, keeps it down for the rest of a loud passage, and eases back 3 s later,
  so you don't hear it pumping.
- **Equalizer:** shape the sound by frequency with 10 bands (32 Hz–16 kHz) or a finer
  31-band mode, ±12 dB per band, plus a preamp to keep loud settings from clipping.
- **EQ presets:** 12 built in (Flat, Bass Boost, Bass Reducer, Treble Boost, Vocal, Podcast,
  Rock, Pop, Jazz, Classical, Electronic, Loudness). Save your own, and import or export
  them as a file to back up or share.
- **Headphone EQ:** search thousands of headphone models and apply a correction that makes
  yours sound neutral (curves from the open-source AutoEq project). You can also import an
  AutoEq `ParametricEQ.txt` file.
- **Output device and sample rate:** pick which speakers or headphones SoundBoost plays to,
  and the sample rate they run at.

### Effects

Each effect has an on/off switch and an amount slider.

- **3D Surround:** places five virtual speakers (front left/right, centre, surround
  left/right) around you. Tuned for headphones, Mac speakers or external speakers, with
  intensity, bass and a level for each speaker.
- **Night Mode:** evens out loud and quiet parts, so explosions don't wake anyone and
  dialogue stays clear at low volume.
- **Ambience:** a light, short room reflection that makes dry audio feel less flat.
- **Spatial:** widens the stereo picture with a short delay on the sides only; voices and
  anything in the centre stay put.
- **Width:** makes stereo narrower (towards mono) or wider.
- **Reverb:** a larger hall-style echo.
- **Delay:** a repeating echo (a quarter second apart).
- **Clarity:** lifts presence and treble so speech and detail cut through.
- **Multiband:** compresses bass, mids and treble separately for a fuller, louder sound
  without one range taking over.
- **Pitch:** shifts the pitch up or down by up to 12 semitones without changing speed.
- **Balance:** moves the sound left or right.
- **Phase invert:** flips the right channel, to fix speakers wired the wrong way round.

### Apps and setups

- **Per-app volume:** set each app's volume from 0 to 150% (for example, a quiet browser
  tab louder than your music). **Reset** puts every app back to 100%.
- **EQ that switches with the app:** give an app its own EQ preset; it switches in when that
  app plays.
- **Audio Profiles:** save your whole setup (boost, EQ, effects, surround) under a name like
  "Movies", "Music" or "Calls", and switch with one click.
- **File Boost:** apply your current sound to audio and video files. The result is saved
  next to the original, which is never changed. Video is copied without re-encoding; only
  its sound is processed.

### Everyday use

- **Zen mode:** a calm view with only the features you use every day. Click **Customize…**
  and drag features in and out to arrange them. **Advanced** mode shows everything.
- **Hotkeys:** control SoundBoost from any app (table below). Every shortcut can be changed
  in Settings, and a small on-screen overlay shows what changed.
- **Start at login:** SoundBoost is ready when your Mac starts.
- **Sleep when idle:** effects pause after 30 s of silence to save battery, and wake up
  instantly when sound plays.
- **AirPlay-aware:** pauses while you play to AirPlay and resumes when you switch back.
- **Safe off switch:** turn SoundBoost off or quit it and normal audio comes straight back.
- **Touch Bar controls** on Macs that have one.
- **12 languages:** English, German, Spanish, French, Italian, Japanese, Korean, Dutch,
  Portuguese, Russian, and Simplified and Traditional Chinese.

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
