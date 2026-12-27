extends SceneTree
## Full, headless journey through Lumen Roll: menus, movement, gate collision,
## all three keeper quests, boss phases, ending, saving, reloading, continuing,
## and the gentle defeat/respawn loop.
##
## Run with: godot --headless --path . --script res://tests/smoke_test.gd
## (or use the godot_run_headless tool).

const SAVE_PATH := "user://lumen_roll_save.json"

var checks := 0
var failures: Array[String] = []
var _had_saved_journey := false
var _saved_journey_text := ""


func _check(condition: bool, label: String, detail: String = "") -> void:
	checks += 1
	if condition:
		if not detail.is_empty():
			print("  PASS  %s  (%s)" % [label, detail])
		else:
			print("  PASS  %s" % label)
	else:
		failures.append(label)
		print("  FAIL  %s  %s" % [label, detail])


func _wait_frames(count: int) -> void:
	for i in count:
		await process_frame


func _wait_physics(count: int) -> void:
	for i in count:
		await physics_frame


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


func _teleport_to(s, position: Vector3) -> void:
	s.player.global_position = position
	s.player.velocity = Vector3.ZERO
	await _wait_physics(2)
	await _wait_frames(2)


func _goto_keeper(s, npc_id: String) -> void:
	await _teleport_to(s, s.world.npc_spots[npc_id] + Vector3(-1.8, 0.78, 0.2))


func _advance(s, count: int) -> void:
	for i in count:
		s.advance_dialogue()
		await _wait_frames(2)


func _count_summoned(s) -> int:
	var n := 0
	for e in s.enemies:
		if is_instance_valid(e) and str(e.enemy_id).begins_with("summon_") and e.is_alive():
			n += 1
	return n


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	print("\n=== LUMEN ROLL — SMOKE TEST ===")
	await _wait_frames(2)
	_backup_and_clear_save()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene = packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	await _wait_frames(4)
	var s = current_scene

	print("\n[1] Title, content, and menus")
	_check(s.state == s.GameState.TITLE, "starts at the title screen")
	_check(s.ui._title_root.visible, "title overlay is visible")
	_check(not s.ui._hud.visible, "HUD is hidden under the title")
	_check(s.enemies.size() == 13, "all 13 enemies staged for the title backdrop", "got %d" % s.enemies.size())
	_check(s.pickups.size() == 44, "all 44 collectibles staged", "got %d" % s.pickups.size())
	_check(s.ui._continue_button.visible == false, "fresh install hides Continue")
	_check(s._sfx_streams.size() >= 18, "procedural sound effects were built", "%d effects" % s._sfx_streams.size())

	s.ui._howto_title_button.pressed.emit()
	await _wait_frames(2)
	_check(s.ui._howto_root.visible, "How to Play opens from the title")
	s.ui._howto_close_button.pressed.emit()
	await _wait_frames(2)
	_check(not s.ui._howto_root.visible, "How to Play closes back to the title")
	_check(s.state == s.GameState.TITLE, "still on the title after the guide closes")

	print("\n[2] Starting fresh and basic controls")
	s.ui._start_button.pressed.emit()
	await _wait_frames(4)
	_check(s.state == s.GameState.PLAYING, "Begin the Adventure enters play")
	_check(not s.ui._title_root.visible and s.ui._hud.visible, "title hides and HUD appears")
	_check(s.flags.get("started", false), "started flag is set")
	_check(s.ui._quest_title.text == "A Fading Light", "first thread points to Luma", s.ui._quest_title.text)
	_check(s.world._gate_body.collision_layer == 1, "Sun Gate is closed at the start")
	_check(FileAccess.file_exists(SAVE_PATH), "new adventure writes a save")

	var start_pos: Vector3 = s.player.global_position
	Input.action_press("move_forward")
	await _wait_physics(22)
	Input.action_release("move_forward")
	await _wait_frames(2)
	_check(start_pos.z - s.player.global_position.z > 0.8, "W / forward rolls Pip north", "dz %.2f" % (start_pos.z - s.player.global_position.z))
	_check(absf(s.player.global_position.x - start_pos.x) < 0.35, "straight input keeps Pip on the path", "dx %.2f" % (s.player.global_position.x - start_pos.x))

	await _wait_physics(10)
	var ground_y: float = s.player.global_position.y
	Input.action_press("jump")
	await _wait_physics(2)
	Input.action_release("jump")
	var peak_y := ground_y
	for i in 18:
		await physics_frame
		peak_y = maxf(peak_y, s.player.global_position.y)
	_check(peak_y - ground_y > 0.6, "Space gives Pip a buoyant jump", "lift %.2f" % (peak_y - ground_y))
	await _wait_physics(30)

	print("\n[3] Closed gate, dialogue input, journal, pause")
	await _teleport_to(s, Vector3(0.0, 0.82, -10.6))
	s.player.active = true
	s.player.camera_yaw = 0.0
	s._yaw = 0.0
	Input.action_press("move_forward")
	await _wait_physics(55)
	Input.action_release("move_forward")
	await _wait_frames(2)
	_check(s.player.global_position.z > -12.0 and s.player.global_position.z < -10.9, "closed Sun Gate stops Pip on the path", "z %.2f" % s.player.global_position.z)

	s.player.invulnerable = 45.0
	await _goto_keeper(s, "luma")
	s._update_interaction()
	_check(s._interact_target.get("id", "") == "luma", "standing by Luma's gold ring targets her")
	_check(s._prompt_cache == "Talk to Luma", "interaction prompt names Luma", s._prompt_cache)
	await _tap("interact")
	_check(s.state == s.GameState.DIALOGUE, "E opens dialogue")
	_check(s.ui._dialogue_root.visible and s.ui._dialogue_speaker.text.contains("LUMA"), "dialogue panel shows Luma")
	_check(s._dialogue_lines.size() == 3, "Luma's opening has three story beats")
	await _tap("interact")
	await _tap("interact")
	_check(s.state == s.GameState.DIALOGUE, "final line still awaits its finishing press")
	await _tap("interact")
	_check(s.state == s.GameState.PLAYING, "finishing dialogue returns to play")
	_check(s.flags.get("met_luma", false), "Luma records that you met")
	_check(s.ui._quest_title.text == "Two Keepers, Two Sigils", "two-keeper thread begins", s.ui._quest_title.text)

	await _tap("journal")
	_check(s.state == s.GameState.JOURNAL and s.ui._journal_root.visible, "Tab opens the Adventure Journal")
	_check(s.ui._journal_vbox.get_child_count() >= 5, "journal is populated with threads and controls", "%d blocks" % s.ui._journal_vbox.get_child_count())
	await _tap("journal")
	_check(s.state == s.GameState.PLAYING and not s.ui._journal_root.visible, "Tab closes the journal")

	await _tap("pause")
	_check(s.state == s.GameState.PAUSED and s.ui._pause_root.visible, "Esc opens the pause menu")
	s.ui._save_button.pressed.emit()
	await _wait_frames(3)
	_check(FileAccess.file_exists(SAVE_PATH), "Save Game writes the save file")
	await _tap("journal")
	_check(s.state == s.GameState.JOURNAL and not s.ui._pause_root.visible, "Tab opens the journal from Pause")
	await _tap("pause")
	_check(s.state == s.GameState.PAUSED and s.ui._pause_root.visible, "Esc returns from Journal to Pause")
	await _tap("pause")
	_check(s.state == s.GameState.PLAYING and not s.ui._pause_root.visible, "Esc resumes the game")

	print("\n[4] Clover Glade: Moss and the Dewblooms")
	s.player.invulnerable = 60.0
	await _goto_keeper(s, "moss")
	_check(s._interact_target.get("id", "") == "moss", "Moss is targetable inside her mint ring")
	await _tap("interact")
	_check(s.state == s.GameState.DIALOGUE and s._dialogue_lines.size() == 3, "Moss introduces the Dewbloom task")
	await _advance(s, 3)
	_check(s.state == s.GameState.PLAYING and s.flags.get("moss_started", false), "Moss's thread is now active")
	_check(s.pickups.has("dewbloom_0") and s.pickups["dewbloom_0"].visible, "Dewblooms appear when Moss asks")
	_check(s.ui._quest_hint.text.contains("Dewblooms 0 / 3"), "tracker shows Dewbloom progress", s.ui._quest_hint.text)
	for id in ["dewbloom_0", "dewbloom_1", "dewbloom_2"]:
		if s.pickups.has(id):
			await _teleport_to(s, s.pickups[id].global_position + Vector3(0.0, -0.2, 0.0))
			await _wait_physics(7)
			await _wait_frames(2)
			_check(not s.pickups.has(id), "roll-through collects %s" % id)
	_check(int(s.flags.get("dewblooms", 0)) == 3, "all three Dewblooms are counted", str(s.flags.get("dewblooms", 0)))
	await _goto_keeper(s, "moss")
	await _tap("interact")
	_check(s._dialogue_lines.size() == 2, "Moss has a two-line thank you")
	await _advance(s, 2)
	_check(s.flags.get("moss_done", false), "Moss's thread completes")
	_check(s.player.clover_charm and s.player.max_hp >= 120.0, "Clover Charm adds +20 heartlight", "max HP %.0f" % s.player.max_hp)
	_check(s.ui._quest_title.text == "Tinker's Brass Heart", "tracker moves on to Tinker", s.ui._quest_title.text)
	_check(s.world._sun_level >= 1.0, "first sigil warms the Sunstone", "sun level %.0f" % s.world._sun_level)

	print("\n[5] Prism Hollow: Tinker, the Brass Heart, and Star Burst")
	await _goto_keeper(s, "tinker")
	_check(s._interact_target.get("id", "") == "tinker", "Tinker is targetable inside his cyan ring")
	await _tap("interact")
	_check(s.state == s.GameState.DIALOGUE and s._dialogue_lines.size() == 3, "Tinker explains the missing Brass Heart")
	await _advance(s, 3)
	_check(s.flags.get("tinker_started", false), "Tinker's thread is active")
	_check(s.pickups.has("brass_heart") and s.pickups["brass_heart"].visible, "Brass Heart appears on its pedestal")
	await _teleport_to(s, s.pickups["brass_heart"].global_position + Vector3(-1.6, -0.2, 0.0))
	s._update_interaction()
	_check(s._interact_target.get("id", "") == "brass_heart", "Brass Heart shows a pickup prompt")
	_check(s._prompt_cache == "Pick Up the Brass Heart", "prompt names the Brass Heart", s._prompt_cache)
	await _tap("interact")
	_check(s.flags.get("has_brass_heart", false) and not s.pickups.has("brass_heart"), "E picks up the Brass Heart")
	await _goto_keeper(s, "tinker")
	await _tap("interact")
	_check(s._dialogue_lines.size() == 3, "Tinker celebrates and tunes the reward")
	await _advance(s, 3)
	_check(s.flags.get("tinker_done", false), "Tinker's thread completes")
	_check(s.player.star_burst_unlocked, "Star Burst is unlocked")
	_check(s.ui._quest_title.text == "Wake the Sunstone", "tracker asks you to return to Luma", s.ui._quest_title.text)
	_check(s.world._sun_level >= 2.0, "second sigil brightens the Sunstone further", "sun level %.0f" % s.world._sun_level)

	print("\n[6] Luma forges the Sun Sigil; the gate opens")
	await _goto_keeper(s, "luma")
	await _tap("interact")
	_check(s._dialogue_lines.size() == 3, "Luma explains the King's leap and recovery")
	await _advance(s, 3)
	_check(s.flags.get("sun_sigil", false) and s.flags.get("gate_open", false), "Sun Sigil is forged and the gate opens")
	_check(s.world._gate_body.collision_layer == 0, "gate collider is disabled")
	_check(s.ui._quest_title.text == "The Wilted Crown", "final thread is active", s.ui._quest_title.text)
	await _teleport_to(s, Vector3(0.0, 0.82, -10.6))
	s.player.active = true
	s.player.camera_yaw = 0.0
	s._yaw = 0.0
	Input.action_press("move_forward")
	await _wait_physics(52)
	Input.action_release("move_forward")
	await _wait_frames(2)
	_check(s.player.global_position.z < -14.0, "Pip rolls freely through the open Sun Gate", "z %.2f" % s.player.global_position.z)

	print("\n[7] The Wilted King: awakening, enrage, slam, and victory")
	await _teleport_to(s, Vector3(0.0, 0.86, -22.8))
	await _wait_physics(18)
	await _wait_frames(2)
	var boss = s.enemy_nodes.get("wilted_king")
	_check(boss != null and boss.boss_engaged, "the King wakes when Pip enters the arena")
	_check(s.ui._boss_panel.visible and s.ui._boss_name.text == "THE WILTED KING", "boss bar appears", s.ui._boss_name.text)
	if boss != null:
		boss._slam_cooldown = 999.0
		boss._state = "chase"
		boss.hp = 95.0
		boss.take_damage(20.0, s.player.global_position, Vector3(0, 0, -1))
		await _wait_frames(3)
		_check(boss._enraged, "crossing half health enrages the King")
		_check(_count_summoned(s) == 2, "enrage summons two Grumble adds", "%d adds" % _count_summoned(s))
		_check(s.ui._boss_phase.text.contains("ENRAGED"), "boss hint announces the enrage", s.ui._boss_phase.text)
		# Freeze actors to test the dodge window cleanly.
		boss.active = false
		for e in s.enemies.duplicate():
			if is_instance_valid(e) and str(e.enemy_id).begins_with("summon_"):
				e.active = false
		s.player.invulnerable = 0.0
		s.player.hp = 100.0
		s.player.velocity = Vector3.ZERO
		s.player.global_position = Vector3(0.0, 1.8, -23.0)
		s.boss_slam(boss, Vector3(0.0, 0.05, -23.0), 4.2, 14.0)
		_check(s.player.hp == 100.0, "a well-timed leap dodges the slam")
		s.player.invulnerable = 0.0
		s.player.global_position = Vector3(0.0, 0.82, -23.0)
		s.boss_slam(boss, Vector3(0.0, 0.05, -23.0), 4.2, 14.0)
		_check(s.player.hp == 86.0, "standing in the slam ring takes 14 damage", "hp %.0f" % s.player.hp)
		_check(s.ui._damage_flash.color.a > 0.0, "getting hurt flashes the screen")
		# Finish the fight.
		s.player.invulnerable = 30.0
		await _teleport_to(s, Vector3(0.0, 0.86, -23.0))
		boss.take_damage(9999.0, s.player.global_position, Vector3(0, 0, -1))
		await _wait_frames(4)
		_check(s.flags.get("boss_defeated", false), "the Wilted King is defeated")
		_check(s.state == s.GameState.CUTSCENE and s._victory_in_progress, "victory celebration plays before the ending card")
		_check(_count_summoned(s) == 0, "summoned adds are cleared on victory")
		_check(s.world._sun_level == 3.0, "the Sunstone is fully restored", "sun level %.1f" % s.world._sun_level)
		await create_timer(3.2).timeout
		await _wait_frames(2)
		_check(s.state == s.GameState.ENDING and s.ui._ending_root.visible, "ending card appears after the celebration")
		_check(s.ui._ending_title.text == "The Light Returns", "ending has its title", s.ui._ending_title.text)
		_check(s.ui._ending_stats.text.contains("keepers helped"), "ending reports your journey stats", s.ui._ending_stats.text)
		s.ui._ending_keep_button.pressed.emit()
		await _wait_frames(3)
		_check(s.state == s.GameState.PLAYING and not s.ui._ending_root.visible, "Keep Exploring returns to the island")
		_check(s.ui._quest_title.text == "Auralune Rekindled", "post-game thread is peaceful", s.ui._quest_title.text)

	print("\n[8] Gentle defeat, saving, returning to title, and continuing")
	s.player.invulnerable = 0.0
	s.player.hp = 1.0
	s.player.take_damage(999.0, s.player.global_position + Vector3(1, 0, 0))
	await _wait_frames(3)
	_check(s.state == s.GameState.CUTSCENE and s._respawning, "defeat starts the gentle respawn sequence")
	await create_timer(1.15).timeout
	await _wait_frames(3)
	_check(s.state == s.GameState.PLAYING, "Pip returns to play after defeated")
	_check(s.player.hp == s.player.max_hp, "heartlight is fully restored", "%.0f / %.0f" % [s.player.hp, s.player.max_hp])
	_check(Vector2(s.player.global_position.x, s.player.global_position.z).length() < 9.0, "respawn is beside Luma in the plaza", str(s.player.global_position))
	_check(s.flags.get("boss_defeated", false) and s.player.star_burst_unlocked, "defeat keeps every quest reward and gift")
	_check(s.player.active, "Pip can move again after respawn")

	await _tap("pause")
	s.ui._save_button.pressed.emit()
	await _wait_frames(3)
	s.ui._pause_title_button.pressed.emit()
	await _wait_frames(6)
	var s2 = current_scene
	_check(s2 != s, "Return to Title reloads the title scene")
	_check(s2.state == s2.GameState.TITLE and s2.ui._title_root.visible, "fresh scene lands on title")
	_check(s2.ui._continue_button.visible, "Continue is offered with a save present")
	_check(s2.ui._start_button.text == "Begin a New Adventure", "new-game button explains it starts over", s2.ui._start_button.text)
	s2.ui._start_button.pressed.emit()
	await _wait_frames(2)
	_check(s2.ui._confirm_root.visible, "starting over asks for confirmation when a save exists")
	s2.ui._confirm_back_button.pressed.emit()
	await _wait_frames(2)
	_check(not s2.ui._confirm_root.visible and s2.state == s2.GameState.TITLE, "Keep My Journey dismisses the warning")
	s2.ui._continue_button.pressed.emit()
	await _wait_frames(5)
	_check(s2.state == s2.GameState.PLAYING and s2.ui._hud.visible, "Continue puts you back on the island")
	_check(s2.flags.get("boss_defeated", false) and s2.flags.get("moss_done", false) and s2.flags.get("tinker_done", false), "flags survive save / reload")
	_check(s2.player.star_burst_unlocked and s2.player.clover_charm, "gifts survive save / reload")
	_check(s2.player.level >= 2, "levels survive save / reload", "level %d" % s2.player.level)
	_check(not s2.enemy_nodes.has("wilted_king"), "defeated boss does not respawn")
	_check(s2.enemies.size() == 12, "remaining enemies are recreated without duplicates", "%d enemies" % s2.enemies.size())
	_check(s2.world._sun_level == 3.0 and s2.world._gate_body.collision_layer == 0, "restored Sunstone and open gate survive reload")
	_check(s2.ui._quest_title.text == "Auralune Rekindled", "post-game thread returns after Continue", s2.ui._quest_title.text)
	_check(s2.get_quest_targets().is_empty(), "post-game minimap has no urgent target")

	print("\n[9] Starting fresh really resets the island")
	await _tap("pause")
	s2.ui._pause_title_button.pressed.emit()
	await _wait_frames(6)
	var s3 = current_scene
	s3.ui._start_button.pressed.emit()
	await _wait_frames(2)
	_check(s3.ui._confirm_root.visible, "new adventure from a saved title asks again")
	s3.ui._confirm_fresh_button.pressed.emit()
	await _wait_frames(5)
	_check(s3.state == s3.GameState.PLAYING and s3.ui._hud.visible, "Start Fresh enters a clean playthrough")
	_check(not s3.flags.get("met_luma", false) and not s3.flags.get("boss_defeated", false), "story flags reset on a fresh start")
	_check(s3.player.level == 1 and not s3.player.star_burst_unlocked and not s3.player.clover_charm, "Pip's levels and gifts reset")
	_check(s3.enemies.size() == 13 and s3.enemy_nodes.has("wilted_king"), "every enemy and the boss return")
	_check(s3.pickups.size() == 44, "every collectible returns", "%d pickups" % s3.pickups.size())
	_check(s3.world._gate_body.collision_layer == 1 and s3.world._sun_level == 0.0, "gate closes and Sunstone sleeps again")
	_check(s3.player.max_hp == 100.0 and s3.player.hp == 100.0, "Pip starts with a fresh 100 heartlight")

	print("\n=== RESULT: %d checks, %d failure(s) ===" % [checks, failures.size()])
	if not failures.is_empty():
		print("FAILED: " + " | ".join(failures))
	_cleanup_after_test()
	quit(0 if failures.is_empty() else 1)


func _remove_save() -> void:
	var absolute := ProjectSettings.globalize_path(SAVE_PATH)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(absolute)


func _backup_and_clear_save() -> void:
	# A real player's journey is never thrown away by running the tests: we
	# tuck the save file aside and put it back when the checks are over.
	_had_saved_journey = FileAccess.file_exists(SAVE_PATH)
	if _had_saved_journey:
		_saved_journey_text = FileAccess.get_file_as_string(SAVE_PATH)
	_remove_save()


func _cleanup_after_test() -> void:
	# The game saves on window-close, including the quit at the end of this
	# test. Flip that switch off for the test scene first so the fresh test
	# journey is not written straight back over the cleaned save slot.
	var s = current_scene
	if s != null and s.get("flags") != null:
		s.flags["started"] = false
	_remove_save()
	if _had_saved_journey:
		var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		if file != null:
			file.store_string(_saved_journey_text)
			file.close()
