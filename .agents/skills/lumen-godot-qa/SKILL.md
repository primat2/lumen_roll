---
name: lumen-godot-qa
description: Launch, drive, test, and visually verify Lumen Roll through godot-bridge tools; includes headless smoke testing, live eval/keyboard/input recipes, screenshot capture, OCR and colour-map inspection, save auditing, and clean handoff.
whenToUse: Use when launching or testing the game, exploring live state, taking screenshots, checking UI text/layout without image input, investigating Godot bridge errors, or preparing the finished project for the user.
---

# Lumen Roll — Godot testing, screenshots, and clean handoff

This is the working QA playbook for the project. It assumes `AGENTS.md` has
been read (especially the Hard rules). All commands below are **tool calls**,
not shell commands to run `godot`. The Godot plugin tools go through the
unconfined subprocess service, which is the only safe launch channel on this
Windows setup.

## Engine path and tools

- Project root: `C:\games\godot\ball_rpg\ball-rpg`.
- Engine: `C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe`
  (Godot 4.8.stable.steam). It was saved to the godot-bridge profile with
  `godot_set_engine_path`.
- If a tool says **“No Godot engine path is available”**, ask the user where the
  real executable is and save it with `godot_set_engine_path`. Do not search
  the filesystem for Godot.
- Default `godot_run_project` debug mode is `false`, so `godot_command eval`
  works. Do not use `debug:true` for ordinary tests — it enables the debugger,
  disables eval, and turns script errors into terminated runs. Use
  `godot_run_headless` for multi-frame error stacks.
- Port 9090 is shared. If another project or a user's editor-run game owns it,
  `godot_run_project` may adopt an external instance or choose another port.
  **Never kill Godot processes.** `godot_stop_project` only stops a managed
  instance. Use F8 in the editor for user-run instances.
- The delivered project has **no `[autoload]` block** and no `autoload/` folder.
  `godot_run_project` reinstalls `res://autoload/mcp_interaction_server.gd`
  and edits `project.godot`; remove both again before handoff (see cleanup).

## Three verification levels

1. **Static compile:** `godot_validate_script(script_path="scripts/x.gd",
   project_path=ROOT)`. Use after every `.gd` change. If a game is live on
   port 9090 you may see a harmless `McpInteractionServer: Failed to listen on
   port 9090` line in its stderr. Never add `class_name` to project scripts
   (see AGENTS.md).
2. **Full logic/journey:** `godot_run_headless(project_path=ROOT,
   script="tests/smoke_test.gd", timeout_ms=90000)`. This is fast (~15–20 s),
   no window, ~114 checks, exits 0 on success. It starts by backing up any
   real save and clearing it, and ends by restoring it. Don’t remove those
   helpers. Output goes to stdout; if it stalls, a test assertion/property
   error broke the coroutine — check debug output or run with a timeout and
   inspect line numbers.
3. **Interactive live check:** `godot_run_project(project_path=ROOT,
   wait_ms=30000)`. This is the only level with real rendering/animation/audio
   and input capture. Use `godot_command` with `eval`, `key_press`, etc., then
   `godot_get_debug_output`, then `godot_stop_project`.

For a fast boot smoke without the whole story:
`godot_run_headless(project_path=ROOT, quit_after=8)`.

## Driving a live game with `godot_command`

### `eval` rules

The eval wrapper compiles your code as the body of `_run():`; it runs in a
temporary Node under the MCP autoload. **Return a value explicitly** so the
tool result is useful.

```gdscript
var s = get_tree().current_scene
return {
    "state": s.state,                       # 0 TITLE, 1 PLAYING, 2 DIALOGUE,
                                            # 3 PAUSED, 4 JOURNAL, 5 ENDING, 6 CUTSCENE
    "player": s.player.global_position,
    "hp": s.player.hp,
    "quest": s.ui._quest_title.text,
}
```

- For multi-statement code, use locals and an explicit `return`. Do not write
  bare expressions without returning anything unless you only need side effects.
- A `result` of `null` **can mean a runtime error** stopped your code. Check
  `godot_get_debug_output` for the stack trace, fix, then re-run. Missing node
  paths and freed objects are common causes.
- `await get_tree().process_frame` (twice is safest) before capturing visuals or
  reading container sizes after UI text changes. `await get_tree().physics_frame`
  when you need physics/positions to settle.
- Example state probe after a click:
  ```gdscript
  await get_tree().process_frame
  var s = get_tree().current_scene
  return {"hud": s.ui._hud.visible, "state": s.state,
          "title": s.ui._title_root.visible,
          "bottom_controls": s.ui._controls_panel.visible}
  ```
- Avoid calling `get_scene_tree` on the whole game: the world has 1,500+ nodes
  and the result is huge. Instead use targeted queries such as:
  ```gdscript
  var s = get_tree().current_scene
  var names = []
  for e in s.enemies:
      if is_instance_valid(e):
          names.append("%s hp=%.0f" % [e.enemy_id, e.hp])
  return names
  ```
  or `find_children("*", "Button", true, false)` and return
  `.map(func(b): return b.text)`.

Useful live-test methods on the current scene (`Game`):

- `start_new_game()`, `continue_game()`, `pause_game()`, `resume_game()`,
  `open_journal()`, `close_journal()`, `return_to_title()`, `quit_game()`.
- `_try_interact()`, `advance_dialogue()`, `_talk_to("luma"|"moss"|"tinker")`.
- `save_game(false)`, `_read_save()`, `_refresh_all()`.
- `_compute_quest()` → dictionary with title/objective/hint/targets;
  `get_quest_targets()` → array of dictionaries with `pos`.
- Scene data: `s.flags`, `s.defeated_ids`, `s.collected_ids`, `s.pickups`
  (`id→Pickup`), `s.enemy_nodes` (`id→Enemy`), `s.enemies` (array),
  `s.npcs` (`id→NPC`), `s.world`, `s.ui`, `s.player`, `s.fx`, `s.camera`.
- UI private references (used only for QA, don’t depend on them in game code):
  `s.ui._title_root`, `_hud`, `_quest_panel`, `_dialogue_panel`,
  `_journal_root`, `_pause_root`, `_howto_root`, `_ending_root`, `_prompt_cache`,
  `_bottom_hud_suppressed`, etc. UI methods are safer:
  `show_title`, `begin_play`, `show_dialogue`, `hide_dialogue`, `set_quest`,
  `set_prompt`, `notify`, `show_banner`, `show_pause`, `show_howto`,
  `show_journal`, `show_ending`, `update_vitals`, `update_boss`.

### Real inputs

- `godot_command command="key_press" params={"key":"ENTER"}` sends a real
  `InputEventKey` press and auto-releases after a frame. On the title, Enter
  activates the focused **Begin** / **Continue** button (if focus has been
  assigned). Use `{"action":"interact"}` to exercise the action equivalent.
- `key_hold {"key":"W"}` / `key_release {"key":"W"}`: verified to roll Pip from
  the spawn to Luma. Hold movement actions rather than tapping: acceleration
  and physics use `Input.get_vector`.
- `key_press {"key":"E"}` opened Luma’s dialogue; after that, E/Space/Enter
  advance. `TAB` opens/closes the journal; `ESC` pauses/resumes; `F` requests
  Star Burst once unlocked and Spark is 100%.
- In a headless test you can also synthesize `InputEventAction` and feed it to
  `Input.parse_input_event` (the game accepts Action events in
  `_unhandled_input`). Example helper:
  ```gdscript
  func _tap(action: String) -> void:
      var down := InputEventAction.new()
      down.action = action
      down.pressed = true
      Input.parse_input_event(down)
      await process_frame
      await process_frame
      var up := InputEventAction.new()
      up.action = action
      up.pressed = false
      Input.parse_input_event(up)
      await process_frame
  ```
- For held movement in a headless script use `Input.action_press("move_forward")`
  followed by physics frames and `Input.action_release(...)`.
- For teleporting near a target and interacting:
  ```gdscript
  s.player.invulnerable = 30.0
  s.player.global_position = s.world.npc_spots["luma"] + Vector3(-1.8, 0.78, 0.2)
  s.player.velocity = Vector3.ZERO
  await get_tree().physics_frame
  await get_tree().process_frame
  s._update_interaction()
  # then either s._try_interact() or send a real E key_press
  ```
  An `invulnerable` value also grants time to set up tests; remember to reset it
  to 0 when testing real damage/dodge behavior.
- Clicking UI buttons in tests: `s.ui._continue_button.pressed.emit()` or
  `s.ui._save_button.pressed.emit()` calls the wired callbacks and sounds without
  needing mouse capture. Real `key_press` covers the critical keyboard path.

### Teleport / shortcut states used in builds

- Spawn: `s.world.spawn_point` → `Vector3(3.0, 0.9, 7.2)`;
  it settles at y≈0.77. Luma is ahead at (3.7, 4.0).
- Moss: `s.world.npc_spots["moss"] ≈ (-20.3, 0.05, 8.1)`; Tinker ≈
  `(20.1, 0.05, 8.0)`.
- Gate collider: `s.world._gate_body`; closed `collision_layer == 1`, open 0.
  To check physical blocking, teleport to `(0, 0.82, -10.6)`, set `_yaw=0`,
  hold `move_forward` ~55 physics frames; closed should stop around z≈-11.2.
  Opening is checked through Luma completing both keeper quests.
- Quick flags brute force for screenshot staging (not a substitute for the
  smoke test): set keys on `s.flags`, call `s._refresh_all()`, e.g. a full
  ending visual loadout, then `s.ui.show_ending(...)`.
- Do not directly call `_finish_*_dialogue` unless you also account for the
  state and UI transitions; real dialogue flow is covered in the smoke test.

## Visual capture and inspection

### Capture PNGs the efficient way

`godot_screenshot` returns a huge base64 blob (~323 KB text in the original
run) into your context. **Do not use it for routine checks.** Capture from the
live viewport via `eval` instead:

```gdscript
var s = get_tree().current_scene
await get_tree().process_frame
await get_tree().process_frame
get_viewport().get_texture().get_image().save_png("res://screenshots/gameplay.png")
return true
```

Put temporary captures in `res://screenshots/_check*.png`; delete them when
done. Curated public captures are:
`title.png`, `gameplay.png`, `dialogue.png`, `journal.png`, `howto.png`,
`pause.png`, `ending.png`.

### What to do if the model is text-only

The model used to build Lumen Roll could not accept image input
(`read_image` failed with “model does not declare image input”). We still
verified UI layout and wording using local Python helpers. If your model
supports images, use `read_image` directly — and still run OCR for clipping.
If you are text-only, do **not** claim to have visually admired a screenshot;
say what you measured.

Two helpers live in this skill’s `scripts/` folder:

```powershell
python .agents\skills\lumen-godot-qa\scripts\ocr_text.py screenshots\title.png
python .agents\skills\lumen-godot-qa\scripts\pixel_map.py screenshots\gameplay.png 96 32
```

They need `Pillow` and `rapidocr_onnxruntime` (pip-installed during the build;
they are developer-only tools). If missing:
`python -m pip install pillow rapidocr_onnxruntime`.

**OCR output** gives each text span with a bounding box like
`(203,38)-(367,57) 0.78 | BALL`. Use it to check:

- All expected words/labels appear (some symbols like ✦, ·, — may be dropped or
  read oddly; spacing between words is frequently collapsed — judge meaning and
  bounds, not exact spacing).
- Bounding boxes stay inside their panel and inside 1280×720. A line ending past
  x≈1275 or y≈715 is clipped.
- Buttons, quest tracker, vitals, controls, minimap, prompts all appear when
  designed and disappear when hidden.
- Dialogues hide the bottom controls/minimap via `_bottom_hud_suppressed`;
  confirm `controls_visible=false`, `minimap_visible=false` in eval.

**Pixel map output** prints the legend, a grid of nearest-palette letters
(each cell is sampled from the resized screenshot), exact RGB samples, and top
colour buckets. Use it to catch:

- blank/black frames or a missing 3D world;
- washed-out lighting (large parts of the grid becoming `W`/`C`/`l` everywhere);
- whether the title’s dark gradient leaves the right side bright and readable;
- whether UI panels are drawn in the expected corners.
  It is not a human visual judgement; see the source image when possible.

For exact colours/luminance, run a small inline Python snippet with Pillow —
for example, sample pixels every 80 px and print their RGB hex values, or count
how many pixels have `max(r,g,b) > 150`. Useful checks include
`Engine.get_frames_per_second()` returning ~60 via eval, and reading
`s.ui._*_panel.position/size` before/after changes.

### Real screenshot dimensions and current layout facts (1280×720)

- Title content size: 558×450 with no save; 558×517 with **Continue**; starts
  at (58,38). Footer around y686–704.
- Title projection checks: Sunstone ≈ (899,364), Luma label ≈ (1123,562), Pip
  ≈ (1150,662), camera FOV 53. (These depend on the title camera at
  `target=(-6.2, 2.35, 0.2)`.)
- Dialogue panel currently 920×165 at (180,531); bottom HUD is hidden while
  dialogue is open.
- How to Play panel 960×576 at (160,72); Pause 500×556 at (390,82); Journal
  940×619 at (170,50); Ending 860×505 at (210,107), ending at y=612. Values were captured from
  the final layout and verified by OCR; they can shift with font metrics or
  added lines — re-query `panel.position/size`.
- Minimap panel ≈204×204 at bottom-right; vitals at top-left (22,18); quest
  tracker centered at top; notifications begin around (w−22−336, 118).
- Quest tracker height changes with wrapped hint lines; `_layout_all()` stacks
  the boss bar beneath it.

### Main UI flow for screenshots

1. Fresh boot → `screenshots/title.png`.
2. Press Enter or emit `s.ui._start_button.pressed` → wait ~3.5 s for banner and
   toast fade → hold W ~0.35 s toward Luma → `gameplay.png`.
3. Press E → `dialogue.png` (line 1/3; bottom HUD suppressed).
4. Advance 3× → Tab → `journal.png`.
5. Esc → pause root visible → `pause.png`; press `_howto_pause_button` (or from
   title `_howto_title_button`) → `howto.png`.
6. For the ending screenshot you can either finish the boss legitimately
   (see smoke test) or call `s.ui.show_ending({"level":5,"stardust":65,
   "defeated":8,"keepers":3})` for layout staging. Don’t save staged flags.

## Headless smoke test blueprint

`tests/smoke_test.gd` extends `SceneTree`, calls `_run.call_deferred()` from
`_init()`, loads `res://scenes/main.tscn`, attaches via
`root.add_child(scene); current_scene = scene`, then awaits frames/physics.
Highlights:

- `_check(condition, label, detail)` prints PASS/FAIL and counts failures;
  at the end prints `=== RESULT: 114 checks, 0 failure(s) ===` and calls
  `quit(0 or 1)`.
- `_backup_and_clear_save()` stores any pre-existing save text and removes it.
  `_cleanup_after_test()` first sets the live Game’s `flags["started"]=false`
  (so the close-window autosave does not recreate a fresh test journey on
  quit), removes the test save, and restores the saved journey text.
- Steps cover: title/menus → start → W movement/jump → closed gate collision →
  E dialogue through real InputEventAction → journal from play and pause →
  MOSS route and all Dewblooms → TINKER heart pickup and unlock → Luma gate
  open and physical pass → boss wake/enrage/adds/dodge/slam/victory ending →
  Keep Exploring → respawn (full HP, no lost gifts) → pause Save/Return to
  Title → Continue after reload → New Adventure confirmation → fresh reset.
- When adding tests, keep real input flow where it matters, and avoid peeking
  at private fields where a public method/outcome exists. Update README and
  AGENTS check counts if coverage grows.

## Save audit and handoff cleanup (do not skip)

### Save locations and behavior

- In-game path: `user://lumen_roll_save.json`.
- This machine:
  `C:\Users\user\AppData\Roaming\Godot\app_userdata\Lumen Roll — A Ball RPG\lumen_roll_save.json`
  (the em dash in the project name matters). Get it with
  `ProjectSettings.globalize_path("user://lumen_roll_save.json")` via eval.
- `Game._notification()` listens for `NOTIFICATION_WM_CLOSE_REQUEST` and
  saves when `flags.started` is true and state isn’t TITLE. **This means a
  live test will autosave on quit** — delete that test save after your manual
  playtest if the user had none before. Don’t delete a real journey.
- The original build removed its own test save before handoff. If a save is
  present when you arrive, assume it is the user’s real progress (they may
  have played or still have the editor open). Preserve it; the smoke test
  backs it up and restores it.
- The smoke test handles backup/restore and disables save-on-quit for its own
  test state; verify it restores any real save.

### Cleanup checklist after any live run

1. `godot_stop_project` (managed instance only; never kill processes).
2. Delete `autoload/mcp_interaction_server.gd` (and empty `autoload/` folder) if
   present, and remove the `[autoload]` block `McpInteractionServer=...` from
   `project.godot`. Confirm `project.godot` no longer mentions it.
3. Delete temporary captures (`screenshots/_check*.png`) and any temporary
   preview scene/script/tests you created. The original `world_preview` and
   `tests/audio_probe.gd` were removed before handoff; don’t recreate them
   permanently unless they serve the project.
4. Confirm the smoke-test save is absent if no pre-existing journey should
   remain. Use PowerShell only on the exact resolved path. Example:
   `Remove-Item -LiteralPath $save -Force` after asserting the path.
5. Run `godot_validate_script` on changed scripts and the full headless smoke
   test one last time (no running game → no port-9090 error).
6. Check `project.godot`, `Get-ChildItem` listing, `README.md`, AGENTS.md and
   skills if counts/controls/layouts changed. Confirm screenshots are current.

## Common failures and quick diagnosis

| Symptom | Likely cause / fix |
| --- | --- |
| `No Godot engine path is available` | Ask user; `godot_set_engine_path`. Don’t search disk. |
| Preview/main errors `InputMap action "move_*" doesn't exist` | You launched a custom scene that doesn’t include the game’s runtime action setup. Call `Controls.setup_input_map()` in that preview, or run the actual main scene. |
| Eval returns `null` with no expected data | Read `godot_get_debug_output`; a bad node path/type stopped `_run`. Fix and retry. |
| Huge scene-tree output | Don’t call `get_scene_tree` at root. Query specific nodes/arrays. |
| `Lambda capture at index 0 was freed` | In `fx.gd`, timers/transforms held object references; capture `get_instance_id()` and resolve with `instance_from_id`; don’t attach redundant free callbacks after tween queue_free. |
| Script validate fails `class_name` not declared | Project uses preloads; remove `class_name`, use `const Palette = preload("res://scripts/palette.gd")` etc. |
| Washed cyan image / flat lavender sky | Lighting is too high or `fog_sky_affect` wasn’t 0; read the art skill. Don’t just disable glow. |
| Headless test hangs/timeouts | A runtime script error aborted the coroutine before `quit()`. Read the headless stderr, fix, rerun. The tool summary may hide output on timeout; use shorter targeted probes. |
| Tests leave a save file | `Game._notification(WM_CLOSE_REQUEST)` autosaved the test state on quit; ensure `_cleanup_after_test()` sets `flags["started"]=false` before remove/quit and remove any leftover file once resolved. |
| `McpInteractionServer: Failed to listen on port 9090` during validate | A live game already owns 9090; harmless noise. Stop game first for clean validation. |
| Running project adopts `external:true` | An editor/user instance is already open. Do not kill it. Use its eval `get_tree().quit()` to stop only the game, or ask the user to press F8. |
| Temp save/test state in screenshots | Start new game from clean save or use the smoke test; for screenshots that’s harmless, but clean saves before handoff. |

## Final QA recipe (copy the sequence)

```text
1. godot_validate_script on every changed .gd
2. godot_run_headless(script="tests/smoke_test.gd", timeout_ms=90000)
3. godot_run_project(...)                         # interactive visual/audio/input
4. godot_command eval → capture PNGs; OCR/pixel check; key_press tests
5. godot_get_debug_output → expect no stderr
6. godot_stop_project()
7. remove autoload + temp files + test save; check project.godot/listing
8. godot_run_headless(script="tests/smoke_test.gd", timeout_ms=90000) again
9. README/AGENTS counts and screenshots match; `present` final files
```

You’ve got this. Keep the magic visible and leave the workspace tidy. ✦
