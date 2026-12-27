extends Node3D
## Builds the floating island of Auralune from scratch using Godot primitives.
## The palette is preloaded so the project also works before the editor has
## built its global script-class cache.

const Palette = preload("res://scripts/palette.gd")
## The whole world is code-made, which means there are no missing art assets to
## worry about—and you can change a colour or radius in one place and watch it
## ripple across the island.

var spawn_point := Vector3(3.0, 0.9, 7.2)
var arena_center := Vector3(0.0, 0.05, -26.2)
var boss_spawn := Vector3(0.0, 0.9, -29.0)
var npc_spots := {
	"luma": Vector3(3.7, 0.05, 4.0),
	"moss": Vector3(-20.3, 0.05, 8.1),
	"tinker": Vector3(20.1, 0.05, 8.0),
}
var enemy_specs: Array[Dictionary] = []
var pickup_specs: Array[Dictionary] = []
var brass_heart_spot := Vector3(26.2, 1.0, -2.35)
var gate_position := Vector3(0.0, 0.05, -12.2)
var meadow_center := Vector3(-21.0, 0.05, 2.0)
var quarry_center := Vector3(21.0, 0.05, 2.0)

var _materials: Dictionary = {}
var _meshes: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _paths: Array[Dictionary] = []
var _sun_pivot: Node3D
var _sun_core: MeshInstance3D
var _sun_core_material: StandardMaterial3D
var _sun_light: OmniLight3D
var _sun_level := 0.0
var _sun_orbiters: Array[MeshInstance3D] = []
var _gate_barrier: MeshInstance3D
var _gate_body: StaticBody3D
var _gate_barrier_material: ShaderMaterial
var _gate_open := false
var _clouds: Array[Node3D] = []
var _time := 0.0
var _animated_crystals: Array[Node3D] = []


func _ready() -> void:
	_rng.seed = 624813
	_build_environment()
	_build_island()
	_build_plaza()
	_build_paths()
	_build_meadow()
	_build_quarry()
	_build_arena()
	_build_outer_decor()
	_build_sky_garden()
	_build_ambient_life()
	_scatter_grass_and_flowers()
	_make_game_specs()
	set_sun_level(0.0, false)


func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(_sun_pivot):
		_sun_pivot.rotation.y += delta * 0.32
		_sun_pivot.position.y = 3.28 + sin(_time * 1.35) * 0.13
		if is_instance_valid(_sun_light):
			_sun_light.light_energy = (1.35 + _sun_level * 0.8) * (1.0 + sin(_time * 2.0) * 0.06)
	for i in _sun_orbiters.size():
		var shard: MeshInstance3D = _sun_orbiters[i]
		if is_instance_valid(shard):
			shard.position.y = sin(_time * 1.8 + i * 1.7) * 0.12
	if is_instance_valid(_gate_barrier) and not _gate_open:
		_gate_barrier_material.set_shader_parameter("strength", 0.85 + sin(_time * 2.2) * 0.15)
	for crystal in _animated_crystals:
		if is_instance_valid(crystal):
			crystal.rotation.y += delta * 0.18
	for cloud in _clouds:
		if is_instance_valid(cloud):
			cloud.position.x += delta * cloud.get_meta("drift", 0.2)
			if cloud.position.x > 56.0:
				cloud.position.x = -56.0


func set_sun_level(level: float, restored: bool = false) -> void:
	_sun_level = clampf(level, 0.0, 3.0)
	if not is_instance_valid(_sun_core_material):
		return
	var warmth := clampf(_sun_level / 3.0, 0.0, 1.0)
	_sun_core_material.albedo_color = Palette.LILAC.lerp(Palette.GOLD, 0.45 + warmth * 0.55)
	_sun_core_material.emission = Palette.LAVENDER.lerp(Palette.GOLD, 0.35 + warmth * 0.65)
	_sun_core_material.emission_energy_multiplier = 0.85 + warmth * 2.2 + (0.8 if restored else 0.0)
	if is_instance_valid(_sun_light):
		_sun_light.light_color = Palette.LAVENDER.lerp(Palette.GOLD, 0.25 + warmth * 0.75)
		_sun_light.light_energy = 0.9 + warmth * 1.6 + (0.7 if restored else 0.0)
		_sun_light.omni_range = 10.0 + warmth * 5.0 + (3.0 if restored else 0.0)


func set_gate_open(open: bool) -> void:
	_gate_open = open
	if is_instance_valid(_gate_barrier):
		_gate_barrier.visible = not open
	if is_instance_valid(_gate_body):
		_gate_body.set_deferred("collision_layer", 0 if open else 1)
		var shape := _gate_body.get_child(0) as CollisionShape3D
		if shape:
			shape.set_deferred("disabled", open)


func get_gate_position() -> Vector3:
	return gate_position + Vector3(0, 1.6, 0)


func get_sunstone_position() -> Vector3:
	return Vector3(0.0, 3.25, 0.0)


func get_arena_center() -> Vector3:
	return Vector3(arena_center.x, 0.05, arena_center.z)


func _build_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = load("res://shaders/sky.gdshader")
	sky_material.set_shader_parameter("top_color", Palette.SKY_TOP)
	sky_material.set_shader_parameter("mid_color", Palette.SKY_MID)
	sky_material.set_shader_parameter("horizon_color", Palette.SKY_HORIZON)
	sky_material.set_shader_parameter("bottom_color", Color("#322452"))
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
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
	var world_environment := WorldEnvironment.new()
	world_environment.name = "EveningSky"
	world_environment.environment = environment
	add_child(world_environment)

	var key_light := DirectionalLight3D.new()
	key_light.name = "WarmSunlight"
	key_light.rotation_degrees = Vector3(-46.0, -32.0, 0.0)
	key_light.light_color = Color("#ffe6c4")
	key_light.light_energy = 0.56
	key_light.shadow_enabled = true
	key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key_light.directional_shadow_max_distance = 68.0
	key_light.shadow_bias = 0.04
	key_light.shadow_normal_bias = 1.5
	key_light.shadow_blur = 1.2
	add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.name = "MoonFill"
	fill_light.rotation_degrees = Vector3(-28.0, 142.0, 0.0)
	fill_light.light_color = Color("#8c91ff")
	fill_light.light_energy = 0.1
	fill_light.shadow_enabled = false
	add_child(fill_light)


func _build_island() -> void:
	var island := Node3D.new()
	island.name = "Auralune"
	add_child(island)

	# The rolled-out green top. Its surface sits at y = 0.05.
	_cylinder(island, Vector3(0, -0.65, 0), 35.0, 34.1, 1.4, Palette.GROUND, 0.0, Vector3.ZERO, Vector3.ONE, true, 72)
	_torus(island, Vector3(0, 0.04, 0), 33.75, 34.55, Color("#72c0ad"), 0.0, Vector3.ZERO, Vector3(1.0, 0.34, 1.0), false, 64)
	# Earthy underside and dangling crystal roots.
	_cylinder(island, Vector3(0, -5.85, 0), 35.4, 29.5, 9.2, Palette.CLIFF, 0.0, Vector3.ZERO, Vector3.ONE, true, 56)
	_cylinder(island, Vector3(0, -12.5, 0), 29.5, 17.0, 7.0, Color("#3d3166"), 0.0, Vector3.ZERO, Vector3.ONE, true, 44)
	_cylinder(island, Vector3(0, -20.0, 0), 17.0, 0.8, 10.0, Color("#322857"), 0.0, Vector3.ZERO, Vector3.ONE, true, 36)

	var ground_body := StaticBody3D.new()
	ground_body.name = "GroundCollider"
	ground_body.collision_layer = 1
	ground_body.collision_mask = 0
	ground_body.position = Vector3(0, -1.95, 0)
	var ground_shape := CollisionShape3D.new()
	var cylinder_shape := CylinderShape3D.new()
	cylinder_shape.radius = 35.0
	cylinder_shape.height = 4.0
	ground_shape.shape = cylinder_shape
	ground_body.add_child(ground_shape)
	add_child(ground_body)

	# Chunky rim stones give the edge a hand-sculpted storybook silhouette.
	for i in 44:
		var angle := TAU * float(i) / 44.0 + _rng.randf_range(-0.035, 0.035)
		var radius := _rng.randf_range(34.0, 35.0)
		var pos := Vector3(cos(angle) * radius, 0.11, sin(angle) * radius)
		var color: Color = Palette.MOSS.lerp(Palette.CLIFF, _rng.randf_range(0.05, 0.55))
		_rock_cluster(island, pos, _rng.randf_range(0.6, 1.25), color)

	# Little floating crumbs beneath the island.
	for i in 13:
		var angle := _rng.randf_range(0.0, TAU)
		var radius := _rng.randf_range(13.0, 30.0)
		var height := _rng.randf_range(-17.0, -7.0)
		var pos := Vector3(cos(angle) * radius, height, sin(angle) * radius)
		var s := _rng.randf_range(0.5, 1.4)
		_ball(island, pos, 1.0, Palette.CLIFF.lerp(Palette.LAVENDER, 0.15), 0.0, Vector3(s * 1.5, s, s * 1.2), Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.3, 0.3)), true, 9, 5)
	for i in 8:
		var angle := 0.4 + float(i) * 0.8
		var pos := Vector3(cos(angle) * _rng.randf_range(22.0, 30.0), _rng.randf_range(-12.0, -9.0), sin(angle) * _rng.randf_range(22.0, 30.0))
		_crystal(island, pos, Palette.CYAN.lerp(Palette.LAVENDER, _rng.randf_range(0.0, 0.7)), _rng.randf_range(0.8, 1.6), true, true)


func _build_plaza() -> void:
	var plaza := Node3D.new()
	plaza.name = "SunstonePlaza"
	add_child(plaza)
	_cylinder(plaza, Vector3(0, -0.01, 0), 9.15, 9.15, 0.12, Palette.PLAZA, 0.0, Vector3.ZERO, Vector3.ONE, true, 64)
	_cylinder(plaza, Vector3(0, 0.055, 0), 6.3, 6.3, 0.035, Color("#ffead0"), 0.0, Vector3.ZERO, Vector3.ONE, false, 56)
	_torus(plaza, Vector3(0, 0.085, 0), 8.62, 8.93, Palette.GOLD, 0.0, Vector3.ZERO, Vector3(1.0, 0.32, 1.0), false, 56)
	_torus(plaza, Vector3(0, 0.078, 0), 6.32, 6.5, Color("#f2bf8e"), 0.0, Vector3.ZERO, Vector3(1.0, 0.24, 1.0), false, 48)

	# Alternating golden inlays make the plaza feel like a storybook compass.
	for i in 8:
		var angle := float(i) * TAU / 8.0
		var pos := Vector3(sin(angle) * 5.45, 0.087, cos(angle) * 5.45)
		_box(plaza, pos, Vector3(0.26, 0.025, 0.72), Palette.GOLD.lerp(Palette.CREAM, 0.45), 0.0, Vector3(0, angle, 0), false)
		var dot_pos := Vector3(sin(angle) * 7.35, 0.085, cos(angle) * 7.35)
		_cylinder(plaza, dot_pos, 0.3, 0.3, 0.025, Palette.ROSE.lerp(Palette.GOLD, 0.35), 0.0, Vector3.ZERO, Vector3(1, 1, 1), false, 20)

	# The old sun altar.
	_cylinder(plaza, Vector3(0, 0.15, 0), 2.1, 2.2, 0.26, Palette.LILAC, 0.0, Vector3.ZERO, Vector3.ONE, true, 36)
	_cylinder(plaza, Vector3(0, 0.42, 0), 1.65, 1.78, 0.32, Color("#f0d8f4"), 0.0, Vector3.ZERO, Vector3.ONE, true, 32)
	_cylinder(plaza, Vector3(0, 0.96, 0), 0.65, 0.9, 0.82, Color("#c9b2ed"), 0.0, Vector3.ZERO, Vector3.ONE, true, 24)
	_cylinder(plaza, Vector3(0, 1.55, 0), 1.18, 0.76, 0.35, Color("#ead2b2"), 0.0, Vector3.ZERO, Vector3.ONE, true, 32)
	_torus(plaza, Vector3(0, 1.75, 0), 1.03, 1.26, Palette.GOLD, 0.25, Vector3.ZERO, Vector3(1.0, 0.45, 1.0), true, 36)
	for i in 4:
		var angle := float(i) * TAU / 4.0 + TAU / 8.0
		var p := Vector3(cos(angle) * 1.42, 0.92, sin(angle) * 1.42)
		_crystal(plaza, p, Palette.GOLD_SOFT, 0.55, false, false)
	var pedestal_body := StaticBody3D.new()
	pedestal_body.collision_layer = 1
	pedestal_body.collision_mask = 0
	pedestal_body.position = Vector3(0, 0.95, 0)
	var pedestal_cs := CollisionShape3D.new()
	var pedestal_shape := CylinderShape3D.new()
	pedestal_shape.radius = 1.75
	pedestal_shape.height = 1.9
	pedestal_cs.shape = pedestal_shape
	pedestal_body.add_child(pedestal_cs)
	plaza.add_child(pedestal_body)

	_sun_pivot = Node3D.new()
	_sun_pivot.name = "Sunstone"
	_sun_pivot.position = Vector3(0, 3.28, 0)
	plaza.add_child(_sun_pivot)
	_sun_core_material = StandardMaterial3D.new()
	_sun_core_material.albedo_color = Palette.GOLD_SOFT
	_sun_core_material.roughness = 0.24
	_sun_core_material.metallic = 0.25
	_sun_core_material.emission_enabled = true
	_sun_core_material.emission = Palette.GOLD
	_sun_core_material.emission_energy_multiplier = 1.5
	_sun_core = _inst(_sun_pivot, _sphere_mesh(0.72, 8, 4), _sun_core_material, Vector3.ZERO, Vector3(1.0, 1.45, 1.0))
	_inst(_sun_pivot, _torus_mesh(1.0, 1.16, 40, 8), _mat(Palette.GOLD, 1.5, 0.25, 0.45), Vector3.ZERO, Vector3.ONE, Vector3(deg_to_rad(68), 0, 0), false)
	_inst(_sun_pivot, _torus_mesh(1.25, 1.32, 36, 8), _mat(Palette.CYAN, 1.3, 0.3, 0.35), Vector3.ZERO, Vector3.ONE, Vector3(deg_to_rad(18), 0, deg_to_rad(18)), false)
	for i in 8:
		var a := float(i) * TAU / 8.0
		var color: Color = [Palette.GOLD, Palette.CYAN, Palette.GOLD_SOFT, Palette.ROSE][i % 4]
		var shard := _inst(_sun_pivot, _sphere_mesh(0.15, 5, 2), _mat(color, 2.0, 0.3, 0.2), Vector3(cos(a) * 1.45, sin(a * 2.0) * 0.18, sin(a) * 1.45), Vector3(1.0, 2.0, 1.0), Vector3(0, a, deg_to_rad(30)), false)
		_sun_orbiters.append(shard)
	_sun_light = OmniLight3D.new()
	_sun_light.name = "SunstoneGlow"
	_sun_light.position = Vector3(0, 3.3, 0)
	_sun_light.light_color = Palette.GOLD
	_sun_light.light_energy = 1.6
	_sun_light.omni_range = 12.0
	_sun_light.omni_attenuation = 1.4
	_sun_light.shadow_enabled = false
	plaza.add_child(_sun_light)

	# Four warm lanterns frame the plaza without crowding the paths.
	for angle_deg in [42.0, 138.0, 222.0, 318.0]:
		var a := deg_to_rad(angle_deg)
		_lantern(plaza, Vector3(cos(a) * 7.65, 0.05, sin(a) * 7.65), Palette.GOLD)

	# Benches, planters and a friendly signpost.
	_bench(plaza, Vector3(-5.9, 0.05, -5.25), deg_to_rad(48))
	_bench(plaza, Vector3(5.7, 0.05, -5.4), deg_to_rad(-48))
	_bench(plaza, Vector3(6.9, 0.05, 2.2), deg_to_rad(-97))
	_planter(plaza, Vector3(-3.0, 0.05, 6.9), Palette.ROSE)
	_planter(plaza, Vector3(6.8, 0.05, -0.8), Palette.LAVENDER)
	_signpost(plaza, Vector3(-4.9, 0.05, 4.7), deg_to_rad(-18))

	# A tiny "you are here" daisy ring near the roll-in point.
	for i in 6:
		var a := float(i) * TAU / 6.0
		_flower(plaza, Vector3(cos(a) * 0.58, 0.09, 6.8 + sin(a) * 0.42), [Palette.ROSE, Palette.CREAM, Palette.LAVENDER][i % 3], 0.85)


func _build_paths() -> void:
	var group := Node3D.new()
	group.name = "StorybookPaths"
	add_child(group)
	_paths = [
		{"a": Vector2(-7.3, 0.8), "b": Vector2(-14.3, 1.55), "width": 3.15},
		{"a": Vector2(7.3, 0.8), "b": Vector2(14.3, 1.55), "width": 3.15},
		{"a": Vector2(0.0, -7.3), "b": Vector2(0.0, -17.3), "width": 3.3},
	]
	for path in _paths:
		var a: Vector2 = path["a"]
		var b: Vector2 = path["b"]
		var width: float = path["width"]
		var start := Vector3(a.x, 0.072, a.y)
		var finish := Vector3(b.x, 0.072, b.y)
		var mid := (start + finish) * 0.5
		var direction := finish - start
		var angle := atan2(direction.x, direction.z)
		_box(group, mid, Vector3(width, 0.045, direction.length() + 1.8), Palette.PATH, 0.0, Vector3(0, angle, 0), false)
		_box(group, mid + Vector3(0, 0.012, 0), Vector3(0.32, 0.026, direction.length() + 1.6), Color("#ffe9c8"), 0.0, Vector3(0, angle, 0), false)
		# A trail of little stepping-stone dots.
		var steps := int(direction.length() / 2.15)
		for i in range(1, steps):
			var p := start.lerp(finish, float(i) / float(steps)) + Vector3(0, 0.027, 0)
			_cylinder(group, p, 0.34, 0.34, 0.028, Palette.GOLD_SOFT.lerp(Palette.CREAM, 0.35), 0.0, Vector3.ZERO, Vector3(1.0, 1.0, 0.72), false, 18)
		# Edge pebbles.
		for i in 10:
			var t := (float(i) + 0.5) / 10.0
			var side := 1.0 if i % 2 == 0 else -1.0
			var perp := Vector3(-direction.z, 0, direction.x).normalized()
			var p := start.lerp(finish, t) + perp * side * (width * 0.5 + 0.15)
			p.y = 0.13
			_ball(group, p, _rng.randf_range(0.13, 0.23), Color("#d7c3ee"), 0.0, Vector3(1.2, 0.6, 1.0), Vector3(0, _rng.randf_range(0, TAU), 0), false, 8, 4)


func _build_meadow() -> void:
	var center := meadow_center
	var meadow := Node3D.new()
	meadow.name = "CloverGlade"
	add_child(meadow)
	_cylinder(meadow, center + Vector3(0, -0.005, 0), 9.3, 9.3, 0.1, Palette.MEADOW, 0.0, Vector3.ZERO, Vector3.ONE, false, 56)
	_cylinder(meadow, center + Vector3(0, 0.052, 0), 6.7, 6.7, 0.035, Color("#96d9a4"), 0.0, Vector3.ZERO, Vector3.ONE, false, 48)
	_torus(meadow, center + Vector3(0, 0.08, 0), 8.9, 9.18, Palette.MINT, 0.0, Vector3.ZERO, Vector3(1.0, 0.3, 1.0), false, 48)

	# A tiny lily pond on the far side of the glade.
	var pond_pos := center + Vector3(-5.2, 0.087, 5.6)
	_box(meadow, pond_pos, Vector3(3.8, 0.03, 2.4), Color("#62c8d8"), 0.0, Vector3(0, deg_to_rad(18), 0), false)
	_cylinder(meadow, pond_pos + Vector3(0, 0.025, 0), 1.8, 1.8, 0.028, Color("#76d9e2"), 0.0, Vector3.ZERO, Vector3(1.1, 1, 0.68), false, 28)
	for lily in [Vector3(-0.7, 0.076, -0.22), Vector3(0.75, 0.076, 0.22), Vector3(0.15, 0.076, -0.52)]:
		_cylinder(meadow, pond_pos + lily, 0.33, 0.33, 0.025, Palette.MINT, 0.0, Vector3.ZERO, Vector3(1.0, 1.0, 0.82), false, 12)
	_flower(meadow, pond_pos + Vector3(-0.38, 0.13, -0.22), Palette.ROSE, 1.05)
	_flower(meadow, pond_pos + Vector3(0.62, 0.13, 0.22), Palette.CREAM, 0.9)

	# Grand storybook trees sit mainly around the edge, leaving the middle to roll.
	var trees := [
		[Vector3(-8.0, 0, 0.7), 1.25, 0],
		[Vector3(-7.1, 0, -5.2), 1.05, 1],
		[Vector3(-1.6, 0, 8.1), 1.2, 0],
		[Vector3(6.7, 0, -5.7), 1.0, 2],
		[Vector3(6.9, 0, 6.6), 0.9, 1],
		[Vector3(-2.6, 0, -8.1), 1.15, 0],
	]
	for tree in trees:
		var local: Vector3 = tree[0]
		_story_tree(meadow, center + Vector3(local.x, 0.09, local.z), tree[1], tree[2])
	# A mossy log and a ring of glowing mushrooms.
	_cylinder(meadow, center + Vector3(3.1, 0.38, 6.45), 0.38, 0.43, 2.15, Color("#8d6d72"), 0.0, Vector3(deg_to_rad(84), deg_to_rad(18), 0), Vector3.ONE, true, 14)
	_ball(meadow, center + Vector3(4.1, 0.5, 6.62), 0.42, Palette.MINT, 0.12, Vector3(1.0, 0.3, 0.72), Vector3.ZERO, true, 12, 6)
	for shroom in [
		[Vector3(4.7, 0.06, -4.1), 1.9, Palette.CORAL],
		[Vector3(5.6, 0.06, -4.7), 1.05, Palette.ROSE],
		[Vector3(3.9, 0.06, -4.8), 0.8, Palette.GOLD],
		[Vector3(-6.1, 0.06, -0.4), 1.35, Palette.ROSE],
		[Vector3(-6.8, 0.06, 0.4), 0.8, Palette.GOLD],
		[Vector3(1.8, 0.06, 0.0), 1.15, Palette.CORAL],
	]:
		_mushroom(meadow, center + shroom[0], shroom[1], shroom[2])

	# Curly clover clusters: three round leaves each.
	for k in 9:
		var p := _random_point_in_disc(center, 2.0, 7.5)
		_clover_cluster(meadow, Vector3(p.x, 0.095, p.z), _rng.randf_range(0.55, 0.9))
	for k in 16:
		var p := _random_point_in_disc(center, 1.6, 7.7)
		_flower(meadow, Vector3(p.x, 0.11, p.z), [Palette.ROSE, Palette.CREAM, Palette.GOLD, Palette.LAVENDER][k % 4], _rng.randf_range(0.7, 1.2))

	_lantern(meadow, center + Vector3(2.15, 0.06, 8.45), Palette.MINT)
	_label(meadow, "CLOVER GLADE", center + Vector3(0.0, 2.85, 6.8), 42, 0.008, Palette.CREAM, 12)
	# Soft fireflies round out the glade at dusk.
	_fireflies(meadow, center + Vector3(0, 1.5, 1.5), Palette.GOLD, 24, 7.2, 6.0)


func _build_quarry() -> void:
	var center := quarry_center
	var quarry := Node3D.new()
	quarry.name = "PrismHollow"
	add_child(quarry)
	_cylinder(quarry, center + Vector3(0, -0.005, 0), 9.3, 9.3, 0.1, Palette.QUARRY, 0.0, Vector3.ZERO, Vector3.ONE, false, 56)
	_cylinder(quarry, center + Vector3(0, 0.052, 0), 6.6, 6.6, 0.035, Color("#9084d0"), 0.0, Vector3.ZERO, Vector3.ONE, false, 48)
	_torus(quarry, center + Vector3(0, 0.08, 0), 8.9, 9.17, Palette.CYAN, 0.0, Vector3.ZERO, Vector3(1.0, 0.3, 1.0), false, 48)

	# Crystal formations of different heights make the hollow feel like a geode.
	var crystals := [
		[Vector3(7.3, 0, -1.2), 3.1, Palette.CYAN, 1.25],
		[Vector3(8.0, 0, 4.1), 2.1, Palette.LAVENDER, 1.0],
		[Vector3(4.2, 0, 7.9), 2.5, Palette.CYAN, 1.1],
		[Vector3(-3.0, 0, 7.3), 1.8, Palette.ROSE, 0.95],
		[Vector3(-7.3, 0, 2.8), 2.4, Palette.LAVENDER, 1.1],
		[Vector3(-6.3, 0, -4.3), 2.8, Palette.CYAN, 1.2],
		[Vector3(0.5, 0, -7.8), 2.1, Palette.LAVENDER, 1.0],
		[Vector3(6.1, 0, -5.4), 1.55, Palette.CYAN, 0.95],
		[Vector3(8.6, 0, 0.4), 1.1, Palette.ROSE, 0.8],
	]
	for c in crystals:
		_crystal_cluster(quarry, center + Vector3(c[0].x, 0.09, c[0].z), c[2], c[1], c[3], 4)
	# The Brass Heart's pedestal: a ring of luminous, low crystals.
	var heart_spot := brass_heart_spot
	_cylinder(quarry, Vector3(heart_spot.x, 0.12, heart_spot.z), 1.12, 1.28, 0.2, Color("#6b5aa9"), 0.0, Vector3.ZERO, Vector3.ONE, false, 32)
	_torus(quarry, Vector3(heart_spot.x, 0.25, heart_spot.z), 1.0, 1.18, Palette.GOLD_SOFT, 0.65, Vector3.ZERO, Vector3(1.0, 0.35, 1.0), false, 36)
	for i in 5:
		var a := float(i) * TAU / 5.0 + 0.3
		_crystal(quarry, Vector3(heart_spot.x + cos(a) * 1.45, 0.09, heart_spot.z + sin(a) * 1.45), Palette.GOLD_SOFT if i % 2 == 0 else Palette.CYAN, 0.42, false, false)
	for k in 16:
		var p := _random_point_in_disc(center, 1.5, 7.8)
		_crystal(quarry, Vector3(p.x, 0.095, p.z), [Palette.CYAN, Palette.LAVENDER, Palette.ROSE][k % 3], _rng.randf_range(0.25, 0.55), false, false)
	for k in 4:
		var p := _random_point_in_disc(center, 2.2, 7.2)
		_rock_cluster(quarry, Vector3(p.x, 0.09, p.z), _rng.randf_range(0.55, 0.95), Color("#5a4b91"))

	_lantern(quarry, center + Vector3(-0.8, 0.06, 8.45), Palette.CYAN)
	_label(quarry, "PRISM HOLLOW", center + Vector3(0.0, 2.85, 6.55), 42, 0.008, Palette.CREAM, 12)
	_fireflies(quarry, center + Vector3(0, 1.6, 1.0), Palette.CYAN, 22, 7.2, 5.5)


func _build_arena() -> void:
	var center := arena_center
	var arena := Node3D.new()
	arena.name = "MoonlitCrown"
	add_child(arena)
	_cylinder(arena, center + Vector3(0, -0.005, 0), 9.45, 9.45, 0.1, Palette.ARENA, 0.0, Vector3.ZERO, Vector3.ONE, false, 64)
	_cylinder(arena, center + Vector3(0, 0.052, 0), 6.6, 6.6, 0.035, Color("#514186"), 0.0, Vector3.ZERO, Vector3.ONE, false, 56)
	_torus(arena, center + Vector3(0, 0.08, 0), 9.03, 9.34, Palette.GOLD, 0.25, Vector3.ZERO, Vector3(1.0, 0.3, 1.0), false, 56)
	_torus(arena, center + Vector3(0, 0.075, 0), 5.1, 5.3, Palette.LAVENDER, 0.45, Vector3.ZERO, Vector3(1.0, 0.25, 1.0), false, 48)
	_torus(arena, center + Vector3(0, 0.075, 0), 3.15, 3.36, Palette.ROSE, 0.35, Vector3.ZERO, Vector3(1.0, 0.25, 1.0), false, 44)
	# Moon-petal markings.
	for i in 8:
		var a := float(i) * TAU / 8.0
		var p := center + Vector3(cos(a) * 6.85, 0.09, sin(a) * 6.85)
		_crystal(arena, p, Palette.GOLD_SOFT.lerp(Palette.LAVENDER, 0.35), 0.62, false, false)
	for i in 4:
		var a := float(i) * TAU / 4.0 + TAU / 8.0
		var p := center + Vector3(cos(a) * 7.7, 0.06, sin(a) * 7.7)
		_broken_pillar(arena, p, float(i) * 0.35)
	# Drifting violet lights above the crown.
	_fireflies(arena, center + Vector3(0, 3.0, 0), Palette.LAVENDER, 30, 7.8, 6.5)
	# A grand crown gate.
	_build_gate(arena)


func _build_gate(parent: Node3D) -> void:
	var gate := Node3D.new()
	gate.name = "SunGate"
	gate.position = gate_position
	parent.add_child(gate)
	for side in [-1.0, 1.0]:
		var x: float = side * 2.65
		_cylinder(gate, Vector3(x, 0.35, 0), 0.62, 0.78, 0.7, Color("#b8a4de"), 0.0, Vector3.ZERO, Vector3.ONE, true, 16)
		_cylinder(gate, Vector3(x, 1.95, 0), 0.4, 0.5, 2.65, Color("#d5c5ef"), 0.0, Vector3.ZERO, Vector3.ONE, true, 16)
		_cylinder(gate, Vector3(x, 3.38, 0), 0.68, 0.47, 0.42, Color("#f3d8ba"), 0.0, Vector3.ZERO, Vector3.ONE, true, 16)
		_torus(gate, Vector3(x, 3.6, 0), 0.56, 0.72, Palette.GOLD, 0.45, Vector3(deg_to_rad(90), 0, 0), Vector3(1.0, 1.0, 0.46), true, 24)
		_cyrstal_light(gate, Vector3(x, 4.08, 0), Palette.GOLD, 0.42)
	_box(gate, Vector3(0, 3.67, 0), Vector3(5.8, 0.45, 0.6), Color("#e6ccef"), 0.0, Vector3.ZERO, true)
	for x in [-1.75, -0.9, 0.0, 0.9, 1.75]:
		_crystal(gate, Vector3(x, 3.9, 0.0), Palette.GOLD if absf(x) < 0.2 else Palette.LAVENDER, 0.32 if absf(x) < 0.2 else 0.24, false, false)
	var quad := QuadMesh.new()
	quad.size = Vector2(4.75, 3.15)
	_gate_barrier_material = ShaderMaterial.new()
	_gate_barrier_material.shader = load("res://shaders/barrier.gdshader")
	_gate_barrier = MeshInstance3D.new()
	_gate_barrier.name = "ShimmeringBarrier"
	_gate_barrier.mesh = quad
	_gate_barrier.material_override = _gate_barrier_material
	_gate_barrier.position = Vector3(0, 1.73, 0)
	_gate_barrier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gate.add_child(_gate_barrier)
	_gate_body = StaticBody3D.new()
	_gate_body.name = "GateCollider"
	_gate_body.collision_layer = 1
	_gate_body.collision_mask = 0
	_gate_body.position = Vector3(0, 1.78, 0)
	var gate_cs := CollisionShape3D.new()
	var gate_shape := BoxShape3D.new()
	gate_shape.size = Vector3(4.85, 3.2, 0.55)
	gate_cs.shape = gate_shape
	_gate_body.add_child(gate_cs)
	gate.add_child(_gate_body)
	_label(gate, "MOONLIT CROWN", Vector3(0, 4.55, 0.15), 40, 0.008, Palette.GOLD_SOFT, 12)


func _build_outer_decor() -> void:
	var decor := Node3D.new()
	decor.name = "IslandGarden"
	add_child(decor)
	# Hand-placed trees outside the districts give the horizon height variety.
	var trees := [
		[Vector3(-13.2, 0.05, 15.5), 1.15, 1],
		[Vector3(-10.2, 0.05, 23.2), 0.9, 0],
		[Vector3(12.4, 0.05, 16.0), 1.25, 0],
		[Vector3(19.8, 0.05, 13.3), 0.95, 2],
		[Vector3(0.6, 0.05, 27.4), 1.05, 1],
		[Vector3(-20.5, 0.05, 15.0), 1.0, 0],
		[Vector3(26.0, 0.05, 11.4), 1.0, 1],
		[Vector3(-27.0, 0.05, 10.2), 0.85, 0],
		[Vector3(-28.0, 0.05, -9.0), 1.0, 2],
		[Vector3(29.0, 0.05, -8.5), 0.9, 1],
		[Vector3(-8.5, 0.05, -18.0), 1.05, 0],
		[Vector3(9.2, 0.05, -17.2), 0.95, 1],
	]
	for tree in trees:
		_story_tree(decor, tree[0], tree[1], tree[2])

	var rock_spots := [
		Vector3(-8.0, 0.08, 13.5), Vector3(7.6, 0.08, 13.2), Vector3(-16.0, 0.08, -8.7),
		Vector3(16.3, 0.08, -8.5), Vector3(4.2, 0.07, 23.3), Vector3(-17.2, 0.07, 21.6),
		Vector3(24.0, 0.07, -8.0), Vector3(-29.1, 0.07, 2.6), Vector3(29.2, 0.07, -2.0),
		Vector3(5.8, 0.07, -17.9), Vector3(-6.1, 0.07, -18.1),
	]
	for p in rock_spots:
		_rock_cluster(decor, p, _rng.randf_range(0.55, 1.05), Palette.CLIFF.lerp(Palette.ROSE, 0.14))

	for shroom in [
		[Vector3(-9.6, 0.05, 8.0), 1.15, Palette.ROSE],
		[Vector3(9.7, 0.05, 7.8), 1.0, Palette.CORAL],
		[Vector3(-12.8, 0.05, 12.0), 1.4, Palette.ROSE],
		[Vector3(13.0, 0.05, 11.2), 0.85, Palette.GOLD],
		[Vector3(14.4, 0.05, -9.2), 1.2, Palette.LAVENDER],
		[Vector3(-14.2, 0.05, -9.1), 0.9, Palette.CORAL],
		[Vector3(2.6, 0.05, 24.7), 1.35, Palette.ROSE],
		[Vector3(-2.2, 0.05, 29.0), 0.9, Palette.CORAL],
		[Vector3(-22.0, 0.05, 20.0), 1.0, Palette.GOLD],
	]:
		_mushroom(decor, shroom[0], shroom[1], shroom[2])

	# Gate lanterns and directional signposts.
	_lantern(decor, Vector3(-3.9, 0.05, -10.2), Palette.GOLD)
	_lantern(decor, Vector3(3.9, 0.05, -10.2), Palette.GOLD)
	var west_sign := _signpost(decor, Vector3(-10.6, 0.05, -1.6), deg_to_rad(-25))
	_sign_label(west_sign, "CLOVER GLADE", "←", Palette.MINT)
	var east_sign := _signpost(decor, Vector3(10.6, 0.05, -1.6), deg_to_rad(25))
	_sign_label(east_sign, "PRISM HOLLOW", "→", Palette.CYAN)

	# A flower ring on the peaceful south meadow.
	for i in 26:
		var a := float(i) * TAU / 26.0
		var radius := 3.2 + sin(float(i) * 3.0) * 0.5
		_flower(decor, Vector3(cos(a) * radius, 0.11, 21.0 + sin(a) * radius), [Palette.ROSE, Palette.CREAM, Palette.LAVENDER, Palette.GOLD][i % 4], _rng.randf_range(0.7, 1.2))


func _build_sky_garden() -> void:
	var sky_garden := Node3D.new()
	sky_garden.name = "DistantDaydreams"
	add_child(sky_garden)
	# Floating islands far away, softened by the evening haze.
	var islands := [
		[Vector3(-37, -7.0, -42), 0.95, Palette.MEADOW, Palette.ROSE],
		[Vector3(38, -4.0, -36), 0.8, Color("#8173c7"), Palette.CYAN],
		[Vector3(22, -11.0, -56), 0.72, Color("#70bca7"), Palette.GOLD],
		[Vector3(-27, -12.0, 36), 0.62, Color("#9d75b8"), Palette.CREAM],
	]
	for item in islands:
		var pos: Vector3 = item[0]
		var s: float = item[1]
		var group := Node3D.new()
		group.position = pos
		sky_garden.add_child(group)
		_cylinder(group, Vector3(0, -0.35 * s, 0), 7.5 * s, 7.1 * s, 0.5 * s, item[2], 0.0, Vector3.ZERO, Vector3.ONE, false, 32)
		_cylinder(group, Vector3(0, -2.8 * s, 0), 7.1 * s, 4.5 * s, 4.5 * s, Palette.CLIFF, 0.0, Vector3.ZERO, Vector3.ONE, false, 28)
		_cylinder(group, Vector3(0, -7.5 * s, 0), 4.5 * s, 0.3 * s, 5.2 * s, Color("#372b61"), 0.0, Vector3.ZERO, Vector3.ONE, false, 24)
		_story_tree(group, Vector3(-2.2 * s, 0, 0.4 * s), 1.1 * s, 0, false)
		_story_tree(group, Vector3(2.0 * s, 0, 1.0 * s), 0.8 * s, 1, false)
		for c in 3:
			_crystal(group, Vector3((1.8 - c * 1.5) * s, 0.0, (-1.5 + c * 0.4) * s), item[3], (0.8 + c * 0.2) * s, false, false)

	# Fluffy cloud puffs drifting across the sky.
	var cloud_positions := [
		Vector3(-23, 12.0, -28), Vector3(18, 15.5, -32), Vector3(31, 10.5, 4),
		Vector3(-30, 14.0, 10), Vector3(2, 19.0, -49), Vector3(-6, 13.0, 32),
	]
	for i in cloud_positions.size():
		var cloud := Node3D.new()
		cloud.position = cloud_positions[i]
		cloud.set_meta("drift", 0.16 + float(i % 3) * 0.08)
		sky_garden.add_child(cloud)
		var cloud_mat := _mat(Color("#fff2e5"), 0.35, 1.0, 0.0, true, 0.84)
		var s := 0.8 + float(i % 3) * 0.25
		for puff in [
			[Vector3(0, 0, 0), 2.3], [Vector3(-2.3, -0.35, 0.3), 1.65], [Vector3(2.2, -0.25, -0.2), 1.8],
			[Vector3(0.6, 0.75, 0), 1.45], [Vector3(-1.0, 0.5, -0.4), 1.25],
		]:
			var bp: Vector3 = puff[0]
			var br: float = puff[1]
			_inst(cloud, _sphere_mesh(1.0, 12, 6), cloud_mat, bp * s, Vector3(br * s, br * 0.55 * s, br * 0.68 * s), Vector3.ZERO, false)
		_clouds.append(cloud)


func _build_ambient_life() -> void:
	# Floating petals and golden dust across the whole island.
	var petals := _make_particle_system(76, 12.5, 6.0, 36.0, Vector3(0.55, 1.05, 0.0), Palette.ROSE, 30.0)
	petals.name = "DriftingPetals"
	petals.position = Vector3(0, 8.0, 0)
	petals.direction = Vector3.DOWN
	petals.spread = 32.0
	petals.gravity = Vector3(0.22, -0.18, 0.08)
	petals.initial_velocity_min = 0.25
	petals.initial_velocity_max = 0.75
	petals.angular_velocity_min = 20.0
	petals.angular_velocity_max = 80.0
	add_child(petals)

	# A ring of little golden stars slowly orbiting the Sunstone.
	for i in 5:
		var a := float(i) * TAU / 5.0
		var spark := _inst(self, _sphere_mesh(0.1, 6, 3), _mat(Palette.GOLD_SOFT, 2.6, 0.3, 0.1), Vector3(cos(a) * 2.6, 2.15 + sin(a * 2.0) * 0.25, sin(a) * 2.6), Vector3(1.0, 1.8, 1.0), Vector3.ZERO, false)
		_animated_crystals.append(spark)


func _scatter_grass_and_flowers() -> void:
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = Color.WHITE
	grass_mat.vertex_color_use_as_albedo = true
	grass_mat.roughness = 1.0
	grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	grass_mat.emission_enabled = true
	grass_mat.emission = Color("#1d514a")
	grass_mat.emission_energy_multiplier = 0.18
	var grass_mesh := _cyl_mesh(0.0, 0.075, 0.55, 4)
	var grass_points := _scatter_points(560, 9.5, 33.8, 0.8)
	var grass_mm := MultiMesh.new()
	grass_mm.transform_format = MultiMesh.TRANSFORM_3D
	grass_mm.use_colors = true
	grass_mm.mesh = grass_mesh
	grass_mm.instance_count = grass_points.size()
	for i in grass_points.size():
		var p: Vector3 = grass_points[i]
		var s := _rng.randf_range(0.55, 1.4)
		var basis := Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(s * _rng.randf_range(0.8, 1.25), s, s * _rng.randf_range(0.8, 1.25)))
		grass_mm.set_instance_transform(i, Transform3D(basis, Vector3(p.x, 0.05 + 0.25 * s, p.z)))
		grass_mm.set_instance_color(i, [Color("#60bb96"), Color("#77cfa0"), Color("#4ca892"), Color("#93d9a2"), Color("#6cc49d")][i % 5])
	var grass_inst := MultiMeshInstance3D.new()
	grass_inst.name = "GrassyWhispers"
	grass_inst.multimesh = grass_mm
	grass_inst.material_override = grass_mat
	grass_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grass_inst)

	var flower_mat := StandardMaterial3D.new()
	flower_mat.albedo_color = Color.WHITE
	flower_mat.vertex_color_use_as_albedo = true
	flower_mat.roughness = 0.8
	flower_mat.emission_enabled = true
	flower_mat.emission = Color("#8b5e8f")
	flower_mat.emission_energy_multiplier = 0.25
	var flower_mesh := _sphere_mesh(0.09, 7, 4)
	var flower_points := _scatter_points(165, 9.5, 33.5, 0.6)
	var flower_mm := MultiMesh.new()
	flower_mm.transform_format = MultiMesh.TRANSFORM_3D
	flower_mm.use_colors = true
	flower_mm.mesh = flower_mesh
	flower_mm.instance_count = flower_points.size()
	for i in flower_points.size():
		var p: Vector3 = flower_points[i]
		var s := _rng.randf_range(0.7, 1.35)
		flower_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * 0.85, s)), Vector3(p.x, 0.22 + s * 0.06, p.z)))
		flower_mm.set_instance_color(i, [Palette.ROSE, Palette.CREAM, Palette.LAVENDER, Palette.GOLD_SOFT, Palette.CYAN][i % 5])
	var flower_inst := MultiMeshInstance3D.new()
	flower_inst.name = "FlowerGlimmers"
	flower_inst.multimesh = flower_mm
	flower_inst.material_override = flower_mat
	flower_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flower_inst)


func _scatter_points(count: int, inner: float, outer: float, path_margin: float) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var attempts := 0
	while result.size() < count and attempts < count * 12:
		attempts += 1
		var angle := _rng.randf_range(0.0, TAU)
		var radius := sqrt(_rng.randf_range(inner * inner, outer * outer))
		var p := Vector3(cos(angle) * radius, 0.05, sin(angle) * radius)
		if Vector2(p.x, p.z).distance_to(Vector2(quarry_center.x, quarry_center.z)) < 9.6:
			continue
		if Vector2(p.x, p.z).distance_to(Vector2(arena_center.x, arena_center.z)) < 9.8:
			continue
		if Vector2(p.x, p.z).distance_to(Vector2(0.0, 0.0)) < 9.6:
			continue
		if _is_near_path(p, path_margin):
			continue
		if p.distance_to(Vector3(heart_spot_dummy().x, 0.05, heart_spot_dummy().z)) < 2.0:
			continue
		result.append(p)
	return result


func heart_spot_dummy() -> Vector3:
	return brass_heart_spot


func _is_near_path(p: Vector3, margin: float) -> bool:
	var q := Vector2(p.x, p.z)
	for path in _paths:
		var a: Vector2 = path["a"]
		var b: Vector2 = path["b"]
		var width: float = path["width"]
		if _distance_to_segment_2d(q, a, b) < width * 0.5 + margin:
			return true
	return false


func _distance_to_segment_2d(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _make_game_specs() -> void:
	enemy_specs = [
		{"id": "grumble_0", "kind": "grumble", "pos": Vector3(-24.7, 0.9, 1.4)},
		{"id": "grumble_1", "kind": "grumble", "pos": Vector3(-17.3, 0.9, -2.7)},
		{"id": "grumble_2", "kind": "grumble", "pos": Vector3(-23.4, 0.9, 6.3)},
		{"id": "grumble_3", "kind": "grumble", "pos": Vector3(-17.6, 0.9, 5.5)},
		{"id": "grumble_4", "kind": "grumble", "pos": Vector3(-9.3, 0.9, -9.8)},
		{"id": "grumble_5", "kind": "grumble", "pos": Vector3(-13.6, 0.9, 11.2)},
		{"id": "crystal_0", "kind": "crystalback", "pos": Vector3(24.8, 0.9, -0.5)},
		{"id": "crystal_1", "kind": "crystalback", "pos": Vector3(17.9, 0.9, -1.3)},
		{"id": "crystal_2", "kind": "crystalback", "pos": Vector3(24.0, 0.9, -4.2)},
		{"id": "crystal_3", "kind": "crystalback", "pos": Vector3(19.0, 0.9, 5.2)},
		{"id": "crystal_4", "kind": "crystalback", "pos": Vector3(25.0, 0.9, 5.0)},
		{"id": "crystal_5", "kind": "crystalback", "pos": Vector3(11.8, 0.9, -8.2)},
		{"id": "wilted_king", "kind": "boss", "pos": boss_spawn},
	]
	var stars := [
		Vector3(0.9, 0.98, 7.9), Vector3(-5.0, 0.98, -2.2), Vector3(5.6, 0.98, -4.4),
		Vector3(-1.6, 0.98, -5.3), Vector3(2.5, 0.98, -10.0), Vector3(-2.9, 0.98, -9.7),
		Vector3(-11.1, 0.98, 1.2), Vector3(-13.1, 0.98, 2.4), Vector3(-9.7, 0.98, -2.0),
		Vector3(11.0, 0.98, 1.2), Vector3(13.2, 0.98, 2.4), Vector3(10.1, 0.98, -2.1),
		Vector3(-27.2, 0.98, 0.1), Vector3(-25.4, 0.98, -2.3), Vector3(-17.8, 0.98, -3.7),
		Vector3(-16.6, 0.98, 3.2), Vector3(-23.8, 0.98, 9.0), Vector3(-27.0, 0.98, 7.4),
		Vector3(-18.3, 0.98, 8.2), Vector3(-28.4, 0.98, 3.0),
		Vector3(17.0, 0.98, -0.1), Vector3(22.8, 0.98, 0.1), Vector3(27.8, 0.98, 4.2),
		Vector3(23.6, 0.98, 6.8), Vector3(18.6, 0.98, 6.8), Vector3(26.4, 0.98, -4.7),
		Vector3(15.8, 0.98, 4.8), Vector3(19.4, 0.98, -3.6),
		Vector3(-5.1, 0.98, -24.9), Vector3(5.2, 0.98, -24.1), Vector3(-1.5, 0.98, -19.1),
		Vector3(-3.5, 0.98, -31.4), Vector3(4.2, 0.98, -31.1),
		Vector3(-11.2, 0.98, 10.8), Vector3(12.0, 0.98, 11.2), Vector3(-7.4, 0.98, 18.0),
		Vector3(7.8, 0.98, 18.3), Vector3(0.2, 0.98, 24.8), Vector3(-17.4, 0.98, 16.0),
		Vector3(17.7, 0.98, 15.8),
	]
	pickup_specs = []
	for i in stars.size():
		pickup_specs.append({"id": "star_%02d" % i, "kind": "stardust", "pos": stars[i], "value": 3})
	for item in [
		["dewbloom_0", Vector3(-26.35, 0.98, 5.05)],
		["dewbloom_1", Vector3(-19.45, 0.98, -2.7)],
		["dewbloom_2", Vector3(-16.05, 0.98, 5.25)],
	]:
		pickup_specs.append({"id": item[0], "kind": "dewbloom", "pos": item[1], "value": 1})
	pickup_specs.append({"id": "brass_heart", "kind": "brass_heart", "pos": brass_heart_spot, "value": 1})


# ---------------------------------------------------------------------------
# Primitive builders
# ---------------------------------------------------------------------------

func _mat(color: Color, emission: float = 0.0, roughness: float = 0.85, metallic: float = 0.0, unshaded: bool = false, alpha: float = 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%.2f|%s|%.2f" % [color.to_html(), emission, roughness, metallic, str(unshaded), alpha]
	if _materials.has(key):
		return _materials[key] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.roughness = roughness
	material.metallic = metallic
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
	if unshaded:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha < 0.999:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = material
	return material


func _sphere_mesh(radius: float, segments: int = 16, rings: int = 8) -> SphereMesh:
	var key := "sphere|%.3f|%d|%d" % [radius, segments, rings]
	if _meshes.has(key):
		return _meshes[key] as SphereMesh
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	_meshes[key] = mesh
	return mesh


func _cyl_mesh(top_radius: float, bottom_radius: float, height: float, segments: int = 20) -> CylinderMesh:
	var key := "cyl|%.3f|%.3f|%.3f|%d" % [top_radius, bottom_radius, height, segments]
	if _meshes.has(key):
		return _meshes[key] as CylinderMesh
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	_meshes[key] = mesh
	return mesh


func _torus_mesh(inner_radius: float, outer_radius: float, rings: int = 36, ring_segments: int = 10) -> TorusMesh:
	var key := "torus|%.3f|%.3f|%d|%d" % [inner_radius, outer_radius, rings, ring_segments]
	if _meshes.has(key):
		return _meshes[key] as TorusMesh
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_radius
	mesh.outer_radius = outer_radius
	mesh.rings = rings
	mesh.ring_segments = ring_segments
	_meshes[key] = mesh
	return mesh


func _box_mesh(size: Vector3) -> BoxMesh:
	var key := "box|%.3f|%.3f|%.3f" % [size.x, size.y, size.z]
	if _meshes.has(key):
		return _meshes[key] as BoxMesh
	var mesh := BoxMesh.new()
	mesh.size = size
	_meshes[key] = mesh
	return mesh


func _inst(parent: Node, mesh: Mesh, material: Material, pos: Vector3, scale: Vector3 = Vector3.ONE, rotation: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	instance.scale = scale
	instance.rotation = rotation
	if not cast_shadow:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _ball(parent: Node, pos: Vector3, radius: float, color: Color, emission: float = 0.0, scale: Vector3 = Vector3.ONE, rotation: Vector3 = Vector3.ZERO, cast_shadow: bool = true, segments: int = 16, rings: int = 8) -> MeshInstance3D:
	return _inst(parent, _sphere_mesh(radius, segments, rings), _mat(color, emission), pos, scale, rotation, cast_shadow)


func _cylinder(parent: Node, pos: Vector3, top_radius: float, bottom_radius: float, height: float, color: Color, emission: float = 0.0, rotation: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE, cast_shadow: bool = true, segments: int = 20) -> MeshInstance3D:
	return _inst(parent, _cyl_mesh(top_radius, bottom_radius, height, segments), _mat(color, emission), pos, scale, rotation, cast_shadow)


func _torus(parent: Node, pos: Vector3, inner_radius: float, outer_radius: float, color: Color, emission: float = 0.0, rotation: Vector3 = Vector3.ZERO, scale: Vector3 = Vector3.ONE, cast_shadow: bool = false, rings: int = 36) -> MeshInstance3D:
	return _inst(parent, _torus_mesh(inner_radius, outer_radius, rings, 10), _mat(color, emission, 0.7, 0.08), pos, scale, rotation, cast_shadow)


func _box(parent: Node, pos: Vector3, size: Vector3, color: Color, emission: float = 0.0, rotation: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> MeshInstance3D:
	return _inst(parent, _box_mesh(size), _mat(color, emission), pos, Vector3.ONE, rotation, cast_shadow)


func _label(parent: Node, text: String, pos: Vector3, font_size: int = 42, pixel_size: float = 0.008, color: Color = Palette.CREAM, outline: int = 10) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.position = pos
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.modulate = color
	label.outline_modulate = Palette.DEEP
	label.outline_size = outline
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.shaded = false
	label.double_sided = true
	label.no_depth_test = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.render_priority = 2
	parent.add_child(label)
	return label


func _label_fixed(parent: Node, text: String, pos: Vector3, font_size: int = 48, pixel_size: float = 0.008, color: Color = Palette.CREAM, rot_y: float = 0.0) -> Label3D:
	var label := _label(parent, text, pos, font_size, pixel_size, color, 12)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.rotation.y = rot_y
	return label


func _rock_cluster(parent: Node, pos: Vector3, size: float, color: Color) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var mat := _mat(color, 0.0, 0.97)
	for i in 3:
		var a := float(i) * 2.1 + _rng.randf_range(-0.4, 0.4)
		var r := _rng.randf_range(0.5, 0.85) * size
		var off := Vector3(cos(a) * 0.45 * size, r * 0.42, sin(a) * 0.4 * size)
		_inst(root, _sphere_mesh(1.0, 9, 5), mat, off, Vector3(r * _rng.randf_range(0.8, 1.25), r * _rng.randf_range(0.55, 0.9), r * _rng.randf_range(0.8, 1.25)), Vector3(0, _rng.randf_range(0, TAU), _rng.randf_range(-0.3, 0.3)), true)
	if _rng.randf() > 0.4:
		var moss_mat := _mat(Palette.MOSS.lerp(Palette.MINT, _rng.randf_range(0.1, 0.55)), 0.0, 1.0)
		_inst(root, _sphere_mesh(1.0, 10, 4), moss_mat, Vector3(-0.2 * size, size * 0.65, 0.05 * size), Vector3(size * 0.55, size * 0.14, size * 0.44), Vector3.ZERO, false)
	return root


func _story_tree(parent: Node, pos: Vector3, scale_factor: float = 1.0, foliage_variant: int = 0, cast_shadow: bool = true, with_collider: bool = true) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * scale_factor
	parent.add_child(root)
	var trunk_color := Color("#8e5d67") if foliage_variant != 1 else Color("#7c5a72")
	_cylinder(root, Vector3(0, 1.05, 0), 0.42, 0.58, 2.1, trunk_color, 0.0, Vector3.ZERO, Vector3.ONE, cast_shadow, 12)
	_cylinder(root, Vector3(0.45, 1.55, 0.05), 0.15, 0.25, 1.25, trunk_color, 0.0, Vector3(0, 0, deg_to_rad(-35)), Vector3.ONE, cast_shadow, 9)
	_cylinder(root, Vector3(-0.38, 1.8, -0.05), 0.13, 0.22, 1.25, trunk_color, 0.0, Vector3(0, 0, deg_to_rad(34)), Vector3.ONE, cast_shadow, 9)
	var palette: Array[Color] = [Color("#ff9db6"), Color("#f7b2cf"), Color("#c8a6f4")]
	if foliage_variant == 1:
		palette = [Color("#e8a7cd"), Color("#d39be0"), Color("#ffc3d8")]
	elif foliage_variant == 2:
		palette = [Color("#7fcfb3"), Color("#65bca7"), Color("#a2e0c0")]
	var clusters := [
		[Vector3(0, 3.15, 0), 1.55],
		[Vector3(-1.15, 2.8, 0.15), 1.05],
		[Vector3(1.15, 2.9, -0.1), 1.1],
		[Vector3(0.45, 3.7, 0.2), 0.95],
		[Vector3(-0.55, 3.62, -0.1), 0.9],
	]
	for i in clusters.size():
		var c: Array = clusters[i]
		var cpos: Vector3 = c[0]
		var cr: float = c[1]
		_inst(root, _sphere_mesh(1.0, 12, 6), _mat(palette[i % palette.size()], 0.08, 0.95), cpos, Vector3(cr, cr * 0.82, cr), Vector3(0, float(i) * 0.8, 0), cast_shadow)
	# A few twinkling blossoms.
	for i in 4:
		var a := float(i) * 2.3 + _rng.randf_range(0.0, 0.7)
		_ball(root, Vector3(cos(a) * 1.3, 3.15 + sin(a * 1.7) * 0.55, sin(a) * 1.25), 0.13, Palette.GOLD_SOFT, 1.0, Vector3.ONE, Vector3.ZERO, false, 7, 4)
	if with_collider:
		var body := StaticBody3D.new()
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(0, 1.0, 0)
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.56
		shape.height = 2.0
		cs.shape = shape
		body.add_child(cs)
		root.add_child(body)
	return root


func _crystal(parent: Node, pos: Vector3, color: Color, height: float = 1.0, tilt: bool = false, animated: bool = false, emission: float = 1.05) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	if tilt:
		root.rotation.z = _rng.randf_range(-0.35, 0.35)
		root.rotation.x = _rng.randf_range(-0.25, 0.25)
	var h := height
	_inst(root, _cyl_mesh(0.0, h * 0.23, h, 6), _mat(color, emission, 0.25, 0.1), Vector3(0, h * 0.45, 0), Vector3.ONE, Vector3(0, _rng.randf_range(0, TAU), 0), false)
	_inst(root, _cyl_mesh(0.0, h * 0.23, h * 0.34, 6), _mat(color.darkened(0.18), emission * 0.55, 0.3, 0.1), Vector3(0, -h * 0.14, 0), Vector3.ONE, Vector3(deg_to_rad(180), 0, 0), false)
	if animated:
		_animated_crystals.append(root)
	return root


func _crystal_cluster(parent: Node, pos: Vector3, color: Color, height: float, width_scale: float = 1.0, count: int = 4) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	_rock_cluster(root, Vector3.ZERO, 0.9 * width_scale, Palette.CLIFF.lerp(color, 0.2))
	for i in count:
		var a := float(i) * TAU / float(count) + _rng.randf_range(-0.3, 0.3)
		var dist := 0.0 if i == 0 else _rng.randf_range(0.35, 0.8) * width_scale
		var h := height * (1.0 if i == 0 else _rng.randf_range(0.4, 0.78))
		var c := _crystal(root, Vector3(cos(a) * dist, 0.05, sin(a) * dist), color.lerp(Palette.LAVENDER if i % 2 == 0 else Palette.CYAN, 0.2), h, i != 0, false, 0.95)
		c.rotation.z += cos(a) * 0.22
		c.rotation.x += sin(a) * 0.22
	_ball(root, Vector3(0, 0.1, 0), 0.45 * width_scale, color, 0.5, Vector3(1.2, 0.25, 1.1), Vector3.ZERO, false, 10, 5)
	return root


func _cyrstal_light(parent: Node, pos: Vector3, color: Color, radius: float) -> void:
	# A glowing lamp gem (name kept short and sweet).
	_crystal(parent, pos + Vector3(0, -radius * 0.45, 0), color, radius * 2.2, false, false, 2.4)
	_torus(parent, pos + Vector3(0, -radius * 0.9, 0), radius * 0.55, radius * 0.8, color, 1.6, Vector3(deg_to_rad(90), 0, 0), Vector3.ONE, false, 20)


func _lantern(parent: Node, pos: Vector3, color: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	_cylinder(root, Vector3(0, 0.13, 0), 0.26, 0.34, 0.26, Color("#68568c"), 0.0, Vector3.ZERO, Vector3.ONE, true, 12)
	_cylinder(root, Vector3(0, 1.35, 0), 0.07, 0.11, 2.45, Color("#5c4b7c"), 0.0, Vector3.ZERO, Vector3.ONE, true, 10)
	_torus(root, Vector3(0, 2.58, 0), 0.22, 0.34, Palette.GOLD, 0.35, Vector3(deg_to_rad(90), 0, 0), Vector3.ONE, false, 20)
	_ball(root, Vector3(0, 2.58, 0), 0.22, color, 2.5, Vector3(1.0, 1.22, 1.0), Vector3.ZERO, false, 10, 6)
	_cylinder(root, Vector3(0, 2.93, 0), 0.04, 0.34, 0.25, Color("#6b578f"), 0.0, Vector3.ZERO, Vector3.ONE, true, 12)
	_ball(root, Vector3(0, 3.08, 0), 0.08, Palette.GOLD_SOFT, 1.4, Vector3.ONE, Vector3.ZERO, false, 6, 4)


func _mushroom(parent: Node, pos: Vector3, scale_factor: float, cap_color: Color) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * scale_factor
	parent.add_child(root)
	_cylinder(root, Vector3(0, 0.54, 0), 0.26, 0.38, 1.08, Color("#fff0d4"), 0.08, Vector3.ZERO, Vector3.ONE, true, 12)
	_inst(root, _sphere_mesh(0.82, 16, 8), _mat(cap_color, 0.18, 0.88), Vector3(0, 1.18, 0), Vector3(1.0, 0.62, 1.0), Vector3.ZERO, true)
	_ball(root, Vector3(0, 0.96, 0.0), 0.72, Color("#ffd9c7"), 0.35, Vector3(1.0, 0.14, 1.0), Vector3.ZERO, false, 16, 6)
	for spot in [Vector3(-0.3, 1.47, 0.25), Vector3(0.28, 1.5, -0.06), Vector3(0.0, 1.42, 0.5), Vector3(0.48, 1.31, 0.26), Vector3(-0.42, 1.33, -0.3)]:
		_ball(root, spot, 0.115, Palette.CREAM, 0.25, Vector3(1.0, 0.35, 1.0), Vector3.ZERO, false, 8, 4)
	return root


func _flower(parent: Node, pos: Vector3, color: Color, scale_factor: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * scale_factor
	parent.add_child(root)
	_cylinder(root, Vector3(0, 0.20, 0), 0.018, 0.028, 0.4, Palette.MOSS, 0.0, Vector3.ZERO, Vector3.ONE, false, 6)
	for i in 5:
		var a := float(i) * TAU / 5.0
		_ball(root, Vector3(cos(a) * 0.12, 0.43 + sin(a) * 0.04, sin(a) * 0.12), 0.105, color, 0.25, Vector3(1.15, 0.52, 0.88), Vector3(0, -a, 0), false, 8, 4)
	_ball(root, Vector3(0, 0.46, 0), 0.09, Palette.GOLD_SOFT, 0.6, Vector3(1.0, 0.8, 1.0), Vector3.ZERO, false, 8, 4)
	return root


func _clover_cluster(parent: Node, pos: Vector3, scale_factor: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * scale_factor
	parent.add_child(root)
	for i in 3:
		var a := float(i) * TAU / 3.0 + 0.35
		_ball(root, Vector3(cos(a) * 0.22, 0.07, sin(a) * 0.22), 0.24, Palette.MINT.darkened(0.08), 0.04, Vector3(1.0, 0.16, 0.78), Vector3(0, a, 0), false, 10, 4)
	_cylinder(root, Vector3(0, 0.05, 0.22), 0.025, 0.035, 0.28, Palette.MOSS, 0.0, Vector3(deg_to_rad(70), 0, 0), Vector3.ONE, false, 6)


func _bench(parent: Node, pos: Vector3, yaw: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	var wood := Color("#ca8d8c")
	var dark := Color("#7f5a71")
	_box(root, Vector3(0, 0.54, 0), Vector3(1.7, 0.16, 0.54), wood, 0.0, Vector3.ZERO, true)
	_box(root, Vector3(0, 0.96, -0.25), Vector3(1.7, 0.55, 0.13), wood.lightened(0.06), 0.0, Vector3(deg_to_rad(-8), 0, 0), true)
	for x in [-0.68, 0.68]:
		_box(root, Vector3(x, 0.27, 0.0), Vector3(0.13, 0.54, 0.44), dark, 0.0, Vector3.ZERO, true)
		_box(root, Vector3(x, 0.78, -0.29), Vector3(0.11, 1.0, 0.12), dark, 0.0, Vector3.ZERO, true)
	_ball(root, Vector3(-0.42, 0.65, 0.0), 0.16, Palette.ROSE, 0.1, Vector3(1.25, 0.65, 1.1), Vector3.ZERO, true, 10, 5)
	_ball(root, Vector3(0.42, 0.65, 0.0), 0.16, Palette.LAVENDER, 0.1, Vector3(1.25, 0.65, 1.1), Vector3.ZERO, true, 10, 5)
	_torus(root, Vector3(0, 0.09, 0.0), 1.1, 1.2, Palette.ROSE, 0.0, Vector3.ZERO, Vector3(1.0, 0.18, 0.72), false, 20)


func _planter(parent: Node, pos: Vector3, flower_color: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	_cylinder(root, Vector3(0, 0.3, 0), 0.58, 0.42, 0.6, Color("#d8b4d3"), 0.0, Vector3.ZERO, Vector3.ONE, true, 18)
	_torus(root, Vector3(0, 0.58, 0), 0.48, 0.61, Palette.GOLD_SOFT, 0.1, Vector3.ZERO, Vector3(1, 0.38, 1), false, 24)
	_cylinder(root, Vector3(0, 0.61, 0), 0.5, 0.5, 0.09, Color("#705182"), 0.0, Vector3.ZERO, Vector3.ONE, false, 18)
	for i in 3:
		var a := float(i) * TAU / 3.0 + 0.4
		_flower(root, Vector3(cos(a) * 0.28, 0.61, sin(a) * 0.28), flower_color if i != 1 else Palette.CREAM, 0.95)


func _signpost(parent: Node, pos: Vector3, yaw: float) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)
	_cylinder(root, Vector3(0, 1.05, 0), 0.10, 0.14, 2.1, Color("#805f7f"), 0.0, Vector3.ZERO, Vector3.ONE, true, 10)
	_box(root, Vector3(0, 1.95, 0.04), Vector3(1.8, 0.72, 0.16), Color("#f7d8b0"), 0.0, Vector3(deg_to_rad(-5), 0, deg_to_rad(-3)), true)
	_box(root, Vector3(0, 1.95, -0.05), Vector3(1.9, 0.82, 0.08), Palette.GOLD, 0.18, Vector3(deg_to_rad(-5), 0, deg_to_rad(-3)), true)
	_ball(root, Vector3(0, 2.43, 0.05), 0.12, Palette.ROSE, 0.3, Vector3.ONE, Vector3.ZERO, false, 8, 5)
	return root


func _sign_label(sign_root: Node3D, text: String, arrow: String, color: Color) -> void:
	_label_fixed(sign_root, "%s  %s" % [arrow, text], Vector3(0, 1.98, 0.135), 36, 0.0065, Palette.DEEP.lerp(color.darkened(0.35), 0.25), 0.0)


func _broken_pillar(parent: Node, pos: Vector3, lean: float) -> void:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)
	var stone := Color("#9182c7")
	_cylinder(root, Vector3(0, 0.18, 0), 0.64, 0.78, 0.36, stone.darkened(0.15), 0.0, Vector3.ZERO, Vector3.ONE, true, 12)
	_cylinder(root, Vector3(0, 1.2, 0), 0.36, 0.46, 1.86, stone, 0.0, Vector3(lean * 0.35, 0, lean), Vector3.ONE, true, 12)
	_cylinder(root, Vector3(0.08 + lean * 0.4, 2.22, 0), 0.24, 0.47, 0.42, Palette.LILAC, 0.0, Vector3(deg_to_rad(25), 0, lean * 1.1), Vector3.ONE, true, 12)
	_torus(root, Vector3(0.0, 2.52, 0), 0.24, 0.58, Palette.GOLD.lerp(Palette.LAVENDER, 0.35), 1.05, Vector3(deg_to_rad(90), 0, lean), Vector3(1.0, 1.0, 0.4), false, 24)
	_ball(root, Vector3(0.0, 2.62, 0), 0.22, Palette.GOLD, 1.8, Vector3(1.0, 1.2, 1.0), Vector3.ZERO, false, 10, 5)


func _fireflies(parent: Node, pos: Vector3, color: Color, amount: int, radius: float, lifetime: float) -> CPUParticles3D:
	var particles := _make_particle_system(amount, lifetime, 4.0, radius, Vector3(0.5, 1.0, 0.0), color, 8.0)
	particles.name = "Fireflies"
	particles.position = pos
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = radius
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.gravity = Vector3.ZERO
	particles.initial_velocity_min = 0.05
	particles.initial_velocity_max = 0.28
	particles.scale_amount_min = 0.45
	particles.scale_amount_max = 1.05
	particles.angular_velocity_min = -30.0
	particles.angular_velocity_max = 30.0
	parent.add_child(particles)
	return particles


func _make_particle_system(amount: int, lifetime: float, preprocess: float, emission_radius: float, scale_range: Vector3, color: Color, spread: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = preprocess
	particles.explosiveness = 0.0
	particles.randomness = 0.8
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = emission_radius
	particles.direction = Vector3.UP
	particles.spread = spread
	particles.gravity = Vector3.ZERO
	particles.initial_velocity_min = 0.1
	particles.initial_velocity_max = 0.4
	particles.scale_amount_min = scale_range.x
	particles.scale_amount_max = scale_range.y
	particles.angular_velocity_min = -40.0
	particles.angular_velocity_max = 40.0
	particles.color = color
	particles.local_coords = false
	particles.visibility_aabb = AABB(Vector3(-42, -8, -42), Vector3(84, 35, 84))
	var particle_mat := StandardMaterial3D.new()
	particle_mat.albedo_color = Color.WHITE
	particle_mat.vertex_color_use_as_albedo = true
	particle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	particle_mat.billboard_keep_scale = true
	particle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	particle_mat.vertex_color_is_srgb = true
	particles.material_override = particle_mat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.21, 0.14)
	quad.material = particle_mat
	particles.mesh = quad
	return particles


func _random_point_in_disc(center: Vector3, inner_radius: float, outer_radius: float) -> Vector3:
	var a := _rng.randf_range(0.0, TAU)
	var r := sqrt(_rng.randf_range(inner_radius * inner_radius, outer_radius * outer_radius))
	return Vector3(center.x + cos(a) * r, center.y, center.z + sin(a) * r)
