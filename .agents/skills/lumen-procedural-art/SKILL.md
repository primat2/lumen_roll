---
name: lumen-procedural-art
description: Create or revise Lumen Roll's visual art in code using Godot 3D primitives, procedural materials, particles, shaders, custom drawing, and Control-based UI; includes lighting, composition, and readability pitfalls.
whenToUse: Use before changing the world, characters, enemies, effects, title camera, lighting, colors, UI styling, screenshots, or any other handmade visual element.
---

# Lumen Roll — procedural art by hand

This game has no imported images, models, or textures. Its charm comes from
**clustered Godot primitives**, a warm palette, soft shapes, expressive faces,
glowing particles, and a consistent dusk storybook mood. Art changes are code
changes. Work with the existing helpers, then validate what you actually
rendered.

Read `AGENTS.md` first, especially “Hard rules” and “QA and definition of done.”
For visual changes use `lumen-godot-qa` alongside this skill.

## Style north star

- **Mood:** cosy twilight storybook; lavender/indigo shadows, peach sunset,
  mint grass, gold/cyan/rose magic, warm cream UI text.
- **Shapes:** rounded toy-like orbs, faceted low-poly crystals, chunky sparkles,
  fat friendly proportions, nothing sharp or photoreal.
- **Characters:** big readable eyes, tiny smiles/cheeks, a distinct silhouette
  and one accent colour each (Luma = gold, Moss = mint/green, Tinker = cyan/
  brass; Pip = warm gold/peach).
- **Motion:** gentle bob, squash/stretch, spinning pickups, drifting petals,
  glowing rings around interactables. Avoid making every object move at once.
- **Palette:** use `scripts/palette.gd` constants. Do not scatter new hex
  colours across many files; add shared colours there.

## Where to alter what

| Want to change… | Open… |
| --- | --- |
| Sky, light, fog, glow, ground, plaza, paths, districts, trees, crystals, clouds, ambient particles | `scripts/world_builder.gd` |
| Pip's look, face, star, trail, squash/roll animation | `scripts/player.gd` (`_build_visuals`, `_build_trail`, `_process`) |
| Luma / Moss / Tinker models and idle motion | `scripts/npc.gd` (`_build_luma`, `_build_moss`, `_build_tinker`) |
| Grumble / Crystalback / King models, boss pose in slam/recover | `scripts/enemy.gd` (`_build_*`, `_update_bobbing`) |
| Sparkle, Dewbloom, Brass Heart visuals | `scripts/pickup.gd` (`_build_*`) |
| Bursts, shockwave rings, boss telegraph, damage numbers, level-up | `scripts/fx.gd` |
| Screens, buttons, panels, HUD, title layout, dialogue, journal, ending | `ui/game_ui.gd` |
| Minimap and logo emblem drawing | `ui/minimap.gd`, `ui/emblem.gd` |
| Sky and Sun Gate barrier shaders | `shaders/sky.gdshader`, `shaders/barrier.gdshader` |
| Global colour constants | `scripts/palette.gd` |

## Building the 3D world

`LumenWorldBuilder._ready()` calls `_build_environment`, `_build_island`,
`_build_plaza`, `_build_paths`, `_build_meadow`, `_build_quarry`,
`_build_arena`, `_build_outer_decor`, `_build_sky_garden`,
`_build_ambient_life`, `_scatter_grass_and_flowers`, then `_make_game_specs`.
Every named district method takes a `parent: Node` and adds children with
local positions; `parent` is often `self` or a group Node3D at the origin.

Useful WorldBuilder helpers (near the bottom of the file):

- `_mat(color, emission=0.0, roughness=0.85, metallic=0.0, unshaded=false, alpha=1.0)` — cached `StandardMaterial3D`.
- `_sphere_mesh(radius, segments=16, rings=8)`, `_cyl_mesh(top, bottom, height, segments=20)`, `_torus_mesh(inner, outer, rings, ring_segments)`, `_box_mesh(size)` — cached meshes.
- `_inst(parent, mesh, material, pos, scale, rotation, cast_shadow)` — the lowest-level mesh helper.
- `_ball(parent, pos, radius, color, emission=0.0, scale=…, rotation=…, cast_shadow=…, segments=…, rings=…)`.
- `_cylinder(parent, pos, top_radius, bottom_radius, height, color, emission=…, rotation=…, scale=…, cast_shadow=…, segments=…)`.
- `_torus(parent, pos, inner_radius, outer_radius, color, emission=…, rotation=…, scale=…, cast_shadow=…, rings=…)`.
- `_box(parent, pos, size, color, emission=…, rotation=…, cast_shadow=…)`.
- Higher-level decor: `_rock_cluster`, `_story_tree`, `_crystal`, `_crystal_cluster`, `_lantern`, `_mushroom`, `_flower`, `_clover_cluster`, `_bench`, `_planter`, `_signpost`, `_broken_pillar`, `_fireflies`.

All positions are **metres**; rotations are **radians** (`deg_to_rad()` is
used for readable constants). Colours often come from `Palette`.

### Map and coordinates (top surface is y ≈ 0.05)

- Plaza / Sunstone altar: `(0, 0)`, radius ≈ 9.1. Sunstone pedestal collision
  radius ≈ 1.75, tall to y ≈ 1.9; Sunstone crystal floats at y ≈ 3.28.
- Clover Glade: `(-21, 2)`, radius ≈ 9.3. Pond at local `(-5.2, 5.6)`; log at
  local `(3.1, 6.45)`.
- Prism Hollow: `(21, 2)`, radius ≈ 9.3. Brass Heart pedestal ≈ `(26.2, -2.35)`.
- Moonlit Crown arena: `(0, -26.2)`, radius ≈ 9.45. Boss spawn `(0, -29)`.
- Sun Gate: `(0, -12.2)`, collider box across the north path; only disappears
  when `world.set_gate_open(true)`.
- Paths: west `(-7.3,0.8)→(-14.3,1.55)`, east `(7.3,0.8)→(14.3,1.55)`, north
  `(0,-7.3)→(0,-17.3)` — each ≈ 3.15–3.3 m wide.
- Player spawn: `world.spawn_point = (3.0, 0.9, 7.2)`, directly in front of Luma
  so holding **W** reaches her. Keep the straight-on onboarding view working if
  you move the plaza or spawn.
- World edge: `player.gd` clamps at radius 34.3. Outer floor radius is 35.
  Keep interactive points inside. Do not place a solid prop on a path or quest
  target.

WorldBuilder caches materials and primitive meshes by key. Prefer its helpers
for new props so you do not create hundreds of duplicate materials. For bulk
scatter (hundreds of grass blades/flowers), use `MultiMeshInstance3D` and
`_scatter_points` rather than individual MeshInstance nodes. The island has
thousands of MeshInstances and still held 60 FPS on the user’s RTX 5060 Ti;
be mindful if adding far more geometry.

## Characters, pickups, enemies, and FX

The character scripts each construct a parent `Node3D` and child
`MeshInstance3D`s in a `_build_*` method, then animate lightweight transforms in
`_process` or `_physics_process`. Reuse their local helper trio:
`_solid_mat(color, emission, roughness, metallic, unshaded)` (varies slightly
per script), `_mi(parent, mesh, material, pos, scale, rotation)`,
`_sphere_mesh / _cylinder_mesh / _cone_mesh / _torus_mesh / _box_mesh`.

**Pip (`player.gd`):** `_visual_root` yaws toward travel; `_body_pivot` holds
the rolling shell + wrap rings; `_face_root`/`_eyes` stay upright; `_star` bobs
above. Body radius is `RADIUS = 0.72`. If you change visual scale significantly,
also update `RADIUS`, collider radius, attack reach, contact ranges, and eye/
face offsets. The star OmniLight is small and warm; do not blast it.

**NPCs (`npc.gd`):** `setup(id)` sets accent, base hover height, and calls the
builder. Ground ring `_ground_glow` and `_ring_material` pulse in `_process`;
`face_toward()` turns keepers toward Pip. Name labels use `_build_name_tag()`.
Keep the ring at radius ≈ 1 m so the interaction prompt feels true to the art.
Do not rotate the whole NPC root visually except through `face_toward` —
otherwise the label and facing can misbehave.

**Enemies (`enemy.gd`):** `_visual` bobs/tilts; `_body_mat` is used for a hit
flash and the enraged coral pulse. `_build_grumble`, `_build_crystalback`, and
`_build_boss` return no value — they fill `_visual`. `contact_radius` in
`setup()` is both the collision sphere and the hit range basis, so visual size
and physics stay matched. Boss `_state` (`chase`, `slam_windup`, `recover`)
drives pose via `_update_bobbing`; keep jump peak/landing synced with the slam
target logic.

**Pickups (`pickup.gd`):** `setup(id, kind, value)` invokes builders; `_process`
bobs/rotates. Their root sits around y ≈ 0.95–1.0. Collection radii and magnet
movement live in `game.gd` (`_update_pickups`, `_collect_*`), not here. The
Brass Heart has a soft vertical beam; hiding it with `set_enabled(false)` makes
it non-collectible because game code checks `.visible`.

**FX (`fx.gd`):**

- `burst()` = one-shot `CPUParticles3D` with a billboarded `QuadMesh`; use
  `particles.finished.connect(particles.queue_free)` plus a safety timer.
  **Safety timer lambdas must capture a node `get_instance_id()` (int), then use
  `instance_from_id(id)`.** Capturing the Node itself caused
  `Lambda capture at index 0 was freed` warnings when particles self-freed early.
- `ring_wave()` = flat `TorusMesh` (inner/outer near 0.87/1.0) scaled out on XZ
  with a transparent unshaded material; its tween callback frees it. Do not add
  a second `tween.finished` lambda that captures the freed ring.
- `telegraph()` = a faint cylinder disc + bright ring on the ground. It is the
  player’s jump cue for the boss slam; keep its radius/time aligned with
  `boss_slam()`.
- `floating_text()`/`damage_number()` = billboard `Label3D` with tweened Y and
  alpha. `pulse_burst`, `level_up`, `death_burst`, `pickup_sparkle`,
  `dash_spark` compose the above.
- All effects are children of `FX` under the root. `Game._clear_effects()` frees
  them between scenes.

## Lighting, fog, and colour management (deliberate values)

Final `_build_environment()` values in `world_builder.gd`:

```gdscript
environment.ambient_light_color = Color("#9e97de")
environment.ambient_light_energy = 0.25
environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
environment.tonemap_exposure = 1.0
environment.fog_enabled = true
environment.fog_light_color = Color("#c6ace8")
environment.fog_light_energy = 0.4
environment.fog_density = 0.0035
environment.fog_sky_affect = 0.0
environment.glow_enabled = true
environment.glow_intensity = 0.42
environment.glow_strength = 0.9
environment.glow_bloom = 0.04
environment.glow_hdr_threshold = 1.0

WarmSunlight: light_color "#ffe6c4", energy 0.56, shadows on, max distance 68
MoonFill:      light_color "#8c91ff", energy 0.10, shadows off
```

Why this low? With the initial 1.5/0.42/0.68 energies everything clipped to
pale cyan-white under GL Compatibility. With fog left at its default
`fog_sky_affect = 1.0`, the entire sky rendered as flat fog lavender. If you
change lights or sky, check **both a scene capture and a sky-only check**
(`env.fog_enabled = false; env.glow_enabled = false` at runtime via `eval`
shows the true material colours). Do not “fix” a washed image by turning off
fog/glow permanently in code unless that is the intended new look.

`shaders/sky.gdshader` is a `shader_type sky`: horizon → mid → top gradient,
sun glow, twinkling stars, subtle aurora band. `source_color` uniforms are set
as `Color`s in WorldBuilder. `shaders/barrier.gdshader` is an unshaded,
cull-disabled, depth-draw-never transparent wave; `world.set_gate_open(true)`
hides the mesh and disables the collider.

## 2D screens and UI art

The entire UI is in `ui/game_ui.gd` (`extends CanvasLayer`), built in `_ready()`
in this order: `_build_hud`, `_build_title`, `_build_dialogue`,
`_build_feedback`, `_build_pause`, `_build_howto`, `_build_journal`,
`_build_confirm`, `_build_ending`, `_build_top_overlays`.

Key helpers:

- `_style(bg, border, border_alpha, radius, border_width, shadow, pad_h, pad_v)` → a `StyleBoxFlat`.
- `_bar_style(color, radius)` → progress-bar fill/background.
- `_label(text, size, color, heading, align)` uses `_heading_font` or
  `_body_font` and ignores mouse input.
- `_button(text, primary, width, height)` builds and styles a button, then wires
  UI hover/click sound signals.
- `_modal(name, dim_alpha, panel_width)` → dict of `{root, panel, vbox}` with a
  full-screen dim + `CenterContainer` + styled `PanelContainer`.
- `_eyebrow(text)` for the small cyan uppercase section labels.
- `_queue_layout()` / `_layout_all()` recalculate HUD/dialogue positions after
  text or screen size changes.

**Godot layout gotchas in this project:**

- A `VBoxContainer` or `PanelContainer` placed directly under a plain `Control`
  is not automatically fitted to its children in all cases. After populating it,
  call `reset_size()` (done in the build methods) and queue a layout pass. When
  changing text/visibility, `show_dialogue`, `set_quest`, `set_prompt`,
  `update_boss`, `notify`, `show_ending`, etc. call `reset_size()` and/or
  `_queue_layout()`. Follow that pattern.
- Modals live inside a full-rect `CenterContainer`. Their height is dynamic;
  current panel extents (verified at 1280×720): how-to ≈ 960×576, journal
  ≈ 940×619, pause ≈ 500×556, ending ≈ 860×505. Keep additions inside these or
  recheck; overflow falls off-screen silently.
- `_layout_all()` positions vitals at `(22,18)`, resource panel at the right
  edge, quest tracker centered at top, prompt at `(w-…, h-166)`, minimap
  bottom-right, controls bottom-left, banner at y=212. `_bottom_hud_suppressed`
  hides the minimap/controls/prompt while a dialogue is open; `hide_dialogue()`
  restores them. Preserve this clean dialogue look.
- Title: `_title_content` at `(58,38)`, width 558; gradient texture offsets
  `[0.0, 0.30, 0.50, 0.76]`; dark left-hand shade behind text fades out before
  the Sunstone. Its height is 450 without a save and 517 with Continue + new
  game buttons; both fit above the footer at `h-36`.
- Title camera target is `Vector3(-6.2, 2.35, 0.2)` (in `game.gd`). With current
  FOV 53 and radius 17.6, the Sunstone projects to about `(899,364)`, Luma to
  `(1123,562)`, player to about `(1150,662)` at 1280×720. Changing radius, yaw,
  target, or FOV shifts all of these; re-run the projection check in QA.
- The title primary button is gold; secondary buttons are dark translucent
  purple. `_style_button` sets normal/hover/pressed/focus/font colours. Add
  buttons via `_button` so hover/click sound and focus behave.
- Hover/click UI sounds come from `_button` via the `ui_sound` signal, routed
  to `Game._on_ui_sound` → `play_sfx`.

**Immediate-mode pieces:**

- `ui/emblem.gd` draws in `_draw()` with layered circles, tilted ellipse
  polylines, four-point star polygons, arcs, and blink timing; `_process` calls
  `queue_redraw()`.
- `ui/minimap.gd` draws a circular island, district washes, paths, gate tick,
  NPC/foe dots, pulsing quest diamonds from `game.get_quest_targets()`, and
  Pip's facing arrow. Scale ≈ `(outer_r - 10) / 35`. If adding markers, keep
  them inside `outer_r - 10` so they do not draw over the frame or adjacent HUD.

## Art workflow

1. Read the target file and palette. Decide whether the change belongs in the
   existing builder/helper or needs a new helper.
2. Add/adjust a small prop using existing primitives/materials; keep names and
   grouping consistent. No new import files.
3. `godot_validate_script` the changed `.gd`.
4. Run `godot_run_headless` boot (`quit_after=8`) or the smoke test, then
   `godot_run_project` for the screen/world you changed.
5. Capture real images:
   ```gdscript
   await get_tree().process_frame
   await get_tree().process_frame
   get_viewport().get_texture().get_image().save_png("res://screenshots/_check.png")
   return true
   ```
   (No `return` needed for side effects, but explicit return makes `eval` happy.)
6. Inspect. If the model cannot accept images, use the `lumen-godot-qa` skill’s
   OCR and pixel-map tools; check 1280×720 bounds, text wrapping, no blank/
   clipped areas, title world framing. Ask a human or vision-capable model when
   genuinely unsure.
7. Delete temporary `_check*.png` files and leave only curated screenshots.
   If interactive mode installed the MCP autoload, clean it up (see AGENTS.md).
8. If the user-facing look or behaviour changed, refresh the matching curated
   screenshot(s) and mention it in README if instructions changed.

## Quick examples

Add a single mushroom to the plaza from inside `_build_plaza()`:

```gdscript
_mushroom(plaza, Vector3(4.8, 0.05, 0.8), 1.1, Palette.CORAL)
```

Add a decorative floating crystal above the meadow centre (no collision):

```gdscript
var glow_crystal = _crystal(meadow, center + Vector3(0.0, 2.8, -1.0),
                            Palette.CYAN, 0.8, false, true)
```

Watch the signature: `_crystal(parent, pos, color, height=1.0, tilt=false,
animated=false, emission=1.05)` returns the crystal root. For anything the
player must not roll through, add a `StaticBody3D` + collision shape like the
pedestal/tree colliders — otherwise it is visual only.

Custom accent for a new colour, add it to `scripts/palette.gd`:

```gdscript
const BERRIES := Color("#c65c91")
```

Then reference `Palette.BERRIES` in both world and UI rather than hardcoding it
again.

## Before you call it done

- Washed-out lighting or a flat lavender sky? Recheck the lighting numbers and
  `fog_sky_affect`.
- Text touching a panel edge, wrapping unexpectedly, or disappearing behind the
  minimap? Recheck `reset_size()`, autowrap widths, and modal fits at 1280×720.
- Characters overlapping or sliding under terrain? Check their root Y and the
  ground top y=0.05; the Player must spawn around y≈0.78–0.9 to settle.
- `Lambda capture at index 0 was freed` in stderr? Fix the safety callback to
  hold only an integer instance id, or remove redundant free callbacks.
- New visual prop blocking a route, Luma, the Sunstone, a pickup, or the boss
  arena? Move it or add/rework collision; run the smoke test.
- Did you accidentally leave an automation autoload, a temporary preview scene,
  `_check.png` files, or a test save? Clean up and rerun the final headless test.

Happy creating — keep Auralune warm and readable. ✦
