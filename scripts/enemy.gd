extends CharacterBody3D
## A grumpy Grumble, a spiky Crystalback, or the Wilted King himself.
## Regular enemies wander close to home; the King has a telegraphed leap slam
## that can be jumped over, a short vulnerable recovery, and one enraged phase.

const Palette = preload("res://scripts/palette.gd")

signal died(enemy)
signal damaged(enemy, amount: float)
signal enrage_triggered(enemy)
signal boss_awakened(enemy)
signal boss_disengaged(enemy)
signal sound_requested(sound_name: String)

var enemy_id := ""
var kind := "grumble"
var display_name := "Grumble"
var is_boss := false
var active := false
var hp := 24.0
var max_hp := 24.0
var contact_damage := 6.0
var move_speed := 2.5
var contact_radius := 0.72
var xp_reward := 14
var stardust_reward := 2
var aggro_radius := 10.5
var leash_radius := 13.5
var home_position := Vector3.ZERO
var arena_center := Vector3(0, 0.05, -26.2)
var game

var _visual: Node3D
var _body_mat: StandardMaterial3D
var _base_color := Color.WHITE
var _label: Label3D
var _health_fill: MeshInstance3D
var _health_bg: MeshInstance3D
var _time := 0.0
var _phase := 0.0
var _flash_timer := 0.0
var _dying := false
var _aggro := false
var _hit_stun := 0.0
var _visual_base_y := 0.18
var _orbit_root: Node3D
var _crown_spikes: Array[Node3D] = []
var _bob_scale := 0.16

# Boss-only state.
var boss_engaged := false
var _state := "chase"
var _slam_cooldown := 2.6
var _slam_windup := 0.85
var _slam_timer := 0.0
var _recover_timer := 0.0
var _slam_target := Vector3.ZERO
var _slam_radius := 4.2
var _slam_damage := 14.0
var _enraged := false
var _jump_peak := 0.0
var _has_awakened_once := false


func setup(id: String, enemy_kind: String, world_ref) -> void:
	enemy_id = id
	kind = enemy_kind
	match kind:
		"crystalback":
			display_name = "Crystalback"
			max_hp = 36.0
			contact_damage = 8.0
			move_speed = 2.15
			contact_radius = 0.84
			xp_reward = 22
			stardust_reward = 3
			aggro_radius = 11.5
			leash_radius = 14.0
		"boss":
			display_name = "The Wilted King"
			is_boss = true
			max_hp = 170.0
			contact_damage = 9.0
			move_speed = 2.05
			contact_radius = 1.32
			xp_reward = 110
			stardust_reward = 12
			aggro_radius = 13.5
			leash_radius = 16.0
			if world_ref != null:
				arena_center = world_ref.get_arena_center()
		_:
			display_name = "Grumble"
			max_hp = 24.0
			contact_damage = 6.0
			move_speed = 2.55
			contact_radius = 0.72
			xp_reward = 14
			stardust_reward = 2
			aggro_radius = 10.5
			leash_radius = 13.5
	hp = max_hp
	phase_randomize()
	home_position = Vector3(global_position.x, 0.05, global_position.z)
	collision_layer = 4
	collision_mask = 1
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	floor_snap_length = 0.4
	floor_max_angle = deg_to_rad(52.0)
	safe_margin = 0.025
	add_to_group("enemies")
	_build_collider()
	_visual = Node3D.new()
	_visual.name = "EnemyVisual"
	add_child(_visual)
	match kind:
		"crystalback":
			_build_crystalback()
		"boss":
			_build_boss()
		_:
			_build_grumble()
	_build_health_display()
	# Leave a little space above the ground.
	global_position.y = maxf(global_position.y, 0.05 + contact_radius)


func phase_randomize() -> void:
	_phase = float(abs(hash(enemy_id)) % 1000) * 0.013


func _build_collider() -> void:
	var collider := CollisionShape3D.new()
	collider.name = "EnemyCollider"
	var shape := SphereShape3D.new()
	shape.radius = contact_radius
	collider.shape = shape
	add_child(collider)


func _build_grumble() -> void:
	_visual_base_y = 0.0
	_body_mat = _solid_mat(Color("#8e6bd6"), 0.12, 0.75, 0.0)
	_base_color = _body_mat.albedo_color
	_mi(_visual, _sphere_mesh(0.7, 24, 14), _body_mat, Vector3(0, 0.04, 0), Vector3(1.0, 0.92, 1.0))
	# Bouncy little feet.
	for side in [-1.0, 1.0]:
		_mi(_visual, _sphere_mesh(0.21, 12, 6), _solid_mat(Color("#5f4a9c"), 0.04, 0.82), Vector3(side * 0.37, -0.53, 0.12), Vector3(1.05, 0.55, 1.3))
	# A ragged row of soft violet spikes down the back.
	for i in 3:
		var p := Vector3(0.0, 0.61 - i * 0.13, -0.34 - i * 0.15)
		_mi(_visual, _sphere_mesh(0.16, 10, 6), _solid_mat(Color("#ad8df5"), 0.25, 0.6), p, Vector3(0.78, 1.55, 0.7), Vector3(deg_to_rad(-22), 0, 0))
	# Angry eyebrows, bright eyes, and a wobbly frown.
	var eye_white := _solid_mat(Color("#fff3cf"), 0.6, 0.3, 0.0, true)
	var eye_dark := _solid_mat(Color("#2b1b43"), 0.0, 0.25, 0.0, true)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.23
		_mi(_visual, _sphere_mesh(0.165, 16, 8), eye_white, Vector3(x, 0.12, 0.56), Vector3(0.92, 0.88, 0.5))
		_mi(_visual, _sphere_mesh(0.078, 12, 6), eye_dark, Vector3(x - side * 0.025, 0.105, 0.652), Vector3(0.9, 0.95, 0.5))
		_mi(_visual, _sphere_mesh(0.03, 8, 4), _solid_mat(Palette.WHITE, 1.0, 0.2, 0.0, true), Vector3(x - side * 0.04, 0.15, 0.69))
		_mi(_visual, _box_mesh(Vector3(0.34, 0.085, 0.09)), _solid_mat(Color("#4a347f"), 0.0, 0.8), Vector3(x - side * 0.01, 0.32, 0.6), Vector3.ONE, Vector3(0, 0, side * deg_to_rad(-24)))
	# Cheeks and gritted mouth.
	for side in [-1.0, 1.0]:
		_mi(_visual, _sphere_mesh(0.085, 12, 6), _solid_mat(Palette.CORAL, 0.3, 0.5), Vector3(side * 0.4, -0.08, 0.49), Vector3(1.0, 0.52, 0.28))
	_mi(_visual, _sphere_mesh(0.085, 12, 6), _solid_mat(Color("#42285c"), 0.0, 0.6, 0.0, true), Vector3(0, -0.27, 0.57), Vector3(1.18, 0.4, 0.35))
	_mi(_visual, _box_mesh(Vector3(0.055, 0.095, 0.05)), _solid_mat(Palette.CREAM, 0.3, 0.5), Vector3(-0.055, -0.25, 0.635), Vector3.ONE, Vector3(0, 0, deg_to_rad(5)))
	_mi(_visual, _box_mesh(Vector3(0.055, 0.095, 0.05)), _solid_mat(Palette.CREAM, 0.3, 0.5), Vector3(0.055, -0.25, 0.635), Vector3.ONE, Vector3(0, 0, deg_to_rad(-5)))
	_bob_scale = 0.17


func _build_crystalback() -> void:
	_visual_base_y = 0.0
	_body_mat = _solid_mat(Color("#6458ab"), 0.1, 0.58, 0.16)
	_base_color = _body_mat.albedo_color
	_mi(_visual, _sphere_mesh(0.78, 24, 14), _body_mat, Vector3(0, 0.0, 0), Vector3(1.0, 0.9, 1.0))
	# Thick plated belly.
	_mi(_visual, _sphere_mesh(0.64, 22, 12), _solid_mat(Color("#8d82cf"), 0.08, 0.55, 0.1), Vector3(0, -0.11, 0.23), Vector3(0.88, 0.72, 0.78))
	# Back crystals.
	for i in 5:
		var a := float(i) * TAU / 5.0 + 0.3
		var pos := Vector3(cos(a) * 0.38, 0.58 + (0.12 if i % 2 == 0 else 0.0), -0.22 + sin(a) * 0.28)
		var h := 0.72 if i % 2 == 0 else 0.48
		var crystal := _mi(_visual, _cone_mesh(0.0, 0.17, h, 6), _solid_mat(Palette.CYAN.lerp(Palette.LAVENDER, 0.25), 1.25, 0.25, 0.12), pos, Vector3.ONE, Vector3(sin(a) * 0.2, 0, -cos(a) * 0.3))
		crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Stubby feet.
	for side in [-1.0, 1.0]:
		_mi(_visual, _sphere_mesh(0.23, 12, 6), _solid_mat(Color("#4e468c"), 0.04, 0.7), Vector3(side * 0.39, -0.56, 0.15), Vector3(1.08, 0.5, 1.35))
	# Grumpy brow and bright cyan eyes.
	var eye_white := _solid_mat(Color("#d9fff7"), 0.45, 0.25, 0.0, true)
	var eye_dark := _solid_mat(Color("#201c47"), 0.0, 0.25, 0.0, true)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.245
		_mi(_visual, _sphere_mesh(0.185, 16, 8), eye_white, Vector3(x, 0.13, 0.59), Vector3(0.92, 0.88, 0.48))
		_mi(_visual, _sphere_mesh(0.085, 12, 6), eye_dark, Vector3(x - side * 0.02, 0.115, 0.69), Vector3(0.9, 1.05, 0.48))
		_mi(_visual, _sphere_mesh(0.03, 8, 5), _solid_mat(Palette.WHITE, 1.0, 0.2, 0.0, true), Vector3(x - side * 0.04, 0.155, 0.73))
		_mi(_visual, _box_mesh(Vector3(0.39, 0.095, 0.1)), _solid_mat(Color("#383064"), 0.0, 0.7, 0.15), Vector3(x - side * 0.01, 0.355, 0.64), Vector3.ONE, Vector3(0, 0, side * deg_to_rad(-22)))
	var mouth := _solid_mat(Color("#2b1d51"), 0.0, 0.6, 0.0, true)
	for i in 3:
		var x := (float(i) - 1.0) * 0.11
		_mi(_visual, _sphere_mesh(0.06, 10, 5), mouth, Vector3(x, -0.245 + absf(x) * 0.18, 0.68), Vector3(1.1, 0.55, 0.36))
	# A few spare gems along the body.
	for i in 4:
		var a := float(i) * TAU / 4.0 + 0.8
		_mi(_visual, _sphere_mesh(0.08, 6, 3), _solid_mat(Palette.CYAN, 1.45, 0.3, 0.12), Vector3(cos(a) * 0.63, -0.03 + sin(a * 2.0) * 0.3, 0.38 + sin(a) * 0.1), Vector3(0.9, 1.3, 0.6))
	_bob_scale = 0.13


func _build_boss() -> void:
	_visual_base_y = 0.0
	_body_mat = _solid_mat(Color("#4c397d"), 0.12, 0.62, 0.1)
	_base_color = _body_mat.albedo_color
	_mi(_visual, _sphere_mesh(1.27, 32, 18), _body_mat, Vector3.ZERO, Vector3(1.0, 0.94, 1.0))
	_mi(_visual, _sphere_mesh(1.02, 26, 14), _solid_mat(Color("#604992"), 0.1, 0.68), Vector3(0, -0.14, 0.33), Vector3(0.92, 0.82, 0.72))
	# Thorny shoulder crystals.
	for i in 5:
		var a := float(i) * TAU / 5.0 + 0.38
		var p := Vector3(cos(a) * 0.86, 0.78 + (0.22 if i == 4 else 0.0), -0.2 + sin(a) * 0.52)
		var color: Color = Palette.LAVENDER if i % 2 == 0 else Palette.ROSE
		var thorn := _mi(_visual, _cone_mesh(0.0, 0.23, 0.88, 6), _solid_mat(color.darkened(0.12), 0.85, 0.34, 0.12), p, Vector3.ONE, Vector3(sin(a) * 0.35, 0, -cos(a) * 0.32))
		_crown_spikes.append(thorn)

	# The Wilted Crown: five crooked gold prongs circling a dark band.
	var crown := Node3D.new()
	crown.name = "WiltedCrown"
	crown.position = Vector3(0, 1.24, 0)
	_visual.add_child(crown)
	_mi(crown, _torus_mesh(0.72, 0.95, 40, 8), _solid_mat(Palette.GOLD.lerp(Palette.PLUM, 0.18), 0.55, 0.3, 0.58), Vector3.ZERO, Vector3(1.0, 0.42, 1.0))
	for i in 6:
		var a := float(i) * TAU / 6.0 + 0.2
		var h := 0.82 if i % 2 == 0 else 0.58
		var spike := _mi(crown, _cone_mesh(0.0, 0.2, h, 5), _solid_mat(Palette.GOLD, 0.7, 0.26, 0.52), Vector3(cos(a) * 0.78, 0.24 + h * 0.34, sin(a) * 0.78), Vector3.ONE, Vector3(sin(a) * 0.25, 0, -cos(a) * 0.35))
		_crown_spikes.append(spike)
	_mi(crown, _sphere_mesh(0.17, 12, 6), _solid_mat(Palette.ROSE, 2.2, 0.25, 0.12), Vector3(0, 0.08, 0.84), Vector3(1.0, 1.25, 0.72))

	# Heavy-lidded kingly eyes.
	var eye_white := _solid_mat(Color("#fff0c2"), 0.4, 0.25, 0.0, true)
	var eye_dark := _solid_mat(Color("#211730"), 0.0, 0.25, 0.0, true)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.43
		_mi(_visual, _sphere_mesh(0.255, 20, 10), eye_white, Vector3(x, 0.15, 1.05), Vector3(1.0, 0.76, 0.48))
		_mi(_visual, _sphere_mesh(0.108, 14, 7), eye_dark, Vector3(x - side * 0.025, 0.105, 1.225), Vector3(0.92, 1.04, 0.5))
		_mi(_visual, _sphere_mesh(0.035, 8, 5), _solid_mat(Palette.WHITE, 1.0, 0.2, 0.0, true), Vector3(x - side * 0.055, 0.155, 1.275))
		_mi(_visual, _box_mesh(Vector3(0.62, 0.14, 0.14)), _solid_mat(Color("#2e214c"), 0.0, 0.8), Vector3(x - side * 0.015, 0.52, 1.08), Vector3.ONE, Vector3(0, 0, side * deg_to_rad(-18)))
		# Wilted moustache curls.
		_mi(_visual, _sphere_mesh(0.17, 14, 7), _solid_mat(Color("#3a285f"), 0.0, 0.8), Vector3(side * 0.35, -0.31, 1.16), Vector3(1.5, 0.38, 0.36), Vector3(0, 0, side * deg_to_rad(22)))
	var mouth_mat := _solid_mat(Color("#241631"), 0.0, 0.7, 0.0, true)
	_mi(_visual, _sphere_mesh(0.15, 16, 8), mouth_mat, Vector3(0.0, -0.32, 1.22), Vector3(1.45, 0.6, 0.35))
	for i in 3:
		var x := (float(i) - 1.0) * 0.15
		_mi(_visual, _sphere_mesh(0.062, 10, 5), _solid_mat(Palette.LILAC, 0.5, 0.5), Vector3(x, -0.285 + absf(x) * 0.1, 1.35), Vector3(1.0, 0.85, 0.36))
	# Dark little feet and a faint aura.
	for side in [-1.0, 1.0]:
		_mi(_visual, _sphere_mesh(0.36, 16, 8), _solid_mat(Color("#322350"), 0.06, 0.7), Vector3(side * 0.62, -1.0, 0.25), Vector3(1.0, 0.52, 1.3))
	_orbit_root = Node3D.new()
	_orbit_root.position = Vector3(0, 0.08, 0)
	_visual.add_child(_orbit_root)
	for i in 6:
		var a := float(i) * TAU / 6.0
		var shard := _mi(_orbit_root, _cone_mesh(0.0, 0.13, 0.52, 5), _solid_mat(Palette.LAVENDER if i % 2 == 0 else Palette.ROSE, 1.2, 0.28, 0.15), Vector3(cos(a) * 1.9, 0.35 + sin(a * 2.0) * 0.2, sin(a) * 1.9), Vector3.ONE, Vector3(deg_to_rad(25), 0, deg_to_rad(55)))
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var aura := OmniLight3D.new()
	aura.light_color = Color("#ff82a8")
	aura.light_energy = 1.1
	aura.omni_range = 8.5
	aura.omni_attenuation = 1.5
	aura.shadow_enabled = false
	_visual.add_child(aura)
	_bob_scale = 0.1


func _build_health_display() -> void:
	if is_boss:
		return
	_label = Label3D.new()
	_label.text = "%s  %d / %d" % [display_name, int(max_hp), int(max_hp)]
	_label.position = Vector3(0, 1.48 if kind == "grumble" else 1.78, 0)
	_label.font_size = 34
	_label.pixel_size = 0.0076
	_label.modulate = Palette.CREAM
	_label.outline_modulate = Palette.INK
	_label.outline_size = 11
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = false
	_label.shaded = false
	_visual.add_child(_label)


func _update_label() -> void:
	if is_instance_valid(_label):
		_label.text = "%s  %d / %d" % [display_name, int(ceil(hp)), int(max_hp)]
		if hp / max_hp <= 0.34:
			_label.modulate = Palette.CORAL
		else:
			_label.modulate = Palette.CREAM


func is_alive() -> bool:
	return hp > 0.0 and not _dying


func take_damage(amount: float, _source_position: Vector3, push_dir: Vector3 = Vector3.ZERO) -> bool:
	if not is_alive() or _dying:
		return false
	var final_amount := amount
	if is_boss and _state == "recover":
		final_amount *= 1.35
	hp = maxf(0.0, hp - final_amount)
	_flash_timer = 0.17
	_aggro = true
	_hit_stun = 0.18 if not is_boss else 0.08
	if push_dir.length() > 0.05:
		var knockback := 5.2 if not is_boss else 1.2
		velocity.x = push_dir.x * knockback
		velocity.z = push_dir.z * knockback
		if not is_boss:
			velocity.y = maxf(velocity.y, 3.2)
	update_visual_materials(1.0)
	_update_label()
	emit_signal("damaged", self, final_amount)
	if hp <= 0.0:
		_die()
	elif is_boss and not _enraged and hp / max_hp <= 0.5:
		_enraged = true
		move_speed *= 1.15
		_slam_cooldown = minf(_slam_cooldown, 1.5)
		emit_signal("enrage_triggered", self)
	return true


func _die() -> void:
	if _dying:
		return
	_dying = true
	active = false
	boss_engaged = false
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	emit_signal("died", self)
	# A quick, squashy vanish. Game/FX owns the celebratory particles.
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_visual, "scale", Vector3(1.35, 0.08, 1.35), 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(_visual, "position:y", _visual.position.y - 0.2, 0.38)
	tween.chain().tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	_time += delta
	_flash_timer = maxf(0.0, _flash_timer - delta)
	_hit_stun = maxf(0.0, _hit_stun - delta)
	update_visual_materials(clampf(_flash_timer / 0.17, 0.0, 1.0))
	if is_instance_valid(_label):
		# Keep distant foe labels from cluttering the skyline; names appear as
		# soon as Pip rolls up to say hello with a Roll Tackle.
		var label_player = game.player if game != null else null
		_label.visible = is_instance_valid(label_player) and _flat_distance_to(label_player.global_position) < 9.5
	if not is_alive():
		return
	var player = game.player if game != null else null
	if active and is_instance_valid(player) and player.hp > 0.0:
		if is_boss:
			_update_boss(delta, player)
		else:
			_update_regular(delta, player)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)
	if not is_on_floor():
		velocity.y -= 23.0 * delta
	elif velocity.y < 0.0:
		velocity.y = -0.5
	move_and_slide()
	_update_bobbing(delta)


func _flat_distance_to(other_position: Vector3) -> float:
	return Vector2(global_position.x - other_position.x, global_position.z - other_position.z).length()


func _update_regular(delta: float, player) -> void:
	var target_pos: Vector3 = player.global_position
	var flat_target := Vector3(target_pos.x, 0.05, target_pos.z)
	var to_player := flat_target - Vector3(global_position.x, 0.05, global_position.z)
	var dist := to_player.length()
	var home_dist := Vector2(global_position.x - home_position.x, global_position.z - home_position.z).length()
	if dist <= aggro_radius and home_dist <= leash_radius:
		_aggro = true
	elif dist > aggro_radius * 1.3 or home_dist > leash_radius * 1.25:
		_aggro = false
	if _hit_stun > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		return
	var destination := flat_target if _aggro else home_position
	var move_to := Vector3(destination.x - global_position.x, 0.0, destination.z - global_position.z)
	var distance_to_goal := move_to.length()
	var desired := Vector3.ZERO
	if _aggro and distance_to_goal > 1.0:
		desired = move_to.normalized() * move_speed
	elif not _aggro and home_dist > 0.7:
		desired = move_to.normalized() * move_speed * 0.7
	velocity.x = move_toward(velocity.x, desired.x, 15.0 * delta)
	velocity.z = move_toward(velocity.z, desired.z, 15.0 * delta)


func _update_boss(delta: float, player) -> void:
	var player_flat := Vector3(player.global_position.x, 0.05, player.global_position.z)
	var flat_to_player := player_flat - Vector3(global_position.x, 0.05, global_position.z)
	var dist := flat_to_player.length()
	var arena_dist := Vector2(player.global_position.x - arena_center.x, player.global_position.z - arena_center.z).length()
	var can_engage := arena_dist <= 9.8 and dist <= 13.5
	if can_engage and not boss_engaged:
		boss_engaged = true
		_aggro = true
		_has_awakened_once = true
		_slam_cooldown = 2.4
		emit_signal("boss_awakened", self)
	elif boss_engaged and (arena_dist > 14.8 or dist > 17.5):
		boss_engaged = false
		_aggro = false
		_state = "chase"
		_slam_cooldown = 2.2
		emit_signal("boss_disengaged", self)
	if not boss_engaged:
		_state = "chase"
		var to_home := Vector3(home_position.x - global_position.x, 0.0, home_position.z - global_position.z)
		if to_home.length() > 0.7:
			var back_dir := to_home.normalized()
			velocity.x = move_toward(velocity.x, back_dir.x * move_speed, 12.0 * delta)
			velocity.z = move_toward(velocity.z, back_dir.z * move_speed, 12.0 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		return

	match _state:
		"slam_windup":
			_slam_timer -= delta
			var to_target := Vector3(_slam_target.x - global_position.x, 0.0, _slam_target.z - global_position.z)
			var remaining := maxf(_slam_timer, 0.05)
			var step := to_target / remaining
			step = step.limit_length(16.0)
			velocity.x = step.x
			velocity.z = step.z
			if _slam_timer <= 0.0:
				global_position.x = _slam_target.x
				global_position.z = _slam_target.z
				velocity.x = 0.0
				velocity.z = 0.0
				_state = "recover"
				_recover_timer = 0.72 if _enraged else 0.95
				_slam_cooldown = randf_range(2.1, 2.7) if _enraged else randf_range(2.9, 3.6)
				emit_signal("sound_requested", "slam")
				if game != null and game.has_method("boss_slam"):
					game.boss_slam(self, Vector3(_slam_target.x, 0.05, _slam_target.z), _slam_radius, _slam_damage)
		"recover":
			_recover_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 26.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 26.0 * delta)
			if _recover_timer <= 0.0:
				_state = "chase"
		_:
			_slam_cooldown -= delta
			if _hit_stun > 0.0:
				velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)
				return
			if _slam_cooldown <= 0.0 and dist < 11.5:
				_begin_slam()
				return
			if dist > contact_radius + 0.9:
				var dir := flat_to_player.normalized()
				velocity.x = move_toward(velocity.x, dir.x * move_speed, 10.0 * delta)
				velocity.z = move_toward(velocity.z, dir.z * move_speed, 10.0 * delta)
			else:
				velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
				velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)


func _begin_slam() -> void:
	var player = game.player
	_state = "slam_windup"
	_slam_windup = 0.79 if _enraged else 0.9
	_slam_timer = _slam_windup
	var target: Vector3 = player.global_position
	var away := Vector2(target.x - arena_center.x, target.z - arena_center.z)
	if away.length() > 7.8:
		away = away.normalized() * 7.8
	_slam_target = Vector3(arena_center.x + away.x, 0.05, arena_center.z + away.y)
	_jump_peak = 1.9 if _enraged else 1.6
	if game != null:
		game.show_boss_telegraph(Vector3(_slam_target.x, 0.08, _slam_target.z), _slam_radius, _slam_windup)
	emit_signal("sound_requested", "telegraph")


func _update_bobbing(delta: float) -> void:
	if not is_instance_valid(_visual):
		return
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	var lift := 0.0
	if is_boss and _state == "slam_windup":
		var progress := clampf(1.0 - _slam_timer / maxf(_slam_windup, 0.01), 0.0, 1.0)
		lift = sin(progress * PI) * _jump_peak
		_visual.scale = Vector3(0.95, 1.07, 0.95).lerp(Vector3.ONE, absf(progress - 0.5) * 2.0)
	elif is_boss and _state == "recover":
		lift = 0.0
		var recovery := clampf(_recover_timer / 0.95, 0.0, 1.0)
		_visual.scale = Vector3(1.08, 0.86 + 0.14 * (1.0 - recovery), 1.08)
	else:
		var move_factor := clampf(horizontal_speed / maxf(move_speed, 0.1), 0.0, 1.0)
		var bob_speed := 6.2 if kind != "boss" else 3.4
		lift = absf(sin(_time * bob_speed + _phase)) * _bob_scale * (0.35 + move_factor)
		_visual.rotation.z = sin(_time * bob_speed * 0.5 + _phase) * 0.055 * (0.3 + move_factor)
		_visual.rotation.x = -move_factor * 0.05
		_visual.scale = _visual.scale.lerp(Vector3.ONE, 1.0 - exp(-10.0 * delta))
	_visual.position.y = lift
	if is_instance_valid(_orbit_root):
		_orbit_root.rotation.y += delta * (1.45 if _enraged else 0.75)
		_orbit_root.position.y = sin(_time * 2.0) * 0.12


func update_visual_materials(flash: float) -> void:
	if not is_instance_valid(_body_mat):
		return
	_body_mat.albedo_color = _base_color.lerp(Color("#fff5e5"), flash * 0.72)
	var base_emission := 0.12 if kind != "crystalback" else 0.1
	_body_mat.emission_energy_multiplier = base_emission + flash * 1.8
	if _enraged and is_instance_valid(_body_mat):
		_body_mat.albedo_color = _body_mat.albedo_color.lerp(Palette.CORAL, 0.22 + sin(_time * 4.0) * 0.06)


func take_contact_damage_amount() -> float:
	return contact_damage


func apply_boss_control_lock(_locked: bool) -> void:
	pass


func _solid_mat(color: Color, emission: float = 0.0, roughness: float = 0.7, metallic: float = 0.0, unshaded: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material


func _mi(parent: Node, mesh: Mesh, material: Material, pos: Vector3, scale: Vector3 = Vector3.ONE, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.scale = scale
	instance.rotation = rotation
	parent.add_child(instance)
	return instance


func _sphere_mesh(radius: float, segments: int = 16, rings: int = 8) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh


func _cone_mesh(top: float, bottom: float, height: float, segments: int = 12) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	return mesh


func _torus_mesh(inner: float, outer: float, rings: int = 30, ring_segments: int = 8) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = rings
	mesh.ring_segments = ring_segments
	return mesh


func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
