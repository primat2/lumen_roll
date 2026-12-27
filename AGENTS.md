# AGENTS.md — Lumen Roll field guide

Welcome, future agent. You are working in **Lumen Roll**, a complete little
ball RPG made in **Godot 4.8** for a kind, novice creator who cares about this
project. Be friendly and explain things plainly. The player-facing guide is
[`README.md`](README.md); this file is your maintenance manual.

## The short version

- **Game:** a cosy third-person 3D RPG in which Pip, a lantern orb, rolls
  around Auralune, helps three keepers, opens the Sun Gate, and frees the
  Wilted King.
- **Everything is built in code.** The main scene has one root node and a
  script. The island, characters, UI, title art, icon, music, and sound effects
  are original and procedural. There are no external art or audio packs.
- **Project root:** `C:\games\godot\ball_rpg\ball-rpg`. There is **no `.git`
  repo** and the project was built directly rather than through task-center
  worktrees. Do not initialize Git or create/push commits unless the user asks.
- **Engine:** Godot **4.8.stable.steam**, GL Compatibility renderer, Jolt
  Physics, logical viewport 1280×720. The engine executable used in this
  session is
  `C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe`.
  It is persisted in the godot-bridge profile via `godot_set_engine_path`.
  If a Godot tool says no engine path is configured, **ask the user for the
  real `.exe` path**; do not search the disk for Godot.
- **Current verified baseline:** `tests/smoke_test.gd` passes **114 checks,
  0 failures**. README, skills, and screenshots are current. The build removed
  its test save and the automation autoload. **If a save exists now, treat it
  as the user’s real journey and preserve it.**

## Hard rules

1. **Launch Godot only through `godot_*` tools.** `godot_run_project`,
   `godot_run_headless`, `godot_headless_op`, etc. Never run `godot` from
   `pwsh`/bash: the Windows file sandbox blocks its `user://` writes and the
   engine can crash with signal 11. Never kill a game process yourself.
2. **Never edit a live game’s UI by fighting capture.** Use the game’s methods
   (`start_new_game()`, `_try_interact()`, `advance_dialogue()`, etc.) through
   `godot_command` `eval`, or real input events via `key_press`/`key_hold`.
   The default run has `debug:false`, so `eval` works.
3. **Do not add `class_name` to GDScript files in this project.** The project
   was originally imported with an empty global class cache, so scripts use
   `preload("res://…")` constants instead (e.g. `const Palette = preload(...)`).
   `class_name` made `godot_validate_script` fail before an editor scan.
4. **No external assets without a reason and permission.** If the user asks for
   real textures, models, or recorded audio, that is a deliberate change of
   direction — check licensing and document the additions. The current game is
   entirely code-made and should stay that way unless asked.
5. **Keep saves safe.** `tests/smoke_test.gd` backs up any real save and
   restores it at the end. Do not remove `_backup_and_clear_save()` /
   `_cleanup_after_test()`. After manual/live playtests, delete any test journey
   you created (and only that test journey) so the user starts clean; never
   delete a pre-existing save (see “Save location” below).
6. **Clean up the bridge autoload before handoff.** `godot_run_project`
   auto-installs `res://autoload/mcp_interaction_server.gd` and adds an
   `[autoload]` section to `project.godot`. The delivered project has neither.
   After your last interactive run, stop the game, delete the autoload folder,
   remove that section, and run the headless smoke test again. Do not remove
   the autoload while you still need live commands — the next
   `godot_run_project` will put it back.
7. **Stop a managed instance with `godot_stop_project`.** It refuses external
   user/editor instances; tell the user to press F8 (or use
   `eval get_tree().quit()`) rather than killing their editor process.
8. **Keep the user’s work and saves intact.** Make targeted edits, re-run
   validation after changes, and never overwrite unrelated files.

## Quick start / commands that work

```text
# 1. Check Godot bridge access (read-only)
godot_ping

# 2. Static compile check (before launching anything)
godot_validate_script(script_path="scripts/game.gd",
                      project_path="C:\\games\\godot\\ball_rpg\\ball-rpg")

# 3. Fast full boot check (headless, quits after a few frames)
godot_run_headless(project_path="C:\\games\\godot\\ball_rpg\\ball-rpg",
                   quit_after=8)

# 4. Whole-game journey test (about 14–20 seconds; headless)
godot_run_headless(project_path="C:\\games\\godot\\ball_rpg\\ball-rpg",
                   script="tests/smoke_test.gd",
                   timeout_ms=90000)

# 5. Interactive run for live inspection / screenshots
godot_run_project(project_path="C:\\games\\godot\\ball_rpg\\ball-rpg",
                  wait_ms=30000)
# ... use godot_command eval / key_press ...
godot_stop_project()
```

The smoke test is the definition of working. It drives title → start → movement
→ gate collision → Luma → journal/pause → Moss → Tinker → Luma → boss →
ending → defeat/respawn → save → return to title → continue → fresh start.
It prints one line per check and exits non-zero on failure. A normal result ends
with `=== RESULT: 114 checks, 0 failure(s) ===`. (A harmless ObjectDB leak
warning sometimes appears at forced SceneTree exit; it is not a test failure.)

## Tools actually used to build this game

This is the truthful tool list from the original build, so you can reach for
the same things. Names match the tool names in this environment.

### Godot bridge (the main creative instrument)

| Tool / command | What it was used for | Lessons / gotchas |
| --- | --- | --- |
| `godot_set_engine_path` | Saved the user-provided Godot executable to the profile. | Only use after asking the user if unset. Never search the disk for it. |
| `godot_ping` | Read-only plugin/version check, and whether a game is listening on port 9090. | It returned plugin **0.3.0**, `game_running:false` before launch. |
| `godot_manage_autoloads`, `godot_manage_input_map`, `godot_manage_export_presets` | Initial read-only project survey. | All returned empty in the fresh starter project. Input actions are registered at runtime by `scripts/controls.gd`, not via the plugin. No export preset exists yet. |
| `godot_headless_op` | One early engine-path/UID probe (`get_uid`). | It takes `params`, not a `file_path` argument. It is no longer part of the normal workflow. |
| `godot_validate_script` | Compile-checked every GDScript file during development. Fast catch for syntax/type errors before launching. | If a game is running on 9090, its stderr may add “Failed to listen on port 9090” noise. Do not add `class_name` (see rule 3). |
| `godot_run_headless` | `tests/smoke_test.gd` (114 checks), plus an early `tests/audio_probe.gd` timing probe (removed). `quit_after=8` checks main-scene boot. | Always make scripts call `quit()` or use `quit_after` so the run is bounded. Headless boot has no display/mouse; logic and UI still instantiate. |
| `godot_run_project` | Interactive runs of a temporary `scenes/world_preview.tscn` during world tuning and of the final main scene. | **Auto-installs the MCP autoload.** Use `scene` to launch a preview scene. Clean up afterwards (rule 6). |
| `godot_command` → `eval` | The power tool: set up test state, teleport Pip, call quest callbacks, read state dictionaries, capture viewport PNGs, inspect UI positions, toggle environment properties. | Wrap statements in a function with an **explicit `return`**; e.g. `var s = get_tree().current_scene\nreturn s.state`. Never use `return` in single-expression style without locals if it fails to infer. A freed-object access returns `null` and logs an error; read `godot_get_debug_output`. |
| `godot_command` → `key_press`, `key_hold`, `key_release` | Real `InputEventKey` keyboard tests: Enter to click the focused title button, hold W to roll, press E to talk, Tab/Esc to move menus. | `key_press` auto-releases after a frame; `key_hold` stays held until `key_release`. Real key events proved the runtime bindings. |
| `godot_command` → `get_scene_tree` | One early hierarchy check. | Its output is enormous (1,500+ nodes, and it dumped 60KB). **Do not print the whole tree.** Prefer targeted `find_children`, `eval` summaries, or named paths. |
| `Engine.get_frames_per_second()` via `eval` | Framerate reading during live checks; reported 60 FPS at 1280×720. | The `godot_command` `get_performance` command itself was not used. |
| `godot_get_debug_output` | Read `stdout`/`stderr` from the live run; found and fixed missing input actions, eval mistakes, and freed-lambda warnings. | Incremental between calls. Read after every live state change if something returns `null`. |
| `godot_stop_project` | Stopped our managed preview/main runs. | Only stops plugin-managed instances. |
| `godot_screenshot` | One title/world screenshot during preview. | Returned a ~323KB base64 blob; impractical for context. **Prefer `eval` → `get_viewport().get_texture().get_image().save_png("res://screenshots/name.png")`**. It saved 60 FPS 1280×720 PNGs fine. |

### File, shell, and analysis tools

| Tool | What it was used for | Notes |
| --- | --- | --- |
| `read` | Reading every edited source, `project.godot`, docs, and skill references. | Read before overwriting or editing existing files. The tool shows line numbers; README/AGENTS links can use relative paths. |
| `glob` | Discover files, screenshot assets, skill references. | No `class_name` cache files are needed; `.godot/` has generated caches. |
| `grep` | Find symbols, unused strings, docs facts. | Use it rather than shell grep/rg. |
| `apply_patch` | Created all source files, shaders, UI, README, screenshots list, and tests; made most edits. | Best for multi-file changes and larger coherent hunks. Preview still validates syntax and runtime separately. |
| `edit` | Small targeted replacements (`LumenPalette` → `Palette`, a typo in an enemy ternary, etc.). | Read a file before editing. `replace_all` was used once. |
| `pwsh` | Directory/file listing and cleanup, checking Python libraries, pip installing screenshot helpers, and reading the temporary save file. | **Never use it to launch Godot.** Initial `Get-ChildItem` failed with a sandbox ACL grant error under `workspace-write`; the user later switched the session to full access, after which shell commands worked normally. Do not hand-edit ACLs if that returns; use the sandbox diagnostic guidance. |
| Python 3.14 + **Pillow** + **rapidocr_onnxruntime** | Local screenshot analysis because the model used for the build could not accept image input (`read_image` returned “model does not declare image input”). `Pillow` gave color grids/pixel samples; RapidOCR extracted visible UI text and bounding boxes. | These are developer-only helpers, not game dependencies. They were pip-installed during the original build. Reusable scripts now live in the `lumen-godot-qa` skill’s `scripts/` folder. Use OCR + pixel statistics to catch clipping, blank frames, and wording, but know they are not a substitute for human eyes. |

### Skills/docs and coordination tools (used, but not game runtime)

- `skill` loaded `diagnose-windows-sandbox-acl` (when the initial shell listing
  hit the sandbox) and later `dsh-doc` while writing these instructions.
  Installed DSH docs confirm root `AGENTS.md` is loaded as workspace guidance
  and project skills live at `.agents/skills/<kebab-name>/SKILL.md`.
- `ask_user_question` asked for the Godot executable and was answered with the
  Steam path above.
- `create_goal`, `get_goal`, `update_goal` tracked the long build objective;
  `todo_write` tracked phases; `present` published README and screenshots at
  the end. These are session-management tools, not required for small edits.
- `list_subagent_models` was called once to see whether a vision-capable
  subagent existed; only the same text-only model family was offered. That is
  why QA used OCR/pixel inspection instead of a second pair of eyes.
- **Not used:** CUA/computer-use, web search/fetch, subagents/workflows,
  task_center, plugin_manager, schedules, Office tools, external image
  generators, Blender, or recorded-audio libraries. The Godot editor GUI was
  never driven; the game and its art were authored directly in code.

## Where everything lives

| Path | Role / edit this for… |
| --- | --- |
| `project.godot` | App name, main scene, 1280×720 window, GL Compatibility, Jolt, MSAA 2×, original icon. Do **not** leave an `[autoload]` block after live runs. |
| `scenes/main.tscn` | Empty `Node3D` root with `scripts/game.gd` attached; everything else is built in code. |
| `scripts/game.gd` | State machine (`TITLE`, `PLAYING`, `DIALOGUE`, `PAUSED`, `JOURNAL`, `ENDING`, `CUTSCENE`), save/load, quests, dialogue, NPC interaction, camera, combat helpers, audio routing, dynamic spawning. Edit story/hints/camera here. |
| `scripts/player.gd` | Pip visuals, custom face/star, CharacterBody rolling/jump, Roll Tackle, hurt/iframes, levels, Spark, Star Burst request, save data. Tune constants near the top; base stats in `reset_for_new_game()`. |
| `scripts/world_builder.gd` | All 3D art and lighting. `_build_*` methods per area, cached `_mat`/mesh helpers, NPC/pickup/quest/enemy specs, procedural grass MultiMeshes, sky drift. |
| `scripts/enemy.gd` | Grumble/Crystalback/King models, state AI, boss slam + recovery + enrage, health labels, rewards. Boss stats are in `setup()` under `"boss"`; boss hint text in Game/UI. |
| `scripts/npc.gd` | Handbuilt Luma/Moss/Tinker models, eyelash/blink geometry, hover/ring animation, facing. |
| `scripts/pickup.gd` | Stardust, Dewbloom, Brass Heart models; bob/spin; visibility. |
| `scripts/fx.gd` | One-shot bursts (`CPUParticles3D`), `TorusMesh` rings, telegraph discs, `Label3D` damage numbers, level-up, pulse, death. Everything self-cleans. |
| `scripts/audio_synth.gd` | Procedural music + all SFX. `build_all()` runs once at Game `_ready()`. |
| `scripts/controls.gd` | Runtime keyboard + gamepad InputMap actions. Add new keys here (and README controls table). |
| `scripts/palette.gd` | Shared colour constants (`Color("#hex")`) for world, UI, particles. |
| `ui/game_ui.gd` | CanvasLayer UI built in code: title, HUD, dialogue, toasts, banner, damage flash, fade, pause, how-to, journal, confirm-new, ending, button styles. |
| `ui/minimap.gd`, `ui/emblem.gd` | Immediate-mode CanvasItem drawing (`_draw`/`queue_redraw`): map, markers, story diamonds; animated logo orb. |
| `shaders/sky.gdshader`, `shaders/barrier.gdshader` | Storybook dusk sky w/ stars & sun; oscillating amber Sun Gate. |
| `tests/smoke_test.gd` | The 114-check end-to-end headless journey, including backup/restore of any user save. |
| `screenshots/` | Seven curated captures: `title.png`, `gameplay.png`, `dialogue.png`, `journal.png`, `howto.png`, `pause.png`, `ending.png`. |
| `README.md` | User-facing guide, walkthrough, tweak recipes, testing command, limitations. Keep it in sync with real changes. |

## How the original art was made (short version)

**Load the `lumen-procedural-art` skill before visual edits.** In brief:

- **World:** `world_builder.gd` assembles cached `SphereMesh`, `CylinderMesh`,
  `TorusMesh`, `BoxMesh`, `QuadMesh` into the island, plaza, three districts,
  floating islands, clouds, trees, crystals, path dots, big crystals, and
  grass/flowers via `MultiMeshInstance3D`. No imported models.
- **Characters:** `player.gd`, `npc.gd`, `enemy.gd`, `pickup.gd` build
  characters from small primitive children, using `StandardMaterial3D`
  (`albedo_color`, `emission_enabled`, `emission_energy_multiplier`,
  `roughness`, `metallic`, `shading_mode`). The face is separate from the
  rolling body so it stays upright; props/faces animate in `_process`.
- **Effects:** `fx.gd` CPUParticles3D + billboarded `QuadMesh` sprite bursts,
  scaled `TorusMesh` shockwaves, cylinder telegraph discs, floating Label3D
  numbers. Tween-owned objects are freed by tween callbacks; safety timers
  must capture an instance **id**, not a freed Node (the original bug caused
  “Lambda capture at index 0 was freed” warnings).
- **Lighting:** final key light **0.56**, fill **0.10**, ambient **0.25**,
  Filmic tonemap/exposure **1.0**, glow intensity **0.42** / threshold **1.0**,
  fog density **0.0035**, `fog_sky_affect = 0.0`. The first pass over-lit
  everything into cyan-white; fog without `fog_sky_affect=0` erased the sky.
  These values are deliberate — check screenshots before changing them.
- **2D screens:** built entirely from Controls in `game_ui.gd`
  (`PanelContainer`, `VBox/HBox/Grid/CenterContainer`, `Label`, `Button`,
  `ProgressBar`, `ColorRect`, `GradientTexture2D`), styled with `StyleBoxFlat`
  and `SystemFont`. Emblem/minimap use `_draw` with circles, polygons, arcs,
  polylines, and `draw_string`.
- **Composition:** the title camera sits at target `Vector3(-6.2, 2.35, 0.2)`
  (see `_update_title_camera`); this places the Sunstone at about
  `(899, 364)` on a 1280×720 screen and Luma about `(1123, 562)`, so the left
  gradient backs the title text and the right third shows the world. Title
  gradient offsets are `[0.0, 0.30, 0.50, 0.76]`. The title content is at
  `(58, 38)` and was verified to fit.
- **Important readability rule:** the model that built this could not view
  images. Do not claim visual quality just from a successful save. Use
  `eval` to capture PNGs and then OCR/bounding-box or color-map inspection;
  if a human or vision-capable model is available, ask them to glance at the
  screens too. See `lumen-godot-qa`.

## How the music and sounds were made (short version)

**Load the `lumen-procedural-audio` skill before audio edits.**

- `scripts/audio_synth.gd` is a tiny software synth. It builds an
  `AudioStreamWAV` from `PackedFloat32Array`s of sine/triangle waves and noise,
  then encodes 16-bit little-endian mono PCM at **22,050 Hz** with
  `PackedByteArray.encode_s16`. Output peaks are kept at or below 0.88 (the
  music's natural peak is lower).
- `MELODY` = 32 frequencies (0 = rest), `STEP` = 0.31 s, `BASS` = four low
  pulses. `build_music()` layers bell-like partials, bass, and a quiet pad,
  sets `loop_mode = LOOP_FORWARD`, `loop_begin = 0`, `loop_end = sample_count`.
  It is **218,736 samples (~9.92 s)** and builds in about **0.5 s total** for
  music + 20 effects on this machine.
- `build_sfx()` makes 20 named streams with `_sweep`, `_sequence`, `_mix_arrays`:
  `jump, dash, bonk, land, hurt, pickup, dewbloom, quest, level_up, victory,
  deny, pulse, telegraph, slam, boss_roar, talk, ui_click, ui_hover, save,
  gate`. `game.gd` has `play_sfx(name, volume_offset)` using an 8-voice
  `AudioStreamPlayer` pool; music plays on a dedicated player at −8 dB.
- No audio files or `.import` entries exist. To add a sound, add a dictionary
  entry built from the helpers and call `play_sfx("your_name")`; use the same
  naming pattern and test audio construction headless.

## QA and definition of done

1. Edit the smallest useful set of files; prefer the existing helpers and
   palette. Keep `class_name` out of scripts.
2. Run `godot_validate_script` on each changed `.gd`.
3. Run `godot_run_headless` with `script="tests/smoke_test.gd"` and
   `timeout_ms=90000`. Expect **114/114** until you intentionally change test
   coverage; if you add checks, update README and this file’s count.
4. For UI/camera/art changes, run interactively, capture PNGs via `eval`
   (not `read_image` if text-only; not `godot_screenshot` base64),
   inspect with the QA skill’s OCR/pixel scripts, and read
   `godot_get_debug_output` for stderr/warnings. Check all affected screens:
   title, start, dialogue, journal, how-to, pause, ending.
5. If you live-tested, stop the game, remove the bridge autoload
   (`project.godot` `[autoload]` block + `autoload/` folder), and run the
   headless test once more. Confirm no **test** save is left behind (a
   pre-existing user save must still be there) and no `world_preview`/dev
   images are sitting in the project.
6. If behaviour, controls, or the walking path changed, update `README.md`
   and (when persistent guidance changes) this file/skills.

### Save location

`ProjectSettings.globalize_path("user://lumen_roll_save.json")`, which on this
machine was:
`C:\Users\user\AppData\Roaming\Godot\app_userdata\Lumen Roll — A Ball RPG\lumen_roll_save.json`.
The smoke test destroys any test save **it** makes, restores a pre-existing
real save, and turns off the close-window autosave before quitting so the test
journey is not written back. After manual play, remove the test save manually
only if you are sure it is the one you created and the user did not have one
before. A save present at handoff or on arrival is the user’s real progress;
do not delete it without asking.

## Known current limits

- No standalone exported `.exe` has been made; the user runs it with **F5** in
  Godot 4.8. Export templates/preset are not configured.
- All game text is English. Fonts come from `SystemFont` (Arial Rounded/
  Trebuchet/Segoe fallback) and the Godot default fallback; the build was
  tested on Windows. No localization layer.
- No in-game graphics/audio settings, controller remapping, or difficulty
  selector. Difficulty can be tuned by editing constants (see README).
- The title/idle camera is authored for 1280×720; UI uses containers and
  anchors in many places, but a new aspect ratio deserves a screenshot check.
- Most art is untextured primitive geometry. That is the intended storybook
  style, not missing textures.
- The lighting model and sky are tuned for GL Compatibility; switching
  to Forward+ or raising light energies will change the look and needs new
  visual verification.

## Project-local skills — load these when relevant

The folder `.agents/skills/<name>/SKILL.md` is in the project root. DSH discovers
it automatically; files nested deeper are not discovered. Frontmatter uses
`name`, `description`, optional `whenToUse`.

| Skill | Load it when… |
| --- | --- |
| `lumen-procedural-art` | You are changing the world, characters, effects, lighting, title camera, UI styling, or any handmade visuals. |
| `lumen-procedural-audio` | You are changing the music loop, adding/tuning sound effects, or debugging audio playback/build time. |
| `lumen-godot-qa` | You are launching/testing the game, capturing or inspecting screenshots, using godot-bridge `eval`/input, or preparing a handoff. Includes reusable OCR and pixel-map scripts. |

Use the `skill` tool with the exact name to load the full body. Start with
`AGENTS.md` + README, then load the one or two skills that match your task.

## A final note for the next pair of hands

The user is a novice creator who treasures this little game. Take a moment to
explain what you changed in plain language, keep the magic visible, and leave
the workspace cleaner and friendlier than you found it. Thank you. ✦
