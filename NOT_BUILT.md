# Not built (yet)

Features SoundBoost doesn't have yet, plus known limitations of what it does have. Every item below is **open for implementation**; the last column says what it would take.
See "Built since the first version" at the end for everything already done.

## Open for implementation

### Missing features

| # | Feature | Status | Why it's missing | To add |
|---|---|---|---|---|
| 1 | Remote control iPhone app | Open | Needs Xcode and an iOS target; only the Command Line Tools are installed | Install Xcode, then build a small iOS app that talks to the Mac over Bonjour |
| 2 | Discord / live-stream routing (processed audio as a microphone) | Open | Needs a virtual audio driver installed system-wide, which takes admin rights and a signed driver | An AudioServerPlugIn (HAL) driver exposing a loopback input |
| 3 | Spatial Surround for real 5.1/7.1 sources | Open | The process tap delivers a stereo mixdown, so discrete channels never reach us | A virtual multichannel output driver (AudioServerPlugIn) that apps play 5.1 into; shares most work with #2 |
| 4 | Head tracking for 3D Surround (AirPods) | Open | Needs AirPods motion data (`CMHeadphoneMotionManager`), which may need a properly signed app | Feed head yaw into the spatial mixer's listener orientation |
| 5 | Custom-tuned 3D "Spatial" / "Ambience" processing | Open | Today these use Apple's building blocks | Apple's `AUSpatialMixer` (HRTF) on a 5.0 upmix, plus mid/side widening and Apple's reverb. Better results need our own DSP, tuned by ear |
| 6 | Built-in music player and internet radio | Open | Out of scope for a sound enhancer | A separate player app; radio needs a station-directory provider you sign up for |
| 7 | Updater | Open | Local build from git, nothing to update from | Today: `git pull && scripts/build-app.sh`. Could check GitHub releases |
| 8 | Trial, subscriptions, store, promos, analytics, push | Open (low priority) | Not useful for a personal local build | Only if the app is ever distributed |
| 9 | Native-speaker review of translations | Open | The 11 non-English languages are machine translated | Have a native speaker review each `Resources/<lang>.lproj/Localizable.strings` |

### Known limitations of built features

| # | Limitation | Status | Detail | To fix |
|---|---|---|---|---|
| 10 | Per-app volume on outputs that have a microphone | Open | The app streams are assumed to be the last inputs of the aggregate device. Verified on built-in speakers; a device with its own input adds streams that may shift the order | Read the aggregate's stream list and match tap streams by their UIDs |
| 11 | Per-app volume glitch | Open | Changing which apps are tapped (or a tapped app starting a new audio process) restarts the engine, a short dropout | Add/remove taps on the live aggregate device instead of restarting |
| 12 | EQ preset by app overrides manual choice | Open | While a matched app plays, picking another preset is reverted within ~2 s | Pause auto-switching after a manual preset change until the playing app changes |
| 13 | Video File Boost above 48 kHz | Open | Audio above 48 kHz is written as WAV, which movie containers can't carry; the export fails | Resample to 48 kHz for video, or write ALAC |
| 14 | AutoEq list freshness | Open | The AutoEq index is cached for 7 days; there's no manual refresh button | Add "Refresh list" to the headphone section |
| 15 | Hotkey clash warning never shows | Open | Carbon's `RegisterEventHotKey` succeeds even when another app owns the same shortcut (checked with two processes), so the red "already used by another app" warning can't trigger | Detect clashes with system shortcuts via `CopySymbolicHotKeys`; other apps' shortcuts can't be queried |

## Built since the first version

- Auto EQ: imports AutoEq `ParametricEQ.txt` profiles, applied as a separate headphone correction stage
- Custom EQ presets: save and delete, plus JSON import/export
- Global hotkeys (Carbon): on/off, boost up/down, EQ on/off, next preset, 3D Surround, show window; conflicts are shown
- File Boost: audio files → `.m4a` (AAC 256 kbps), or 24-bit WAV above 48 kHz; video files keep their container
- Start at login (`SMAppService`)
- Output sample-rate control
- Multiband compressor (Apple `AUMultibandCompressor`), Clarity (presence + high shelf), Phase invert
- On-screen overlay and feedback sound for hotkeys
- Sleep when idle: effects pause after 30 s of silence and resume on the next sound
- AirPlay: processing pauses and resumes automatically
- Unsupported outputs (virtual/aggregate): a warning, plus a "Use anyway" option
- Touch Bar controls
- Uninstall: removes settings, login item and permissions, and moves the app to the Bin
- Localization: de, es, fr, it, ja, ko, nl, pt, ru, zh-Hans, zh-Hant (machine translated)
- v0.3: preamp, 31-band EQ, 3D Surround (⌃⌘S), Audio Profiles, per-app volume, EQ preset
  switching by playing app
- v0.4: customizable hotkeys (record any shortcut, reset to default), "Show SoundBoost window"
  hotkey (⌃⌘O; the menu bar UI is now an `NSStatusItem` + `NSPopover`), File Boost for video
  (`.mov`/`.mp4`/`.m4v`; video copied untouched), and the AutoEq headphone list (about 6,000
  models, downloaded over HTTPS)
- v0.5: Zen and Advanced modes. Zen shows only the features you pick (drag to add, reorder
  and remove); Advanced shows every tab. The Zen page adapts: small features pack two to a row as tiles,
  big ones fold to a title line, and both modes scroll when taller than the screen
