extends Node3D
## Lumen Roll's conductor. It wires together the handmade world, Pip, the
## island keepers, combat, gentle RPG progression, quests, saving, menu flow,
## camera, procedural audio, and all the little moments between.

const Palette = preload("res://scripts/palette.gd")
const WorldBuilder = preload("res://scripts/world_builder.gd")
const Player = preload("res://scripts/player.gd")
const Enemy = preload("res://scripts/enemy.gd")
const NPC = preload("res://scripts/npc.gd")
const Pickup = preload("res://scripts/pickup.gd")
const FX = preload("res://scripts/fx.gd")
const GameUI = preload("res://ui/game_ui.gd")
const Controls = preload("res://scripts/controls.gd")
const AudioSynth = preload("res://scripts/audio_synth.gd")

enum GameState { TITLE, PLAYING, DIALOGUE, PAUSED, JOURNAL, ENDING, CUTSCENE }

const SAVE_PATH := "user://lumen_roll_save.json"
const SAVE_VERSION := 1
const CAMERA_DISTANCE := 10.8
const MOUSE_SENSITIVITY := 0.0032
const PITCH_SENSITIVITY := 0.0022
const STORY_INTRO := "A fading island. Three lost sigils. One very round hero."

var state: int = GameState.TITLE
var world
var player
var camera: Camera3D
var fx
var ui
var npcs: Dictionary = {}
var enemies: Array = []
var enemy_nodes: Dictionary = {}
var pickups: Dictionary = {}
var flags: Dictionary = {}
var defeated_ids: Dictionary = {}
var collected_ids: Dictionary = {}

var _quest_targets: Array = []
var _interact_target: Dictionary = {}
var _prompt_cache := ""

var _dialogue_lines: Array = []
var _dialogue_index := 0
var _dialogue_callback: Callable = Callable()
var _dialogue_accent: Color = Palette.GOLD

var _yaw := 0.0
var _pitch := 0.42
var _camera_focus := Vector3.ZERO
var _shake := 0.0
var _time := 0.0
var _title_time := 0.0
var _respawning := false
var _victory_in_progress := false
var _journal_from_pause := false
var _summon_counter := 0
var _rng := RandomNumberGenerator.new()

var _last_boss_visible := false
var _last_boss_hp := -1.0
var _last_boss_enraged := false

var _music_player: AudioStreamPlayer
var _sfx_streams: Dictionary = {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_index := 0


func _ready() -> void:
	_rng.seed = 71337
	Controls.setup_input_map()
	world = WorldBuilder.new()
	world.name = "AuraluneWorld"
	add_child(world)

	player = Player.new()
	player.name = "Pip"
	add_child(player)
	player.reset_for_new_game(world.spawn_point)

	fx = FX.new()
	fx.name = "Effects"
	add_child(fx)

	camera = Camera3D.new()
	camera.name = "GameCamera"
	camera.fov = 60.0
	camera.near = 0.1
	camera.far = 320.0
	add_child(camera)
	camera.current = true

	ui = GameUI.new()
	ui.name = "GameUI"
	add_child(ui)
	ui.bind_game(self)
	_connect_ui()

	_build_audio()
	_spawn_npcs()
	_connect_player()
	flags = _default_flags()
	_rebuild_dynamic_world()
	_apply_world_state()
	_refresh_all()
	_enter_title()


func _default_flags() -> Dictionary:
	return {
		"started": false,
		"met_luma": false,
		"moss_started": false,
		"dewblooms": 0,
		"moss_done": false,
		"tinker_started": false,
		"has_brass_heart": false,
		"tinker_done": false,
		"sun_sigil": false,
		"gate_open": false,
		"boss_awakened": false,
		"boss_defeated": false,
	}


func _connect_ui() -> void:
	ui.start_new_game.connect(start_new_game)
	ui.continue_game.connect(continue_game)
	ui.quit_game.connect(quit_game)
	ui.resume_game.connect(resume_game)
	ui.save_game.connect(_on_ui_save_game)
	ui.return_to_title.connect(return_to_title)
	ui.dialogue_advance.connect(advance_dialogue)
	ui.keep_exploring.connect(_keep_exploring)
	ui.journal_closed.connect(_on_journal_closed)
	ui.ui_sound.connect(_on_ui_sound)


func _connect_player() -> void:
	player.stats_changed.connect(_on_player_stats_changed)
	player.leveled_up.connect(_on_player_leveled_up)
	player.hurt.connect(_on_player_hurt)
	player.died.connect(_on_player_died)
	player.dash_started.connect(_on_player_dash_start)
	player.dash_hit.connect(_on_player_dash_hit)
	player.pulse_requested.connect(_on_player_pulse_requested)
	player.sound_requested.connect(_on_sound_requested)
	player.notice_requested.connect(_on_player_notice)


func _build_audio() -> void:
	var built: Dictionary = AudioSynth.build_all()
	_sfx_streams = built["sfx"]
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "IslandMusic"
	_music_player.stream = built["music"]
	_music_player.volume_db = -8.0
	add_child(_music_player)
	_music_player.play()
	for i in 8:
		var voice := AudioStreamPlayer.new()
		voice.name = "SfxVoice%d" % i
		voice.volume_db = -3.0
		add_child(voice)
		_sfx_players.append(voice)


func play_sfx(sound_name: String, volume_offset: float = 0.0) -> void:
	if not _sfx_streams.has(sound_name) or _sfx_players.is_empty():
		return
	var chosen: AudioStreamPlayer = null
	for voice in _sfx_players:
		if not voice.playing:
			chosen = voice
			break
	if chosen == null:
		chosen = _sfx_players[_sfx_index % _sfx_players.size()]
		_sfx_index += 1
	chosen.stream = _sfx_streams[sound_name]
	chosen.volume_db = -3.0 + volume_offset
	chosen.play()


func _on_ui_sound(sound_name: String) -> void:
	play_sfx(sound_name, -4.0)


func _spawn_npcs() -> void:
	var initial_targets := {
		"luma": world.spawn_point,
		"moss": Vector3(-16.4, 0.05, 4.2),
		"tinker": Vector3(16.5, 0.05, 4.2),
	}
	for id in ["luma", "moss", "tinker"]:
		var keeper = NPC.new()
		keeper.name = "%sKeeper" % id.capitalize()
		add_child(keeper)
		keeper.position = world.npc_spots[id]
		keeper.setup(id)
		npcs[id] = keeper
		keeper.face_toward(initial_targets[id], 1.0, 80.0)


# ---------------------------------------------------------------------------
# Save / load and scene flow
# ---------------------------------------------------------------------------

func _read_save() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var text := FileAccess.get_file_as_string(SAVE_PATH)
	if text.strip_edges().is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return {}
	var data: Dictionary = parsed
	if int(data.get("version", 0)) != SAVE_VERSION:
		return {}
	if not (data.get("player") is Dictionary) or not (data.get("flags") is Dictionary):
		return {}
	return data


func _enter_title() -> void:
	state = GameState.TITLE
	_victory_in_progress = false
	_respawning = false
	_journal_from_pause = false
	player.set_active(false)
	_set_world_active(false)
	_set_mouse_mode(false)
	ui.set_prompt("")
	_interact_target.clear()
	_prompt_cache = ""
	last_boss_cache_reset()
	ui.show_title(not _read_save().is_empty())
	_title_time = 0.0
	_update_title_camera(0.0)


func last_boss_cache_reset() -> void:
	_last_boss_visible = false
	_last_boss_hp = -1.0
	_last_boss_enraged = false


func start_new_game() -> void:
	if state != GameState.TITLE:
		return
	flags = _default_flags()
	flags["started"] = true
	defeated_ids.clear()
	collected_ids.clear()
	_victory_in_progress = false
	_respawning = false
	_clear_effects()
	player.reset_for_new_game(world.spawn_point)
	_rebuild_dynamic_world()
	_apply_world_state()
	_yaw = 0.0
	_pitch = 0.42
	_snap_camera_to_player()
	ui.begin_play()
	_refresh_all()
	_enter_playing()
	ui.show_banner("LUMEN ROLL", "Find Luma beside the old Sunstone", Palette.GOLD_SOFT, 2.7)
	ui.notify("Welcome to Auralune, Pip! Follow the gold beacon to Luma.", Palette.GOLD_SOFT, 4.0)
	save_game(false)


func continue_game() -> void:
	if state != GameState.TITLE:
		return
	var data := _read_save()
	if data.is_empty():
		return
	flags = _default_flags()
	var saved_flags: Dictionary = data.get("flags", {})
	for key in saved_flags:
		flags[str(key)] = saved_flags[key]
	for bool_key in ["started", "met_luma", "moss_started", "moss_done", "tinker_started", "has_brass_heart", "tinker_done", "sun_sigil", "gate_open", "boss_awakened", "boss_defeated"]:
		flags[bool_key] = bool(flags.get(bool_key, false))
	flags["dewblooms"] = int(flags.get("dewblooms", 0))
	defeated_ids.clear()
	for id in data.get("defeated", []):
		defeated_ids[str(id)] = true
	collected_ids.clear()
	for id in data.get("collected", []):
		collected_ids[str(id)] = true
	_victory_in_progress = false
	_respawning = false
	_clear_effects()
	player.reset_for_new_game(world.spawn_point)
	player.apply_save_data(data.get("player", {}))
	_rebuild_dynamic_world()
	_apply_world_state()
	_yaw = 0.0
	_pitch = 0.42
	_snap_camera_to_player()
	ui.begin_play()
	_refresh_all()
	_enter_playing()
	var q := _compute_quest()
	ui.show_banner("WELCOME BACK, PIP", str(q["title"]), Palette.GOLD_SOFT, 2.4)
	ui.notify("Your island kept the light on for you. Your adventure is right where you left it.", Palette.MINT, 3.6)
	play_sfx("quest", -5.0)


func _enter_playing() -> void:
	state = GameState.PLAYING
	player.set_active(true)
	_set_world_active(true)
	_set_mouse_mode(true)
	_interact_target.clear()
	_prompt_cache = ""


func _set_world_active(active_now: bool) -> void:
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.active = active_now


func _set_mouse_mode(captured: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func pause_game() -> void:
	if state != GameState.PLAYING:
		return
	state = GameState.PAUSED
	player.set_active(false)
	_set_world_active(false)
	_set_mouse_mode(false)
	ui.set_prompt("")
	ui.show_pause(true)


func resume_game() -> void:
	if state != GameState.PAUSED:
		return
	ui.show_pause(false)
	_enter_playing()


func open_journal() -> void:
	if state == GameState.PLAYING:
		_journal_from_pause = false
	elif state == GameState.PAUSED:
		_journal_from_pause = true
		ui.show_pause(false)
	else:
		return
	state = GameState.JOURNAL
	player.set_active(false)
	_set_world_active(false)
	_set_mouse_mode(false)
	ui.set_prompt("")
	ui.show_journal(_get_journal_info())


func close_journal() -> void:
	if state != GameState.JOURNAL:
		return
	ui.close_top_overlay()


func _on_journal_closed() -> void:
	if state != GameState.JOURNAL:
		return
	if _journal_from_pause:
		state = GameState.PAUSED
		ui.show_pause(true)
	else:
		_enter_playing()


func _keep_exploring() -> void:
	if state != GameState.ENDING:
		return
	ui.hide_ending()
	_enter_playing()
	ui.notify("The island feels brighter with you in it. Wander as long as you like!", Palette.MINT, 4.2)


func return_to_title() -> void:
	if state == GameState.TITLE:
		return
	if flags.get("started", false):
		save_game(false)
	ui.update_boss(false, "", 0.0, 1.0, false)
	get_tree().reload_current_scene()


func quit_game() -> void:
	if flags.get("started", false) and state != GameState.TITLE:
		save_game(false)
	get_tree().quit()


func _notification(what: int) -> void:
	# If the player closes the window with the X button, quietly keep their
	# latest progress too. (The pause menu and milestones already autosave.)
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if flags.get("started", false) and state != GameState.TITLE:
			save_game(false)


func _on_ui_save_game() -> void:
	save_game(true)


func save_game(announce: bool = true) -> void:
	if not flags.get("started", false) or not is_instance_valid(player):
		return
	var data := {
		"version": SAVE_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"flags": flags,
		"defeated": defeated_ids.keys(),
		"collected": collected_ids.keys(),
		"player": player.get_save_data(),
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		if announce:
			ui.notify("The ink bottle is empty — the save could not be written. Check that the game folder is writable.", Palette.CORAL, 4.5)
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if announce:
		ui.notify("Adventure saved. The island will remember everything.", Palette.MINT, 2.8)
		play_sfx("save", -3.0)


# ---------------------------------------------------------------------------
# Dynamic world entities
# ---------------------------------------------------------------------------

func _rebuild_dynamic_world() -> void:
	for enemy in enemies:
		if is_instance_valid(enemy):
			enemy.queue_free()
	enemies.clear()
	enemy_nodes.clear()
	for id in pickups.keys():
		var node = pickups[id]
		if is_instance_valid(node):
			node.queue_free()
	pickups.clear()
	for spec in world.enemy_specs:
		var id: String = spec["id"]
		if defeated_ids.has(id):
			continue
		_spawn_enemy(id, spec["kind"], spec["pos"])
	for spec in world.pickup_specs:
		var id: String = spec["id"]
		if collected_ids.has(id):
			continue
		_spawn_pickup(id, spec["kind"], spec["pos"], int(spec["value"]))
	_sync_pickup_visibility()
	_set_world_active(state == GameState.PLAYING)
	_sync_boss_ui(true)


func _spawn_enemy(id: String, kind: String, pos: Vector3):
	var enemy = Enemy.new()
	enemy.name = id
	enemy.game = self
	add_child(enemy)
	enemy.global_position = pos
	enemy.setup(id, kind, world)
	enemy.active = false
	enemy.died.connect(_on_enemy_died)
	enemy.damaged.connect(_on_enemy_damaged)
	enemy.enrage_triggered.connect(_on_enemy_enrage)
	enemy.boss_awakened.connect(_on_boss_awakened)
	enemy.boss_disengaged.connect(_on_boss_disengaged)
	enemy.sound_requested.connect(_on_enemy_sound)
	enemies.append(enemy)
	enemy_nodes[id] = enemy
	return enemy


func _spawn_pickup(id: String, kind: String, pos: Vector3, value: int):
	var pickup = Pickup.new()
	pickup.name = id
	pickup.position = pos
	add_child(pickup)
	pickup.setup(id, kind, value)
	pickups[id] = pickup
	return pickup


func _remove_pickup(id: String) -> void:
	if pickups.has(id):
		var node = pickups[id]
		pickups.erase(id)
		if is_instance_valid(node):
			node.queue_free()


func _clear_pickups_with_prefix(prefix: String) -> void:
	for id in pickups.keys():
		if str(id).begins_with(prefix):
			_remove_pickup(id)


func _sync_pickup_visibility() -> void:
	for id in pickups:
		var node = pickups[id]
		if not is_instance_valid(node):
			continue
		var enabled := true
		if node.kind == "dewbloom":
			enabled = bool(flags.get("moss_started", false)) and not bool(flags.get("moss_done", false)) and not collected_ids.has(id)
		elif node.kind == "brass_heart":
			enabled = bool(flags.get("tinker_started", false)) and not bool(flags.get("tinker_done", false)) and not bool(flags.get("has_brass_heart", false)) and not collected_ids.has(id)
		node.set_enabled(enabled)


func _apply_world_state() -> void:
	var sigil_count := 0
	if flags.get("moss_done", false):
		sigil_count += 1
	if flags.get("tinker_done", false):
		sigil_count += 1
	if flags.get("sun_sigil", false):
		sigil_count += 1
	var restored := bool(flags.get("boss_defeated", false))
	world.set_sun_level(float(sigil_count), restored)
	world.set_gate_open(bool(flags.get("gate_open", false)) or bool(flags.get("sun_sigil", false)) or restored)


func _clear_effects() -> void:
	if not is_instance_valid(fx):
		return
	for child in fx.get_children():
		child.queue_free()


func _boss_enemy():
	for enemy in enemies:
		if is_instance_valid(enemy) and enemy.is_boss and enemy.is_alive():
			return enemy
	return null


# ---------------------------------------------------------------------------
# Quests, dialogue, and keepers
# ---------------------------------------------------------------------------

func _npc_target(id: String, height: float = 1.0) -> Dictionary:
	var pos := Vector3.ZERO
	if npcs.has(id) and is_instance_valid(npcs[id]):
		pos = npcs[id].global_position
	elif world.npc_spots.has(id):
		pos = world.npc_spots[id]
	return {"pos": pos + Vector3(0, height, 0), "color": Palette.GOLD}


func _remaining_dewbloom_targets() -> Array:
	var result: Array = []
	for id in ["dewbloom_0", "dewbloom_1", "dewbloom_2"]:
		if collected_ids.has(id):
			continue
		if pickups.has(id) and is_instance_valid(pickups[id]) and pickups[id].visible:
			result.append({"pos": pickups[id].global_position + Vector3(0, 0.55, 0), "color": Palette.ROSE})
	return result


func _heart_target() -> Dictionary:
	var pos: Vector3 = world.brass_heart_spot
	if pickups.has("brass_heart") and is_instance_valid(pickups["brass_heart"]) and pickups["brass_heart"].visible:
		pos = pickups["brass_heart"].global_position
	return {"pos": pos + Vector3(0, 0.8, 0), "color": Palette.GOLD}


func _moss_short_status() -> String:
	if not flags.get("moss_started", false):
		return "visit Moss"
	if int(flags.get("dewblooms", 0)) < 3:
		return "Dewblooms %d / 3" % int(flags.get("dewblooms", 0))
	return "return to Moss"


func _tinker_short_status() -> String:
	if not flags.get("tinker_started", false):
		return "visit Tinker"
	if not flags.get("has_brass_heart", false):
		return "find the Brass Heart"
	return "return to Tinker"


func _add_moss_targets(targets: Array) -> void:
	if not flags.get("moss_started", false) or int(flags.get("dewblooms", 0)) >= 3:
		var target := _npc_target("moss")
		target["color"] = Palette.MINT
		targets.append(target)
	else:
		for target in _remaining_dewbloom_targets():
			targets.append(target)


func _add_tinker_targets(targets: Array) -> void:
	if not flags.get("tinker_started", false) or flags.get("has_brass_heart", false):
		var target := _npc_target("tinker")
		target["color"] = Palette.CYAN
		targets.append(target)
	else:
		targets.append(_heart_target())


func _compute_quest() -> Dictionary:
	var targets: Array = []
	var title := ""
	var objective := ""
	var hint := ""

	if not flags.get("met_luma", false):
		title = "A Fading Light"
		objective = "Talk to Luma beside the old Sunstone in the plaza."
		hint = "She waits just right of the Sunstone. Walk up to her gold ring and press E."
		var luma_target := _npc_target("luma")
		luma_target["color"] = Palette.GOLD
		targets.append(luma_target)
	elif flags.get("boss_defeated", false):
		title = "Auralune Rekindled"
		objective = "The Sunstone is singing again. Wander, gather the last stardust, and enjoy your island."
		hint = "You can return to the title screen from Pause whenever you like."
	elif flags.get("sun_sigil", false):
		title = "The Wilted Crown"
		objective = "Roll through the open Sun Gate to the Moonlit Crown in the north and defeat the Wilted King."
		hint = "Leap over his glowing slam ring, then Roll Tackle while he recovers. Press F at full Spark for Star Burst."
		var boss = _boss_enemy()
		if boss != null:
			targets.append({"pos": boss.global_position + Vector3(0, 2.0, 0), "color": Palette.CORAL})
	elif flags.get("moss_done", false) and flags.get("tinker_done", false):
		title = "Wake the Sunstone"
		objective = "Bring the Clover and Prism Sigils to Luma at the old Sunstone in the plaza."
		hint = "She can forge the Sun Sigil and open the way to the Moonlit Crown."
		var luma_target := _npc_target("luma")
		luma_target["color"] = Palette.GOLD
		targets.append(luma_target)
	elif flags.get("moss_done", false):
		title = "Tinker's Brass Heart"
		if not flags.get("tinker_started", false):
			objective = "Ask Tinker in Prism Hollow (east of the plaza) how to earn the Prism Sigil."
			hint = "Tinker's cyan ring glows near the path into Prism Hollow."
		elif not flags.get("has_brass_heart", false):
			objective = "Find Tinker's Brass Heart at the far side of Prism Hollow, guarded by Crystalbacks."
			hint = "It rests on a small pedestal with a golden beam. Roll Tackle Crystalbacks with Shift."
		else:
			objective = "Bring the Brass Heart back to Tinker in Prism Hollow."
			hint = "The heart is humming in your bag—Tinker will be delighted!"
		_add_tinker_targets(targets)
	elif flags.get("tinker_done", false):
		title = "The Dewblooms Are Shy"
		if not flags.get("moss_started", false):
			objective = "Ask Moss in Clover Glade (west of the plaza) how to earn the Clover Sigil."
			hint = "Moss's mint-green ring glows near the path into Clover Glade."
		elif int(flags.get("dewblooms", 0)) < 3:
			objective = "Gather Moss's three glowing Dewblooms around Clover Glade (%d / 3)." % int(flags.get("dewblooms", 0))
			hint = "They glow pink among the clovers. Follow the rose-coloured diamonds on your minimap."
		else:
			objective = "Bring all three Dewblooms back to Moss in Clover Glade."
			hint = "Moss has a Clover Charm and the Clover Sigil waiting for you."
		_add_moss_targets(targets)
	else:
		title = "Two Keepers, Two Sigils"
		objective = "Earn the Clover Sigil in Clover Glade (west) and the Prism Sigil in Prism Hollow (east)."
		hint = "Clover: %s   ·   Prism: %s" % [_moss_short_status(), _tinker_short_status()]
		_add_moss_targets(targets)
		_add_tinker_targets(targets)
	return {"title": title, "objective": objective, "hint": hint, "targets": targets}


func _refresh_quest() -> void:
	var quest := _compute_quest()
	_quest_targets = quest["targets"]
	ui.set_quest(str(quest["title"]), str(quest["objective"]), str(quest["hint"]))


func get_quest_targets() -> Array:
	return _quest_targets


func _refresh_all() -> void:
	_apply_world_state()
	_sync_pickup_visibility()
	_refresh_quest()
	ui.update_vitals(player)
	_sync_boss_ui(true)


func _get_journal_info() -> Dictionary:
	var quests: Array = []
	quests.append({
		"title": "A Fading Light",
		"detail": "Speak with Luma beside the Sunstone in the plaza." if not flags.get("met_luma", false) else "Luma told you the island's light is fading. Two Dawn Sigils can wake it.",
		"active": not flags.get("met_luma", false),
		"done": flags.get("met_luma", false),
	})
	var moss_done: bool = flags.get("moss_done", false)
	var moss_started: bool = flags.get("moss_started", false)
	var moss_detail := "Visit Moss in Clover Glade, west of the sun plaza."
	if moss_started and not moss_done:
		moss_detail = "Gather the three glowing Dewblooms around Clover Glade (%d / 3)." % int(flags.get("dewblooms", 0))
	elif moss_done:
		moss_detail = "Moss has his flowers. You earned the Clover Sigil and its +20 heartlight."
	quests.append({
		"title": "The Dewblooms Are Shy",
		"detail": moss_detail,
		"active": moss_started and not moss_done,
		"done": moss_done,
	})
	var tinker_done: bool = flags.get("tinker_done", false)
	var tinker_started: bool = flags.get("tinker_started", false)
	var tinker_detail := "Visit Tinker in Prism Hollow, east of the sun plaza."
	if tinker_started and not tinker_done:
		tinker_detail = "Find the Brass Heart on its pedestal at the far side of Prism Hollow." if not flags.get("has_brass_heart", false) else "Bring the Brass Heart back to Tinker."
	elif tinker_done:
		tinker_detail = "Tinker has his Brass Heart. You earned the Prism Sigil and the Star Burst."
	quests.append({
		"title": "Tinker's Brass Heart",
		"detail": tinker_detail,
		"active": tinker_started and not tinker_done,
		"done": tinker_done,
	})
	quests.append({
		"title": "Wake the Sunstone",
		"detail": "Bring both Dawn Sigils to Luma when Clover and Prism are complete." if not flags.get("sun_sigil", false) else "The Sun Gate opened. The Moonlit Crown waits to the north.",
		"active": bool(flags.get("met_luma", false)) and moss_done and tinker_done and not flags.get("sun_sigil", false),
		"done": flags.get("sun_sigil", false),
	})
	quests.append({
		"title": "The Wilted Crown",
		"detail": "Face the Wilted King in the Moonlit Crown." if not flags.get("boss_defeated", false) else "The Wilted King is free, and Auralune's light sings again.",
		"active": bool(flags.get("sun_sigil", false)) and not flags.get("boss_defeated", false),
		"done": flags.get("boss_defeated", false),
	})
	return {
		"level": player.level,
		"hp": player.hp,
		"max_hp": player.max_hp,
		"attack_damage": player.attack_damage,
		"stardust": player.stardust,
		"resonance": player.resonance,
		"xp": player.xp,
		"xp_max": player.xp_needed(),
		"star_burst_unlocked": player.star_burst_unlocked,
		"clover_charm": player.clover_charm,
		"quests": quests,
	}


func _talk_to(id: String) -> void:
	match id:
		"luma":
			_luma_dialogue()
		"moss":
			_moss_dialogue()
		"tinker":
			_tinker_dialogue()


func _luma_dialogue() -> void:
	var lines: Array = []
	if not flags.get("met_luma", false):
		lines = [
			{"speaker": "Luma", "text": "Oh! Pip, you're awake! Look up — the Sunstone has gone dim, and Auralune's colours are fading with it."},
			{"speaker": "Luma", "text": "The old stories say three Dawn Sigils can wake it again. Moss tends the Clover Sigil in Clover Glade, west of here. Tinker guards the Prism Sigil in Prism Hollow, east."},
			{"speaker": "Luma", "text": "Please bring both sigils to me. I'll turn them into a Sun Sigil and open the way to the Moonlit Crown. And remember: you are rounder than you are fragile!"},
		]
	elif flags.get("boss_defeated", false):
		lines = [
			{"speaker": "Luma", "text": "You did it, Pip! The Sunstone is singing again. Auralune will remember its little lantern orb forever."},
			{"speaker": "Luma", "text": "Stay as long as you like. The flowers have missed having someone roll through them."},
		]
	elif flags.get("moss_done", false) and flags.get("tinker_done", false) and not flags.get("sun_sigil", false):
		lines = [
			{"speaker": "Luma", "text": "I can feel them! The Clover Sigil smells like spring, and the Prism Sigil hums like a tiny star."},
			{"speaker": "Luma", "text": "Together... there! A Sun Sigil. The Moonlit Crown lies north, beyond the amber gate. It is open to you now."},
			{"speaker": "Luma", "text": "The Wilted King leaps high and sends out a glowing ring. Jump over it, then Roll Tackle him while he catches his breath. A Star Burst can turn the tide too!"},
		]
	elif flags.get("sun_sigil", false):
		lines = [
			{"speaker": "Luma", "text": "The Sun Gate is open. The Wilted King waits on the Moonlit Crown, north of here. I believe in your bounce, Pip."},
			{"speaker": "Luma", "text": "When his halo glows, leap! Then Roll Tackle in his recovery. And if your Spark bar is full, press F to let a Star Burst shine."},
		]
	elif flags.get("moss_done", false):
		lines = [
			{"speaker": "Luma", "text": "The Sunstone already feels warmer from the Clover Sigil. One sigil still sleeps in Prism Hollow, east of the plaza."},
			{"speaker": "Luma", "text": "Tinker is clever with gears, but he misplaced his Brass Heart. I'm sure a kind orb could help him find it."},
		]
	elif flags.get("tinker_done", false):
		lines = [
			{"speaker": "Luma", "text": "The Prism Sigil is singing! The Sunstone is starting to remember its warmth."},
			{"speaker": "Luma", "text": "Moss is still waiting in Clover Glade, west of here. Three Dewblooms have gone shy among the clovers. He could use a gentle roll."},
		]
	else:
		lines = [
			{"speaker": "Luma", "text": "Moss awaits in Clover Glade to the west, and Tinker is tinkering in Prism Hollow to the east. Follow the gold diamonds on your minimap."},
			{"speaker": "Luma", "text": "There's no hurry. Auralune's evening is long, and every kind thing you do makes the Sunstone a little warmer."},
		]
	_start_dialogue(lines, Callable(self, "_finish_luma_dialogue"), Palette.GOLD)


func _moss_dialogue() -> void:
	var lines: Array = []
	if not flags.get("moss_started", false):
		lines = [
			{"speaker": "Moss", "text": "Oh! A shiny visitor! Welcome to Clover Glade. Mind the Grumbles — they're all frowns and no manners."},
			{"speaker": "Moss", "text": "My three Dewblooms have gone shy. They're glowing pink among the clovers, all around the glade. Could you gather them for me?"},
			{"speaker": "Moss", "text": "Bring all three back and I'll trade you the Clover Sigil. It's full of springtime — and a rather nice heart charm!"},
		]
	elif int(flags.get("dewblooms", 0)) < 3:
		lines = [
			{"speaker": "Moss", "text": "The Dewblooms are glowing pink, just a little bashful. There's one near the pond, one beyond the trees, and one by the mossy logs."},
			{"speaker": "Moss", "text": "Follow the rose-coloured diamonds on your minimap. You have a gentle roll, Pip — they'll come out for you."},
		]
	elif not flags.get("moss_done", false):
		lines = [
			{"speaker": "Moss", "text": "You found all three! Look how brightly they glow. You have a gentle roll, Pip."},
			{"speaker": "Moss", "text": "Here — the Clover Sigil. And a Clover Charm for your heartlight: twenty more shining points! Now go show the others what kindness can grow."},
		]
	else:
		lines = [
			{"speaker": "Moss", "text": "The clovers are humming again. Thank you, Pip. Come roll through the daisies whenever you need a quiet moment."},
		]
	_start_dialogue(lines, Callable(self, "_finish_moss_dialogue"), Palette.MINT)


func _tinker_dialogue() -> void:
	var lines: Array = []
	if not flags.get("tinker_started", false):
		lines = [
			{"speaker": "Tinker", "text": "Clank-clunk! A visitor! Mind the crystals; they're sharper than my wit, and I'm Tinker, so that's saying something."},
			{"speaker": "Tinker", "text": "My Brass Heart rolled off to the far side of Prism Hollow. Without it, I can't finish the Prism Sigil. Would you fetch it for me?"},
			{"speaker": "Tinker", "text": "It's on a little pedestal past the Crystalbacks. Bring it back and I'll tune you a Star Burst for your troubles!"},
		]
	elif not flags.get("has_brass_heart", false):
		lines = [
			{"speaker": "Tinker", "text": "The Brass Heart is at the far side of Prism Hollow, past a few grumpy Crystalbacks. Look for a golden beam over a little pedestal."},
			{"speaker": "Tinker", "text": "Roll Tackle right through them with Shift! And collect their stardust — a bright spark makes a bright Star Burst."},
		]
	elif not flags.get("tinker_done", false):
		lines = [
			{"speaker": "Tinker", "text": "My heart! You found it! Listen — clank-thump, clank-thump — never felt better."},
			{"speaker": "Tinker", "text": "Here's the Prism Sigil, as promised. Now hold still... there! I've tuned your Spark into a Star Burst."},
			{"speaker": "Tinker", "text": "Fill the Spark bar by bonking grumbles and collecting stardust. When it's glowing full, press F to send out a big sunny burst — and it'll mend a little heartlight too!"},
		]
	else:
		lines = [
			{"speaker": "Tinker", "text": "That Star Burst suits you! Fill your Spark to one hundred percent with brave rolls and stardust, then press F when things get crowded."},
			{"speaker": "Tinker", "text": "Show the Wilted King what a well-tuned lantern orb can do."},
		]
	_start_dialogue(lines, Callable(self, "_finish_tinker_dialogue"), Palette.CYAN)


func _start_dialogue(lines: Array, callback: Callable, accent: Color) -> void:
	if lines.is_empty():
		if callback.is_valid():
			callback.call()
		return
	_dialogue_lines = lines
	_dialogue_index = 0
	_dialogue_callback = callback
	_dialogue_accent = accent
	state = GameState.DIALOGUE
	player.set_active(false)
	_set_world_active(false)
	_set_mouse_mode(false)
	ui.set_prompt("")
	_show_current_dialogue_line()


func _show_current_dialogue_line() -> void:
	if _dialogue_index < 0 or _dialogue_index >= _dialogue_lines.size():
		return
	var line: Dictionary = _dialogue_lines[_dialogue_index]
	var speaker := str(line.get("speaker", "Luma"))
	var text := str(line.get("text", ""))
	ui.show_dialogue(speaker, text, _dialogue_accent, _dialogue_index, _dialogue_lines.size(), _dialogue_index == _dialogue_lines.size() - 1)
	play_sfx("talk", -8.0)


func advance_dialogue() -> void:
	if state != GameState.DIALOGUE:
		return
	_dialogue_index += 1
	if _dialogue_index >= _dialogue_lines.size():
		_finish_dialogue()
	else:
		_show_current_dialogue_line()


func _finish_dialogue() -> void:
	ui.hide_dialogue()
	_dialogue_lines = []
	_dialogue_index = 0
	_enter_playing()
	var callback := _dialogue_callback
	_dialogue_callback = Callable()
	if callback.is_valid():
		callback.call()


func _finish_luma_dialogue() -> void:
	if not flags.get("met_luma", false):
		flags["met_luma"] = true
		play_sfx("quest", -4.0)
		ui.notify("New adventure thread: earn the Clover and Prism Sigils, then return to Luma.", Palette.GOLD_SOFT, 4.6)
		_refresh_all()
		save_game(true)
	elif flags.get("moss_done", false) and flags.get("tinker_done", false) and not flags.get("sun_sigil", false):
		flags["sun_sigil"] = true
		flags["gate_open"] = true
		world.set_gate_open(true)
		world.set_sun_level(3.0, false)
		var gate_pos: Vector3 = world.get_gate_position()
		fx.pulse_burst(gate_pos, 6.0)
		fx.burst(gate_pos + Vector3(0, 1.8, 0), Palette.GOLD, 60, 9.0, 0.22, 0.9, -1.5)
		fx.staggered_ring(gate_pos, Palette.CYAN, 7.5, 0.12, 0.7)
		add_camera_shake(0.3)
		play_sfx("gate")
		player.heal_full()
		player.gain_xp(30)
		ui.show_banner("THE SUN GATE OPENS!", "The Moonlit Crown lies to the north.", Palette.GOLD_SOFT, 3.0)
		ui.notify("Luma healed your heartlight and marked the way north on your minimap.", Palette.GOLD_SOFT, 4.2)
		_refresh_all()
		save_game(true)


func _finish_moss_dialogue() -> void:
	if not flags.get("moss_started", false):
		flags["moss_started"] = true
		_sync_pickup_visibility()
		play_sfx("quest", -5.0)
		ui.notify("Moss's thread: gather the three glowing Dewblooms around Clover Glade.", Palette.MINT, 4.6)
		_refresh_all()
		save_game(true)
	elif int(flags.get("dewblooms", 0)) >= 3 and not flags.get("moss_done", false):
		flags["moss_done"] = true
		flags["dewblooms"] = 3
		for i in 3:
			collected_ids["dewbloom_%d" % i] = true
		_clear_pickups_with_prefix("dewbloom_")
		player.apply_clover_charm()
		player.gain_xp(35)
		fx.level_up(player.global_position)
		fx.ring_wave(player.global_position, Palette.MINT, 4.8, 0.6, 0.14)
		add_camera_shake(0.12)
		play_sfx("quest")
		ui.show_banner("CLOVER SIGIL EARNED!", "+20 Heartlight  ·  Clover Glade is smiling", Palette.MINT, 3.2)
		ui.notify("New gift: Clover Charm — your heartlight grew by 20.", Palette.MINT, 4.2)
		_refresh_all()
		save_game(true)


func _finish_tinker_dialogue() -> void:
	if not flags.get("tinker_started", false):
		flags["tinker_started"] = true
		_sync_pickup_visibility()
		play_sfx("quest", -5.0)
		ui.notify("Tinker's thread: find the Brass Heart at the far side of Prism Hollow.", Palette.CYAN, 4.6)
		_refresh_all()
		save_game(true)
	elif flags.get("has_brass_heart", false) and not flags.get("tinker_done", false):
		flags["tinker_done"] = true
		collected_ids["brass_heart"] = true
		_remove_pickup("brass_heart")
		player.star_burst_unlocked = true
		player.gain_xp(40)
		player.add_resonance(24.0)
		fx.pulse_burst(player.global_position, 6.0)
		fx.burst(player.global_position + Vector3(0, 1.0, 0), Palette.CYAN, 44, 7.5, 0.2, 0.85, -2.0)
		add_camera_shake(0.16)
		play_sfx("quest")
		ui.show_banner("PRISM SIGIL EARNED!", "NEW: Star Burst — press F when Spark is at 100%", Palette.CYAN, 3.4)
		ui.notify("New gift: Star Burst. Fill Spark, then press F to shine and heal a little.", Palette.CYAN, 4.6)
		_refresh_all()
		save_game(true)


func _collect_brass_heart() -> void:
	if flags.get("has_brass_heart", false) or not flags.get("tinker_started", false):
		return
	flags["has_brass_heart"] = true
	collected_ids["brass_heart"] = true
	var pos: Vector3 = world.brass_heart_spot
	if pickups.has("brass_heart") and is_instance_valid(pickups["brass_heart"]):
		pos = pickups["brass_heart"].global_position
	_remove_pickup("brass_heart")
	fx.pickup_sparkle(pos, Palette.GOLD)
	fx.ring_wave(pos, Palette.GOLD, 2.4, 0.48)
	player.gain_xp(12)
	player.add_resonance(12.0)
	play_sfx("dewbloom")
	ui.notify("Brass Heart found! Bring it back to Tinker in Prism Hollow.", Palette.GOLD_SOFT, 4.4)
	_refresh_all()
	save_game(false)


# ---------------------------------------------------------------------------
# Per-frame gameplay
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	if state == GameState.TITLE:
		_update_title_camera(delta)
		_update_npcs(delta)
		return
	if state == GameState.ENDING:
		_yaw += delta * 0.11
		_update_game_camera(delta)
	elif state == GameState.PLAYING:
		var camera_axis := Input.get_axis("camera_left", "camera_right")
		if absf(camera_axis) > 0.01:
			_yaw -= camera_axis * 1.6 * delta
		player.camera_yaw = _yaw
		_update_game_camera(delta)
		_update_interaction()
		_update_pickups(delta)
		_update_contact_damage()
		_sync_boss_ui()
	elif state == GameState.DIALOGUE or state == GameState.CUTSCENE:
		_update_game_camera(delta)
		_sync_boss_ui()
	_update_npcs(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and state == GameState.PLAYING and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		_yaw -= motion.relative.x * MOUSE_SENSITIVITY
		_pitch = clampf(_pitch + motion.relative.y * PITCH_SENSITIVITY, deg_to_rad(10.0), deg_to_rad(62.0))
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey) and not (event is InputEventJoypadButton) and not (event is InputEventAction):
		return
	if event.is_action_pressed("pause"):
		if state == GameState.PLAYING:
			pause_game()
		elif state == GameState.PAUSED:
			resume_game()
		elif state == GameState.JOURNAL:
			close_journal()
		elif state == GameState.TITLE:
			ui.close_top_overlay()
		get_viewport().set_input_as_handled()
		return
	if state == GameState.DIALOGUE:
		if event.is_action_pressed("interact") or event.is_action_pressed("confirm") or event.is_action_pressed("jump"):
			advance_dialogue()
			get_viewport().set_input_as_handled()
		return
	if state == GameState.PLAYING:
		if event.is_action_pressed("interact"):
			_try_interact()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("journal"):
			open_journal()
			get_viewport().set_input_as_handled()
		return
	if state == GameState.PAUSED:
		if event.is_action_pressed("journal"):
			open_journal()
			get_viewport().set_input_as_handled()
		return
	if state == GameState.JOURNAL:
		if event.is_action_pressed("journal"):
			close_journal()
			get_viewport().set_input_as_handled()


func _update_interaction() -> void:
	var best: Dictionary = {}
	var best_distance := 3.15
	for id in npcs:
		var npc = npcs[id]
		if not is_instance_valid(npc):
			continue
		var d := _flat_distance(player.global_position, npc.global_position)
		if d < best_distance:
			best_distance = d
			best = {"kind": "npc", "id": id, "distance": d, "prompt": "Talk to %s" % npc.display_name}
	if pickups.has("brass_heart") and is_instance_valid(pickups["brass_heart"]) and pickups["brass_heart"].visible and not flags.get("has_brass_heart", false):
		var heart = pickups["brass_heart"]
		var hd := _flat_distance(player.global_position, heart.global_position)
		if hd < 3.0 and hd < best_distance:
			best_distance = hd
			best = {"kind": "heart", "id": "brass_heart", "distance": hd, "prompt": "Pick Up the Brass Heart"}
	_interact_target = best
	var new_prompt: String = str(best.get("prompt", ""))
	if new_prompt != _prompt_cache:
		_prompt_cache = new_prompt
		ui.set_prompt(new_prompt)


func _try_interact() -> void:
	if state != GameState.PLAYING or _interact_target.is_empty():
		return
	var kind: String = _interact_target.get("kind", "")
	if kind == "npc":
		_talk_to(str(_interact_target.get("id", "luma")))
	elif kind == "heart":
		_collect_brass_heart()


func _update_npcs(delta: float) -> void:
	var closest_id := ""
	var closest_distance := 3.15
	for id in npcs:
		var npc = npcs[id]
		if not is_instance_valid(npc):
			continue
		var d := _flat_distance(player.global_position, npc.global_position)
		if state == GameState.PLAYING and d < closest_distance:
			closest_distance = d
			closest_id = id
		if state == GameState.PLAYING and d < 5.2:
			npc.face_toward(player.global_position, delta)
		elif state == GameState.TITLE:
			# Gently keep looking toward the plaza while the title screen idles.
			npc.face_toward(player.global_position, delta, 0.15)
		npc.set_highlighted(id == closest_id)


func _update_pickups(delta: float) -> void:
	for id in pickups.keys():
		if not pickups.has(id):
			continue
		var node = pickups[id]
		if not is_instance_valid(node) or not node.visible:
			continue
		if node.kind == "brass_heart":
			continue
		var flat := Vector2(node.global_position.x - player.global_position.x, node.global_position.z - player.global_position.z)
		var d := flat.length()
		if d < 4.8 and d > 0.7:
			var pull := 1.0 - exp(-6.0 * delta)
			node.global_position.x = lerpf(node.global_position.x, player.global_position.x, pull)
			node.global_position.z = lerpf(node.global_position.z, player.global_position.z, pull)
		d = Vector2(node.global_position.x - player.global_position.x, node.global_position.z - player.global_position.z).length()
		if d < 1.45 and absf(player.global_position.y - node.global_position.y) < 2.6:
			if node.kind == "stardust":
				_collect_stardust(id)
			elif node.kind == "dewbloom":
				_collect_dewbloom(id)


func _collect_stardust(id: String) -> void:
	if collected_ids.has(id) or not pickups.has(id):
		return
	var node = pickups[id]
	var pos: Vector3 = node.global_position
	collected_ids[id] = true
	_remove_pickup(id)
	player.add_stardust(3)
	player.gain_xp(3)
	player.add_resonance(6.0)
	fx.pickup_sparkle(pos, Palette.GOLD)
	play_sfx("pickup", -6.0)
	_refresh_quest()
	save_game(false)


func _collect_dewbloom(id: String) -> void:
	if collected_ids.has(id) or not pickups.has(id):
		return
	if not flags.get("moss_started", false) or flags.get("moss_done", false):
		return
	var node = pickups[id]
	var pos: Vector3 = node.global_position
	collected_ids[id] = true
	_remove_pickup(id)
	flags["dewblooms"] = mini(3, int(flags.get("dewblooms", 0)) + 1)
	player.gain_xp(8)
	player.add_resonance(12.0)
	fx.burst(pos, Palette.ROSE, 26, 5.5, 0.18, 0.65, -4.0)
	fx.ring_wave(pos, Palette.ROSE, 2.1, 0.45)
	play_sfx("dewbloom")
	if int(flags["dewblooms"]) >= 3:
		ui.notify("All three Dewblooms found! Bring them back to Moss in Clover Glade.", Palette.ROSE, 4.8)
		play_sfx("quest", -5.0)
	else:
		ui.notify("Dewbloom gathered — %d / 3. Look for the next rose-coloured beacon." % int(flags["dewblooms"]), Palette.ROSE, 3.6)
	_refresh_all()
	save_game(false)


func _update_contact_damage() -> void:
	if player.invulnerable > 0.0 or player.hp <= 0.0:
		return
	for enemy in enemies.duplicate():
		if not is_instance_valid(enemy) or not enemy.is_alive() or not enemy.active:
			continue
		if enemy.is_boss and enemy._state == "slam_windup":
			continue
		var flat := _flat_distance(player.global_position, enemy.global_position)
		if flat <= 0.72 + float(enemy.contact_radius) - 0.06 and absf(player.global_position.y - enemy.global_position.y) < 1.35:
			if player.take_damage(float(enemy.contact_damage), enemy.global_position):
				break


func _sync_boss_ui(force: bool = false) -> void:
	var boss = _boss_enemy()
	var visible_now: bool = boss != null and boss.boss_engaged and state in [GameState.PLAYING, GameState.PAUSED]
	if visible_now:
		var enraged: bool = boss._enraged
		if force or not _last_boss_visible or absf(boss.hp - _last_boss_hp) > 0.01 or enraged != _last_boss_enraged:
			ui.update_boss(true, boss.display_name, boss.hp, boss.max_hp, enraged)
			_last_boss_visible = true
			_last_boss_hp = boss.hp
			_last_boss_enraged = enraged
	else:
		if force or _last_boss_visible:
			ui.update_boss(false, "", 0.0, 1.0, false)
			_last_boss_visible = false
			_last_boss_hp = -1.0
			_last_boss_enraged = false


# ---------------------------------------------------------------------------
# Camera
# ---------------------------------------------------------------------------

func _update_title_camera(delta: float) -> void:
	_title_time += delta
	if not is_instance_valid(camera):
		return
	# Looking a little left of the Sunstone parks it in the bright right-hand
	# third of the screen, beside the title so the story and the world share
	# the stage.
	var target := Vector3(-6.2, 2.35, 0.2)
	var angle := 0.25 + sin(_title_time * 0.07) * 0.08
	var radius := 17.6
	var height := 5.55 + sin(_title_time * 0.11) * 0.24
	camera.global_position = target + Vector3(sin(angle) * radius, height, cos(angle) * radius)
	camera.look_at(target + Vector3(0.0, 0.65, 0.0), Vector3.UP)
	camera.fov = 53.0


func _snap_camera_to_player() -> void:
	_camera_focus = player.global_position + Vector3(0.0, 1.05, 0.0)
	_shake = 0.0
	_update_game_camera(0.0, true)


func _update_game_camera(delta: float, snap: bool = false) -> void:
	if not is_instance_valid(player) or not is_instance_valid(camera):
		return
	var target: Vector3 = player.global_position + Vector3(0.0, 1.05, 0.0)
	if snap:
		_camera_focus = target
	else:
		_camera_focus = _camera_focus.lerp(target, 1.0 - exp(-11.0 * delta))
	var offset := Vector3(
		sin(_yaw) * cos(_pitch) * CAMERA_DISTANCE,
		sin(_pitch) * CAMERA_DISTANCE,
		cos(_yaw) * cos(_pitch) * CAMERA_DISTANCE
	)
	var desired := _camera_focus + offset
	if snap:
		camera.global_position = desired
	else:
		camera.global_position = camera.global_position.lerp(desired, 1.0 - exp(-12.0 * delta))
	var look_point := _camera_focus + Vector3(0.0, 0.12, 0.0)
	if _shake > 0.001:
		camera.global_position += Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * (_shake * 0.16)
	camera.look_at(look_point, Vector3.UP)
	camera.fov = 60.0
	_shake = move_toward(_shake, 0.0, delta * 1.9)


func add_camera_shake(amount: float) -> void:
	_shake = clampf(maxf(_shake, amount), 0.0, 1.2)


# ---------------------------------------------------------------------------
# Player event listeners
# ---------------------------------------------------------------------------

func _on_player_stats_changed() -> void:
	ui.update_vitals(player)


func _on_player_leveled_up(new_level: int) -> void:
	fx.level_up(player.global_position)
	play_sfx("level_up")
	add_camera_shake(0.14)
	ui.show_banner("LEVEL %d!" % new_level, "Heartlight +12   ·   Roll Tackle +3   ·   Spark restored", Palette.GOLD_SOFT, 2.8)
	ui.notify("You reached Level %d! You feel rounder, braver, and a little more luminous." % new_level, Palette.GOLD_SOFT, 4.0)
	save_game(false)


func _on_player_hurt(amount: float) -> void:
	ui.flash_damage()
	add_camera_shake(0.36)
	fx.damage_number(player.global_position + Vector3(0, 0.5, 0), amount, Palette.CORAL, true)


func _on_player_died() -> void:
	if state != GameState.PLAYING or _respawning:
		return
	_begin_defeat_sequence()


func _begin_defeat_sequence() -> void:
	_respawning = true
	state = GameState.CUTSCENE
	player.set_active(false)
	_set_world_active(false)
	ui.set_prompt("")
	_prompt_cache = ""
	ui.update_boss(false, "", 0.0, 1.0, false)
	ui.fade_to_black(0.36)
	play_sfx("deny", -4.0)
	await get_tree().create_timer(0.46).timeout
	if not is_inside_tree():
		return
	player.respawn(world.spawn_point)
	_yaw = 0.0
	_pitch = 0.42
	_snap_camera_to_player()
	ui.fade_from_black(0.6)
	_enter_playing()
	_respawning = false
	last_boss_cache_reset()
	_refresh_all()
	ui.notify("Luma's light carries you home. Heartlight restored — nothing lost!", Palette.MINT, 4.6)
	play_sfx("quest", -6.0)
	save_game(false)


func _on_player_dash_start(direction: Vector3) -> void:
	fx.dash_spark(player.global_position, direction)
	add_camera_shake(0.07)


func _on_player_dash_hit(enemy) -> void:
	if is_instance_valid(enemy):
		fx.burst(enemy.global_position + Vector3(0, 0.2, 0), Palette.GOLD_SOFT, 10, 4.2, 0.13, 0.4, -2.0)
	add_camera_shake(0.16)


func _on_player_pulse_requested(origin: Vector3, radius: float, damage: float) -> void:
	fx.pulse_burst(origin, radius)
	play_sfx("pulse")
	add_camera_shake(0.35)
	player.heal(12.0)
	for enemy in enemies.duplicate():
		if not is_instance_valid(enemy) or not enemy.is_alive():
			continue
		if _flat_distance(origin, enemy.global_position) <= radius + enemy.contact_radius:
			var away: Vector3 = enemy.global_position - origin
			away.y = 0.0
			if away.length() < 0.05:
				away = -player.facing_dir
			enemy.take_damage(damage, origin, away.normalized())


func _on_player_notice(text: String) -> void:
	ui.notify(text, Palette.LILAC, 3.0)


func _on_sound_requested(sound_name: String) -> void:
	play_sfx(sound_name)


func _on_enemy_sound(sound_name: String) -> void:
	play_sfx(sound_name, -2.0)


func _on_enemy_damaged(enemy, amount: float) -> void:
	if not is_instance_valid(enemy):
		return
	fx.damage_number(enemy.global_position + Vector3(0, 1.05, 0), amount, Palette.CREAM, enemy.is_boss)
	fx.burst(enemy.global_position + Vector3(0, 0.15, 0), Palette.ROSE, 8, 3.8, 0.12, 0.38, -2.0)
	if enemy.is_boss:
		add_camera_shake(0.1)


func _on_enemy_died(enemy) -> void:
	if not is_instance_valid(enemy):
		return
	var was_boss: bool = enemy.is_boss
	var enemy_id: String = enemy.enemy_id
	var position: Vector3 = enemy.global_position
	var xp_reward: int = enemy.xp_reward
	var dust_reward: int = enemy.stardust_reward
	enemies.erase(enemy)
	enemy_nodes.erase(enemy_id)
	fx.death_burst(position + Vector3(0, 0.2, 0), Palette.GOLD if was_boss else Palette.ROSE, was_boss)
	fx.floating_text(position + Vector3(0, 1.2, 0), "+%d XP" % xp_reward, Palette.CYAN, was_boss)
	if not enemy_id.begins_with("summon_"):
		defeated_ids[enemy_id] = true
	player.gain_xp(xp_reward)
	player.add_stardust(dust_reward)
	player.add_resonance(10.0)
	play_sfx("dewbloom" if not was_boss else "quest", -5.0)
	if was_boss:
		_handle_boss_victory(position)
	else:
		save_game(false)


func _on_enemy_enrage(enemy) -> void:
	if not is_instance_valid(enemy):
		return
	var arena: Vector3 = world.get_arena_center()
	_spawn_boss_adds(arena)
	play_sfx("boss_roar")
	add_camera_shake(0.42)
	ui.show_banner("THE KING IS ENRAGED!", "His leaps come faster — stay light on your feet!", Palette.CORAL, 2.2)
	ui.update_boss(true, enemy.display_name, enemy.hp, enemy.max_hp, true)
	_last_boss_visible = true
	_last_boss_hp = enemy.hp
	_last_boss_enraged = true


func _on_boss_awakened(enemy) -> void:
	if not is_instance_valid(enemy):
		return
	flags["boss_awakened"] = true
	play_sfx("boss_roar")
	add_camera_shake(0.35)
	ui.show_banner("THE WILTED KING", "His crown has forgotten how to bloom... but you haven't.", Palette.CORAL, 2.2)
	_sync_boss_ui(true)


func _on_boss_disengaged(_enemy) -> void:
	_sync_boss_ui(true)


func _spawn_boss_adds(arena_center: Vector3) -> void:
	for side in [-1.0, 1.0]:
		_summon_counter += 1
		var id := "summon_%d" % _summon_counter
		var offset := Vector3(side * 4.3, 0.0, 2.6 if side > 0.0 else -2.8)
		var pos := arena_center + offset + Vector3(0, 0.85, 0)
		var add = _spawn_enemy(id, "grumble", pos)
		add.active = true
		add._aggro = true
		fx.burst(pos, Palette.ROSE, 22, 5.0, 0.17, 0.55, -2.0)
		fx.ring_wave(Vector3(pos.x, 0.07, pos.z), Palette.CORAL, 1.8, 0.4)


func _banish_summoned_adds() -> void:
	for enemy in enemies.duplicate():
		if is_instance_valid(enemy) and enemy.is_alive() and str(enemy.enemy_id).begins_with("summon_"):
			enemy.take_damage(99999.0, player.global_position)


func _handle_boss_victory(_position: Vector3) -> void:
	flags["boss_defeated"] = true
	flags["gate_open"] = true
	flags["boss_awakened"] = true
	defeated_ids["wilted_king"] = true
	world.set_sun_level(3.0, true)
	world.set_gate_open(true)
	ui.update_boss(false, "", 0.0, 1.0, false)
	last_boss_cache_reset()
	_banish_summoned_adds()
	player.heal_full()
	_refresh_all()
	save_game(false)
	_start_victory_sequence()


func _start_victory_sequence() -> void:
	if _victory_in_progress:
		return
	_victory_in_progress = true
	state = GameState.CUTSCENE
	player.set_active(false)
	_set_world_active(false)
	_set_mouse_mode(false)
	ui.set_prompt("")
	ui.update_boss(false, "", 0.0, 1.0, false)
	play_sfx("victory")
	add_camera_shake(0.46)
	var arena: Vector3 = world.get_arena_center()
	fx.pulse_burst(arena, 11.0)
	fx.level_up(player.global_position)
	for i in 4:
		var a := float(i) * TAU / 4.0 + 0.4
		fx.burst(arena + Vector3(cos(a) * 5.0, 1.0, sin(a) * 5.0), [Palette.GOLD, Palette.ROSE, Palette.CYAN, Palette.MINT][i], 26, 8.0, 0.2, 1.0, -2.0)
	ui.show_banner("THE WILTED KING IS FREE!", "His crown crumbles into wildflowers...", Palette.GOLD_SOFT, 2.7)
	ui.notify("The Sunstone blazes back to life! Auralune is whole again.", Palette.GOLD_SOFT, 4.4)
	await get_tree().create_timer(2.9).timeout
	if not is_inside_tree():
		return
	_victory_in_progress = false
	state = GameState.ENDING
	ui.show_ending(_ending_stats())


func _ending_stats() -> Dictionary:
	var keepers := int(flags.get("moss_done", false)) + int(flags.get("tinker_done", false)) + int(flags.get("sun_sigil", false))
	return {
		"level": player.level,
		"stardust": player.stardust,
		"defeated": defeated_ids.size(),
		"keepers": keepers,
	}


func boss_slam(boss, ground_position: Vector3, radius: float, damage: float) -> void:
	if not is_instance_valid(boss):
		return
	fx.ring_wave(ground_position, Palette.CORAL, radius + 0.35, 0.58, 0.11)
	fx.ring_wave(ground_position, Palette.GOLD_SOFT, radius * 0.58, 0.46, 0.12)
	fx.burst(ground_position + Vector3(0, 0.25, 0), Palette.PEACH, 42, 7.0, 0.2, 0.75, -3.0)
	add_camera_shake(0.55)
	play_sfx("slam", -1.0)
	if state != GameState.PLAYING or not is_instance_valid(player) or player.hp <= 0.0:
		return
	var flat := _flat_distance(player.global_position, ground_position)
	if flat > radius:
		return
	if player.global_position.y > 1.38:
		fx.floating_text(player.global_position + Vector3(0, 0.2, 0), "LEAPED!", Palette.MINT, true)
		return
	player.take_damage(damage, ground_position)


func show_boss_telegraph(ground_position: Vector3, radius: float, windup: float) -> void:
	fx.telegraph(ground_position, radius, windup, Palette.CORAL)
	play_sfx("telegraph", -5.0)


# ---------------------------------------------------------------------------
# Small helpers
# ---------------------------------------------------------------------------

func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
