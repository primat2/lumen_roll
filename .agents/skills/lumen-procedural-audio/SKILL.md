---
name: lumen-procedural-audio
description: Compose and tune Lumen Roll's generated soundtrack and sound effects with GDScript AudioStreamWAV synthesis, including waveforms, envelopes, WAV encoding, looping, playback routing, and build-time checks.
whenToUse: Use when changing the music loop, adding or tuning sound effects, debugging audio playback, adjusting volumes, or replacing the procedural audio system.
---

# Lumen Roll — music and sound from sine waves

The game ships **no audio files**. `scripts/audio_synth.gd` is a tiny
deterministic synthesizer: it renders `PackedFloat32Array` sample buffers at
launch, normalizes them, encodes 16-bit mono PCM, and hands `AudioStreamWAV`s to
`scripts/game.gd`. That is the whole audio pipeline. It is fast, portable, and
fun to tweak.

Read `AGENTS.md` first and load `lumen-godot-qa` for engine/testing workflows.

## Files and runtime flow

| Piece | Where |
| --- | --- |
| Sound generators, composition, WAV encoding | `scripts/audio_synth.gd` |
| Builds all audio and routes playback | `scripts/game.gd` → `_build_audio()`, `play_sfx()` |
| Music player + 8-voice SFX pool | Game child `AudioStreamPlayer`s named `IslandMusic` / `SfxVoice0…7` |
| Signal-driven sounds | `player.sound_requested`, `enemy.sound_requested` → `_on_sound_requested` / `_on_enemy_sound` |
| UI click/hover | `GameUI.ui_sound` → `Game._on_ui_sound` |
| Trigger sites | search `play_sfx(` in `scripts/game.gd` and inspect player movement/dash/pulse code |
| Build probe | `.agents/skills/lumen-procedural-audio/scripts/audio_probe.gd` (skill resource, not runtime code) |

`_ready()` calls `AudioSynth.build_all()` once, **before** `_spawn_npcs`,
`_connect_player`, and title display. It returns:

```gdscript
{
    "music": AudioStreamWAV,   # looping ~9.92 s track
    "sfx": { sound_name: AudioStreamWAV, ... }  # 20 effects
}
```

`Game._music_player.stream = built["music"]`, volume −8 dB, plays on launch.
`Game._sfx_players` has 8 `AudioStreamPlayer`s at −3 dB. `play_sfx(name,
volume_offset=0)` reuses a non-playing voice, else round-robins; a missing
name is silently ignored (so check spelling).

## Current audio specifications

- Sample rate: **22,050 Hz**, **16-bit little-endian mono PCM** via
  `PackedByteArray.encode_s16(byte_offset, sample)`.
- Normalization: `_to_wav()` scales the whole buffer so its peak is 0.88
  (unless lower); values are clamped to [-1, 1] before int16 conversion.
- Music length: **218,736 samples ≈ 9.92 s**. Loop settings:
  `AudioStreamWAV.FORMAT_16_BITS`, `loop_mode = LOOP_FORWARD`, `loop_begin = 0`,
  `loop_end = samples.size()`, `stereo = false`, `mix_rate = SAMPLE_RATE`.
- Total generation measured at **~519 ms** on this machine for music + all SFX
  in the original build. This is an acceptable title-load cost; re-measure if
  you make it much heavier.
- No `.wav`, `.ogg`, `.mp3`, `.tres` or `.import` audio files exist. Nothing
  needs importing or downloading.

### Music design (`build_music()`)

- `STEP = 0.31` seconds per melody step; `MELODY` has 32 entries (0.0 = rest).
  Frequencies are in **D major / pentatonic-friendly** territory:
  293.66 (D4), 329.63 (E4), 369.99 (F#4), 440.00 (A4), 493.88 (B4),
  587.33 (D5).
- Per melody step: a bell-like pluck with fundamental + 2nd/3rd partials,
  ~0.84 s decay, attack 12 ms, exp decay 3.6, added into a pre-sized mix.
- `BASS` pulses at steps 0, 8, 16, 24: 146.83 / 110.0 / 123.47 / 110.0 Hz
  (D3, A2, B2, A2), 2 s envelopes, fundamental + gentle 2nd partial.
- A very quiet sustained pad (146.83, 220.0, 293.66 Hz, 0.022 volume) with
  slow LFO and fades at loop edges.
- Peak normalization happens once in `_to_wav(mix, true)`.
- To change the tune: edit numbers in `MELODY` and `BASS`. Keep total steps and
  nested loop lengths consistent if you add/remove steps (the 32-step loop
  duration is derived from `MELODY.size()`). 0.0 is a rest. Use note frequencies
  (A4=440), not MIDI numbers.

### Sound effects (`build_sfx()`)

Current keys (20): `jump`, `dash`, `bonk`, `land`, `hurt`, `pickup`, `dewbloom`,
`quest`, `level_up`, `victory`, `deny`, `pulse`, `telegraph`, `slam`,
`boss_roar`, `talk`, `ui_click`, `ui_hover`, `save`, `gate`.

They are built from three primitives:

- `_sweep(duration, f0, f1, volume, wave="sine"|"triangle"|"square"|"saw",
  noise=0.0, seed_value=1, attack=0.01, decay_power=1.5, start_delay=0.0,
  vibrato_hz=0.0)` — frequency sweep with envelope, optional noise mix, delayed
  layering, vibrato.
- `_sequence(freqs, spacing, note_length, volume, wave="sine", decay_power=2.5,
  start_delay=0.0)` — arpeggio/chime; each note is a constant-frequency sweep
  added into a shared buffer.
- `_mix_arrays(parts)` — sums sample arrays of different lengths.
- `_to_wav(samples, looped=false)` — normalizes and encodes to `AudioStreamWAV`.

Examples of the sound language:

| Sound | Recipe | Where it plays |
| --- | --- | --- |
| `jump` | rising sine sweep 390→760 Hz, 0.18 s | player jump |
| `dash` | triangle 600→135 Hz + noisy sweep | Roll Tackle start |
| `bonk` | triangle 230→105 Hz + noise, 0.16 s | player hits enemy |
| `hurt` | low triangle sweep + noise | player takes damage |
| `pickup` | short two-note sine chime 880→1318.5 | stardust collect |
| `dewbloom` | 3-note rising chime 659/880/1109 | Dewbloom or Brass Heart collect, non-boss death reward |
| `quest` | 5-note triangle arpeggio 587→1319 Hz | quest milestones / boss intro / continue |
| `level_up` | 6-note rising triangle arpeggio + low swell | level-up |
| `victory` | longer 7-note melody with lower doubled layer | boss victory |
| `deny` | two low triangle bleeps | invalid Star Burst / respawn beat |
| `pulse` | rising sine 105→740 Hz + triangle + noise | Star Burst |
| `telegraph` | rising 190→360 Hz triangle, low volume | boss wind-up cue |
| `slam` | low triangle 92→32 Hz + noisy body | boss slam |
| `boss_roar` | low falling triangle/sine with vibrato | boss awakening / enrage |
| `talk` | two tiny sine blips | dialogue line start |
| `save` | 3-note chime | manual Save Game notification |
| `gate` | rising sweep + ascending 5-note sequence | Sun Gate opens |
| `ui_click` / `ui_hover` | short tiny chimes | all buttons via `GameUI.ui_sound` |

Where they are triggered: Player emits `sound_requested` for jump, dash, bonk,
hurt, pulse; Enemy emits for telegraph, slam, boss_roar; Game calls
`play_sfx("pickup")`, `"dewbloom"`, `"quest"`, `"level_up"`, `"victory"`,
`"gate"`, `"save"`, `"deny"`, `"talk"`, `"ui_click"`, `"ui_hover"`. Search
`play_sfx(` to see exact call sites.

Typical volume offsets in current calls:

- UI hover/click: `Game._on_ui_sound` → −4 dB
- jump/dash/hurt/etc. from Player: base −3 dB
- `talk`: −8 dB
- `pickup`: −6 dB
- `dewbloom` on death/victory: −5 dB
- `telegraph`: −5 dB; `slam`: −1 dB
- `victory`: no offset (base volume)

Music sits 8 dB under full scale; sound effects default −3 dB. Keep the balance
pleasant and not loud: most samples are normalized close to the same peak, and
the music player is intentionally lower.

## Add a new sound effect — safe recipe

1. Open `scripts/audio_synth.gd`, `build_sfx()`.
2. Add a dictionary entry using the helpers, e.g.:
   ```gdscript
   sfx["secret_found"] = _to_wav(_mix_arrays([
       _sequence([659.25, 987.77, 1318.51], 0.075, 0.36, 0.22, "triangle", 3.2),
       _sweep(0.3, 420.0, 780.0, 0.08, "sine", 0.08, 31, 0.02, 1.4),
   ]))
   ```
3. Call `play_sfx("secret_found")` at the event, often with a volume offset
   (e.g. `-4.0` for a UI-like cue).
4. Validate `scripts/audio_synth.gd` and `scripts/game.gd`.
5. Run the audio probe below. It prints counts/lengths and catches runtime
   synthesis errors quickly.

## Audio probe (fast, headless)

Skill resource: `.agents/skills/lumen-procedural-audio/scripts/audio_probe.gd`
→ run it as a project-relative script through the Godot tool:

```text
godot_run_headless(
  project_path="C:\\games\\godot\\ball_rpg\\ball-rpg",
  script=".agents/skills/lumen-procedural-audio/scripts/audio_probe.gd",
  timeout_ms=30000
)
```

It loads `res://scripts/audio_synth.gd`, calls `build_all()`, prints sample
counts/durations, missing keys, peak amplitudes, and total build milliseconds.
No audio files are written. Headless Godot uses a dummy audio driver but still
constructs streams normally, so this verifies code/format data.

For real playback, use `godot_run_project`, then `godot_command eval` to call
`play_sfx("your_sound")` on the game and listen/watch for errors. Check
`godot_get_debug_output` for any audio-related stderr.

## Tuning and debugging notes

- **Never** use `PackedByteArray.encode_s16` byte offsets stepping by 1; each
  sample uses **2 bytes**. Loop `bytes.encode_s16(i * 2, value)`.
- `loop_end` is measured in **samples**, not bytes. Keep it equal to
  `samples.size()`; otherwise the loop cuts or skips.
- Sweep/generation functions rely on a 0.0..1.0 `t` over `length`; avoid
  durations < ~0.02 s or `attack` longer than the sound.
- If you change `SAMPLE_RATE`, rebuild everything; durations stay tied to
  `SAMPLE_RATE`. Lower sample rates build faster but dull high sparkle.
- Build time is dominated by nested GDScript loops. If adding much longer
  music, keep an eye on startup — render fewer samples, shorter notes, or add a
  cached `.tres`/binary stream only if the user approves non-procedural assets.
- Synthesis is deterministic (fixed RNG seeds in `_sweep`; fixed melody/bass).
  `AudioSynth._sweep` uses `seed_value * 9187 + 13`.
- Music is generated fresh whenever the scene is (re)loaded; `Return to Title`
  and `Return to Title` from ending reload the scene. That is intentional and
  costs ~0.5 s.
- `GameUI._on_any_button` isn't the mechanism anymore: `_button()` connects
  pressed/mouse-enter/focus to `ui_sound.emit(...)`; Game routes that to
  `_on_ui_sound`. If you add buttons without `_button()`, wire a sound yourself.
- Sound is **not** streamed from disk; there are no `.import` steps. External
  recorded assets would be a new direction: ask the user, check licensing, add
  proper attribution and audio import settings, and update README.
- If playback gets silent after edits, first check that the key name exists in
  `_sfx_streams`, then whether `play_sfx` was called (silent missing keys are
  ignored by design), then read `godot_get_debug_output`.

## Before you call it done

- `audio_probe` builds cleanly, prints 20+ sounds and ~10 s music with a healthy
  peak (<=1.0) and build time around the prior ~0.5 s.
- The chosen sound is called at the right event and does not obscure dialogue
  music; adjust `volume_offset` if it dominates.
- Full `tests/smoke_test.gd` still passes 114/114 (or your updated count).
- No audio files, temporary probe files, or debug images are left behind.
- README’s sound/music count or controls remain accurate if you changed them.

Have fun composing. The island sounds like a music box at dusk because every
note here is a few lines of sine waves. ♪
