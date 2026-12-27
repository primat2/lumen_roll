# Lumen Roll — A Tiny Ball RPG

![Lumen Roll title screen](screenshots/title.png)

Welcome to **Auralune**, a little floating island at the edge of evening. You are
**Pip**, a round lantern orb with a big heart and a gold star above your head.
The Sunstone has gone dim, the colours are fading, and three island keepers are
waiting for someone brave (and bouncy) enough to help.

**Roll, hop, bonk grumbles, befriend keepers, and bring the light back.**

This is a complete, compact adventure designed to be finished in one or two cosy
sittings. Everything you see and hear is made from code: the landscape, Pip, the
friends, the menus, the illustrations, the music, and the sound effects. There
are no downloaded art or audio packs to lose or licence.

> **For future AI collaborators:** start with [`AGENTS.md`](AGENTS.md) and the
> project-local skills under `.agents/skills/`. They explain the tools,
> art/music recipes, testing steps, and handoff cleanup.

![Lumen Roll gameplay](screenshots/gameplay.png)

---

## 1. Your very first launch

You need **Godot 4.8** (the standard, non-.NET build is perfect).

1. Open Godot. If this project is already in the project manager, double-click
   **Lumen Roll — A Ball RPG**.
2. If it is not listed, click **Import**, browse to this folder, select
   `project.godot`, and click **Import & Edit**.
3. Press **F5** (or the ▶ Play button in the top-right).
4. On the title screen, choose **Begin the Adventure** — or press **Enter**.

> **First-roll tip:** when you begin, Luma is standing straight ahead of you,
> just right of the big golden Sunstone. Hold **W** for a moment until her
> ground ring shines gold and the prompt **“E — Talk to Luma”** appears.

You can click **How to Play** on the title screen at any time. The same guide is
in the pause menu.

---

## 2. Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Roll | **W A S D** or arrow keys | Left stick |
| Jump | **Space** | A |
| Roll Tackle (attack) | **Shift** | X |
| Talk / interact / pick up | **E** | Y |
| Star Burst (after Tinker’s gift) | **F** | B |
| Orbit camera | Mouse, or **Q / R** | Right stick |
| Adventure Journal | **Tab** | Back / Select |
| Pause and save | **Esc** | Start |
| Advance dialogue | **E**, **Space**, or **Enter** | A / Y |

While playing, the mouse is captured for turning the camera. **Esc** releases
it. Most things also work by mouse click in the menus and dialogue.

---

## 3. How the adventure works

You begin with **100 Heartlight** (health) and a **Roll Tackle** move. Rolling
into enemies at speed does damage; simply touching a grumpy enemy hurts you.
You get a short moment of invulnerability afterwards.

- **Stardust** comes in golden four-point sparkles. Roll near it and it flies
  to you. It gives experience, stardust, and a little Spark.
- **Spark** is the blue bar in your vitals. Each Roll Tackle hit and each
  stardust pickup fills it.
- **Star Burst** is a reward from Tinker. Once you have it and Spark is 100%,
  press **F** for a wide, sunny blast that damages nearby enemies and heals you
  for 12 Heartlight.
- **Levels** arrive automatically as you earn experience. Each level gives
  +12 Heartlight, +3 Roll Tackle damage, slightly faster rolling, and a full
  heal.
- **Moss’s Clover Charm** adds another +20 permanently to your Heartlight.
- **You cannot lose progress.** If you wobble out, Luma’s light carries you
  back to the plaza with full Heartlight. Enemies you beat stay beaten; quests
  and gifts stay yours. Only your Spark resets.

**Autosave** happens at new-game start, big story moments, level-ups, boss
defeat, and many pickups. You can also pause and press **Save Game**. Returning
to the island later offers **Continue Adventure**.

### Exploration at a glance

The **minimap** in the bottom-right corner is your compass:

- **Bright arrow** — you are here, pointing where you are facing.
- **Gold diamonds** — where the current story thread can be advanced.
- **Gold / mint / cyan dots** — Luma, Moss, and Tinker.
- **Coral dots** — Grumbles and Crystalbacks; the larger one is the King.
- **Rose diamonds** — missing Dewblooms during Moss’s task.

The **Adventure Journal** (Tab) gathers your stats, gifts, the five story
threads, and a quick controls reminder.

---

## 4. A friendly nudge (if you get stuck)

You can always just follow the gold diamonds on the minimap. These are the full
steps, with a few gentle reminders:

1. **Talk to Luma.** She is right beside the Sunstone. She asks you to earn the
   **Clover Sigil** from Moss in Clover Glade (west path) and the **Prism
   Sigil** from Tinker in Prism Hollow (east path). You may do them in either
   order.
2. **Clover Glade — west.** Follow the left path into the green meadow. Talk to
   **Moss** by the mint ring. Three pink **Dewblooms** appear around the glade.
   Roll up to each rose-coloured minimap diamond and it gathers automatically.
   The three blooms are scattered around the pond, trees, and mossy-log side of
   the glade. Return to Moss for the **Clover Sigil** and the **Clover Charm**
   (+20 Heartlight).
3. **Prism Hollow — east.** Follow the right path to the purple quarry and talk
   to **Tinker** by the cyan ring. A golden beam marks his **Brass Heart** on
   the far pedestal. Hold **Shift** to Roll Tackle through Crystalbacks, then
   press **E** beside the heart to pick it up. Bring it back to Tinker: you get
   the **Prism Sigil** and unlock **Star Burst**.
4. **Return to Luma.** With both sigils, she forges the **Sun Sigil**, heals
   you, and opens the amber **Sun Gate** on the north path. A gold diamond now
   points up the path.
5. **The Wilted King — north.** Roll through the open gate into the Moonlit
   Crown. When he leaps, a glowing red circle warns you where he will land.
   **Jump over it with Space** when the ring flashes at you (or roll right out
   of it). After he lands he needs a moment to catch his breath — **Roll Tackle
   him with Shift** while he is recovering, then bounce away.
   At half health he enrages, gets faster, and calls two Grumble helpers.
   Press **F** whenever your Spark meter reaches 100% for Star Burst.
6. **Victory.** After the battle, the Sunstone is restored. You can press
   **Keep Exploring** to wander the island, collect leftover stardust, and try
   a second walk in the journal — or **Return to Title** when you are ready.

There is no time limit, no failing grade, and no punishment for exploring.

---

## 5. What is in the project?

The project is deliberately chatty and small enough to explore. **The main
scene is almost empty:** it is a single root node with a script, and everything
else is built in code. That makes it a great project to learn from.

| Path | What it does |
| --- | --- |
| `scenes/main.tscn` | The only required scene. It is the root of the game. |
| `scripts/game.gd` | The conductor: title/play/pause flow, quests, dialogue, saving, camera, spawning, and the ending. |
| `scripts/player.gd` | Pip’s rolling, jumping, dash attack, health, levels, Spark, and Star Burst trigger. |
| `scripts/world_builder.gd` | Builds Auralune from Godot primitives: ground, sun plaza, three districts, paths, trees, crystals, sky, particles. |
| `scripts/enemy.gd` | Grumble, Crystalback, and the Wilted King, including the telegraphed slam, enrage phase, and boss bar data. |
| `scripts/npc.gd` | Hand-built models and gentle animations for Luma, Moss, and Tinker. |
| `scripts/pickup.gd` | Stardust, Dewbloom, and Brass Heart models and bobbing. |
| `scripts/fx.gd` | Self-cleaning bursts, rings, telegraphs, floating numbers, and level-up effects. |
| `scripts/audio_synth.gd` | Builds the music loop and 20 sound effects from sine waves at launch. |
| `scripts/controls.gd` | Registers all keyboard and gamepad actions at runtime. |
| `scripts/palette.gd` | Every colour in the game in one friendly list. |
| `ui/game_ui.gd` | All screens: title, HUD, dialogue, pause, how-to-play, journal, confirm-new-game, ending, toasts. |
| `ui/minimap.gd` | The hand-drawn minimap and story beacons. |
| `ui/emblem.gd` | The animated logo orb, drawn with shapes. |
| `shaders/sky.gdshader`, `shaders/barrier.gdshader` | The evening sky with stars and the amber Sun Gate shimmer. |
| `tests/smoke_test.gd` | 114 automated checks that play through the whole adventure and save/reload. |
| `screenshots/` | Pictures of the title, gameplay, dialogue, journal, how-to card, pause menu, and ending. |

The remaining files are Godot’s project settings, the original icon, and
import/cache files. `.godot/` is generated automatically and can be ignored—or
deleted if Godot ever needs to rebuild its cache.

---

## 6. Make it yours (tiny, safe experiments)

You do not need to understand the whole project to change it. Close the game,
edit one small thing, then press **F5** to see it. Save a copy of the folder
first if you would like a safety net.

### Change the colours

Open `scripts/palette.gd`. Try changing `const GOLD := Color("#ffd166")` to
another hex colour. The plaza rings, buttons, HUD accents, title, and pickups
all share that gold.

### Make Pip bouncier

At the top of `scripts/player.gd`:

```gdscript
const JUMP_SPEED := 8.7
const DASH_SPEED := 20.5
const DASH_COOLDOWN := 0.95
```

Increase `JUMP_SPEED` to `10.5` for higher hops, or lower `DASH_COOLDOWN` to
`0.6` for a faster Roll Tackle. The starting stats live in
`reset_for_new_game()` near the bottom of the same file.

### Make the boss a little gentler

In `scripts/enemy.gd`, inside the `"boss"` section of `setup()`, look for:

```gdscript
max_hp = 170.0
contact_damage = 9.0
move_speed = 2.05
```

Try `max_hp = 140.0` and `contact_damage = 7.0` while you learn the fight.

### Change the story or a quest hint

Open `scripts/game.gd` and search for `_luma_dialogue`, `_moss_dialogue`, or
`_tinker_dialogue`. Every line is plain text in a list — rewrite them freely.
The HUD’s short instructions live in `_compute_quest()` in the same file.

### Change the music

Open `scripts/audio_synth.gd`. `MELODY` holds 32 note frequencies (0 is a rest)
and `BASS` holds four lower pulses. Swap a few numbers to make a different
tune. The game rebuilds the loop automatically on launch.

### Add a prop to the world

In `scripts/world_builder.gd`, the plaza is `_build_plaza()` and the three
districts are `_build_meadow()`, `_build_quarry()`, and `_build_arena()`.
For example, inside `_build_plaza()` you can add another mushroom:

```gdscript
_mushroom(plaza, Vector3(4.8, 0.05, 0.8), 1.1, Palette.CORAL)
```

`Vector3(x, y, z)` is its position in metres, `1.1` its size, and
`Palette.CORAL` its cap colour. Keep decorative additions inside the grass
areas so they do not block paths.

### Where does the title camera point?

Search `_update_title_camera` in `scripts/game.gd`. `target` is the point the
camera watches; small changes there shift the Sunstone and Luma around the
title screen. The title panel and buttons live in `_build_title()` in
`ui/game_ui.gd`.

---

## 7. Saving, resetting, and sharing

- **Where is my save?** Inside the game it is `user://lumen_roll_save.json`.
  On this Windows account that is:
  `C:\Users\user\AppData\Roaming\Godot\app_userdata\Lumen Roll — A Ball RPG\lumen_roll_save.json`.
- **To start over:** on the title, choose **Begin a New Adventure** and confirm
  **Start Fresh**. This replaces the saved journey after you confirm.
- **Backup:** copy `lumen_roll_save.json` somewhere safe before experimenting.
- **Quit safely:** **Esc → Quit to Desktop** saves quietly. The window’s X
  button also tucks your progress away.
- **Sharing the game:** open **Project → Export…** in Godot to add a Windows,
  Linux, macOS, or Web export preset. You will need the export templates for
  your Godot version installed through the editor. The project itself contains
  no external assets, so it is easy to zip and share. (An export has not been
  created for you yet.)

---

## 8. Testing it yourself

The smoke test plays the whole story in a headless Godot process — movement,
gate collision, every dialogue, every quest, the boss, save/reload, continuing,
and starting fresh. It backs up and restores any real save file it finds.

From PowerShell in this folder:

```powershell
cd C:\games\godot\ball_rpg\ball-rpg
& "C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe" --headless --path . --script res://tests/smoke_test.gd
```

The last run passed **114 checks with 0 failures**. If you experiment and break
something, that command is a friendly way to ask “is everything still wired
up?”

---

## 9. The little things that went into it

- A fully handmade floating island in a twilight storybook palette.
- Three distinct districts and a 360° third-person camera.
- A lovable, squash-and-stretch orb hero with a blinking face and a personal
  star.
- Three hand-built keeper characters, each with their own silhouette and ring.
- A tiny RPG loop with XP, levels, gear-like gifts, a Spark meter, and a big
  unlockable special move.
- A telegraphed boss fight with a jumpable slam, a vulnerable recovery, an
  enraged second half, and two summoned Grumble helpers.
- Autosave, manual save, Continue, New Game confirmation, and gentle respawns.
- A pause menu, an illustrated how-to card, and a live Adventure Journal.
- A generated pop-up minimap with story beacons and enemy/NPC markers.
- A 10-second procedural music loop and 20 sound effects, all built at launch.
- Full keyboard and optional gamepad bindings.
- 114 automated journey checks and screenshots of every major screen.

No image or audio files were downloaded. The only non-Godot art is the text
rendered with your operating system’s fonts (with the engine’s built-in
fallback). The original orb icon was written as SVG for this project.

---

## 10. A tiny thank-you

You asked for a ball RPG and gave me the freedom to make something joyful.
Thank you for being curious enough to build a game — the best way to learn is
to change one small number, press **F5**, and watch what happens.

Now go roll, Pip. Auralune is waiting. ✦

*Lumen Roll — a handmade ball RPG for Godot 4.8. Built with care in DeepSeek
Harness. Godot Engine is © its contributors and is available under the MIT
licence.*
