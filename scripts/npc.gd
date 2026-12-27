extends Node3D
## Three handmade, friendly keepers. Each is assembled from simple shapes so
## they are easy to recognise, easy to change, and full of personality.

const Palette = preload("res://scripts/palette.gd")

var npc_id := ""
var display_name := ""
var role_text := ""
var accent := Palette.GOLD
var _visual: Node3D
var _body_root: Node3D
var _spinner: Node3D
var _halo: Node3D
var _ground_glow: Node3D
var _ring_material: StandardMaterial3D
var _spark_material: StandardMaterial3D
var _time := 0.0
var _base_y := 1.2
var _phase := 0.0
var _highlight := 0.0
var _highlight_target := 0.0
var _base_scale := 1.0


func setup(id: String) -> void:
	npc_id = id
	match id:
		"luma":
			display_name = "Luma"
			role_text = "Keeper of Light"
			accent = Palette.GOLD
			_base_y = 1.42
			_phase = 0.0
			_build_luma()
		"moss":
			display_name = "Moss"
			role_text = "Keeper of Growing Things"
			accent = Palette.MINT
			_base_y = 0.79
			_phase = 1.7
			_build_moss()
		"tinker":
			display_name = "Tinker"
			role_text = "Keeper of Clever Things"
			accent = Palette.CYAN
			_base_y = 1.04
			_phase = 3.1
			_build_tinker()
		_:
			display_name = "Friend"
			role_text = "Island Keeper"
			_build_luma()
	_build_ground_ring()
	_build_name_tag()


func _build_ground_ring() -> void:
	_ground_glow = Node3D.new()
	_ground_glow.position = Vector3(0, 0.055, 0)
	add_child(_ground_glow)
	_ring_material = StandardMaterial3D.new()
	_ring_material.albedo_color = Color(accent.r, accent.g, accent.b, 0.78)
	_ring_material.emission_enabled = true
	_ring_material.emission = accent
	_ring_material.emission_energy_multiplier = 1.15
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring := _mi(_ground_glow, _torus_mesh(0.88, 1.0, 48, 8), _ring_material, Vector3.ZERO, Vector3(1.0, 0.24, 1.0))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 4:
		var a := float(i) * TAU / 4.0
		var p := Vector3(cos(a) * 1.03, 0.02, sin(a) * 1.03)
		var dot := _mi(_ground_glow, _sphere_mesh(0.075, 8, 4), _ring_material, p, Vector3(1.0, 0.55, 1.0))
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_name_tag() -> void:
	var tag := Label3D.new()
	tag.text = "%s  ·  %s" % [display_name.to_upper(), role_text.to_upper()]
	tag.position = Vector3(0, _base_y + 1.58, 0)
	tag.font_size = 42
	tag.pixel_size = 0.0082
	tag.modulate = Palette.CREAM
	tag.outline_modulate = Palette.DEEP
	tag.outline_size = 13
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.shaded = false
	tag.no_depth_test = false
	tag.render_priority = 3
	add_child(tag)


func _build_visual_root() -> void:
	_visual = Node3D.new()
	_visual.name = "KeeperVisual"
	add_child(_visual)
	_body_root = Node3D.new()
	_body_root.name = "Body"
	_body_root.position = Vector3(0, _base_y, 0)
	_visual.add_child(_body_root)


func _build_luma() -> void:
	_build_visual_root()
	var glow := _solid_mat(Palette.GOLD, 1.25, 0.3, 0.08)
	var bright := _solid_mat(Palette.GOLD_SOFT, 1.35, 0.35, 0.0)
	_mi(_body_root, _sphere_mesh(0.58, 28, 16), glow, Vector3.ZERO)
	# Sun-ray petals around the back of Luma's lantern body.
	for i in 8:
		var a := float(i) * TAU / 8.0 + 0.2
		var p := Vector3(cos(a) * 0.8, sin(a) * 0.8, -0.12)
		var petal := _mi(_body_root, _sphere_mesh(0.18, 12, 6), bright, p, Vector3(1.55, 0.58, 0.42), Vector3(0, 0, a))
		petal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A tilted glowing halo that orbits her.
	_halo = Node3D.new()
	_halo.position = Vector3(0, 0.02, 0)
	_body_root.add_child(_halo)
	_mi(_halo, _torus_mesh(0.79, 0.865, 46, 8), _solid_mat(Palette.CYAN, 1.45, 0.28, 0.15), Vector3.ZERO, Vector3(1.0, 0.24, 1.0), Vector3(deg_to_rad(72), 0, deg_to_rad(15)))
	_mi(_halo, _sphere_mesh(0.075, 10, 5), bright, Vector3(0.94, 0, 0.12))
	_mi(_halo, _sphere_mesh(0.05, 10, 5), bright, Vector3(-0.92, 0, -0.12))

	# Face.
	var eye_white := _solid_mat(Palette.WHITE, 0.22, 0.25, 0.0, true)
	var eye_dark := _solid_mat(Color("#342044"), 0.0, 0.2, 0.0, true)
	var glint := _solid_mat(Palette.WHITE, 1.0, 0.2, 0.0, true)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.205
		_mi(_body_root, _sphere_mesh(0.14, 18, 10), eye_white, Vector3(x, 0.09, 0.5), Vector3(0.82, 1.12, 0.62))
		_mi(_body_root, _sphere_mesh(0.068, 14, 8), eye_dark, Vector3(x - side * 0.003, 0.085, 0.573), Vector3(0.82, 1.1, 0.52))
		_mi(_body_root, _sphere_mesh(0.022, 8, 4), glint, Vector3(x - side * 0.023, 0.12, 0.604))
		_mi(_body_root, _sphere_mesh(0.085, 12, 6), _solid_mat(Palette.CORAL, 0.45, 0.45, 0.0, true), Vector3(side * 0.385, -0.075, 0.438), Vector3(1.0, 0.54, 0.33))
	var mouth_mat := _solid_mat(Color("#6a3b49"), 0.0, 0.6, 0.0)
	for mouth in [[Vector3(-0.075, -0.14, 0.548), 0.027], [Vector3(0, -0.17, 0.563), 0.032], [Vector3(0.075, -0.14, 0.548), 0.027]]:
		var mp: Vector3 = mouth[0]
		var mr: float = mouth[1]
		_mi(_body_root, _sphere_mesh(mr, 8, 4), mouth_mat, mp, Vector3(1.0, 0.78, 0.55))
	var lamp := OmniLight3D.new()
	lamp.name = "LumaGlow"
	lamp.position = Vector3(0, 0.08, 0.25)
	lamp.light_color = Palette.GOLD_SOFT
	lamp.light_energy = 0.9
	lamp.omni_range = 7.0
	lamp.omni_attenuation = 1.7
	lamp.shadow_enabled = false
	_body_root.add_child(lamp)


func _build_moss() -> void:
	_build_visual_root()
	var body_color := Color("#69bb81")
	var body := _solid_mat(body_color, 0.04, 0.9, 0.0)
	var light := _solid_mat(Color("#cbe6a0"), 0.08, 0.86, 0.0)
	_mi(_body_root, _sphere_mesh(0.62, 26, 14), body, Vector3.ZERO, Vector3(1.0, 0.96, 0.98))
	_mi(_body_root, _sphere_mesh(0.43, 24, 12), light, Vector3(0, -0.1, 0.31), Vector3(1.0, 0.9, 0.62))
	# Mossy tufts hugging the top and shoulders.
	for tuft in [
		[Vector3(-0.27, 0.51, -0.08), 0.27], [Vector3(0.08, 0.6, -0.11), 0.3],
		[Vector3(0.4, 0.42, -0.1), 0.22], [Vector3(-0.5, 0.22, -0.1), 0.18],
	]:
		var p: Vector3 = tuft[0]
		var r: float = tuft[1]
		_mi(_body_root, _sphere_mesh(1.0, 12, 6), _solid_mat(Color("#4c9b6c"), 0.03, 0.95), p, Vector3(r, r * 0.58, r * 0.82))
	# Little gardener's satchel strap and bag.
	_mi(_body_root, _torus_mesh(0.59, 0.66, 36, 6), _solid_mat(Color("#8a604e"), 0.0, 0.9), Vector3(0, 0.02, 0.0), Vector3(1.0, 0.3, 0.98), Vector3(deg_to_rad(28), 0, deg_to_rad(16)))
	_mi(_body_root, _sphere_mesh(0.2, 14, 8), _solid_mat(Color("#a5725e"), 0.02, 0.88), Vector3(0.53, -0.16, 0.12), Vector3(0.72, 0.9, 0.92))
	# Sprout.
	_mi(_body_root, _cylinder_mesh(0.028, 0.042, 0.37, 8), _solid_mat(Palette.MOSS, 0.06, 0.85), Vector3(0.06, 0.81, -0.02), Vector3.ONE, Vector3(deg_to_rad(6), 0, deg_to_rad(-10)))
	_mi(_body_root, _sphere_mesh(0.19, 14, 8), _solid_mat(Palette.MINT, 0.16, 0.7), Vector3(-0.08, 0.98, -0.02), Vector3(1.25, 0.3, 0.68), Vector3(0, 0, deg_to_rad(34)))
	_mi(_body_root, _sphere_mesh(0.17, 14, 8), _solid_mat(Color("#59b77c"), 0.08, 0.78), Vector3(0.2, 1.04, -0.01), Vector3(1.22, 0.3, 0.66), Vector3(0, 0, deg_to_rad(-35)))
	# Bare little feet.
	_mi(_body_root, _sphere_mesh(0.19, 14, 8), _solid_mat(Color("#5aa973"), 0.02, 0.88), Vector3(-0.3, -0.52, 0.19), Vector3(1.05, 0.54, 1.25))
	_mi(_body_root, _sphere_mesh(0.19, 14, 8), _solid_mat(Color("#5aa973"), 0.02, 0.88), Vector3(0.3, -0.52, 0.19), Vector3(1.05, 0.54, 1.25))
	# Face.
	var eye_white := _solid_mat(Palette.WHITE, 0.2, 0.3, 0.0, true)
	var eye_dark := _solid_mat(Color("#2d2841"), 0.0, 0.25, 0.0, true)
	var glint := _solid_mat(Palette.WHITE, 1.0, 0.2, 0.0, true)
	for side in [-1.0, 1.0]:
		var x: float = side * 0.21
		_mi(_body_root, _sphere_mesh(0.16, 18, 10), eye_white, Vector3(x, 0.16, 0.52), Vector3(0.9, 1.08, 0.52))
		_mi(_body_root, _sphere_mesh(0.079, 14, 8), eye_dark, Vector3(x - side * 0.008, 0.15, 0.607), Vector3(0.9, 1.08, 0.5))
		_mi(_body_root, _sphere_mesh(0.025, 8, 5), glint, Vector3(x - side * 0.028, 0.192, 0.639))
		_mi(_body_root, _sphere_mesh(0.092, 12, 6), _solid_mat(Palette.CORAL, 0.28, 0.5, 0.0, true), Vector3(side * 0.39, -0.03, 0.46), Vector3(1.0, 0.54, 0.3))
	# Little leaf moustache.
	_mi(_body_root, _sphere_mesh(0.075, 12, 6), _solid_mat(Color("#4a8d63"), 0.0, 0.85), Vector3(-0.07, -0.11, 0.615), Vector3(1.05, 0.42, 0.45), Vector3(0, 0, deg_to_rad(15)))
	_mi(_body_root, _sphere_mesh(0.075, 12, 6), _solid_mat(Color("#4a8d63"), 0.0, 0.85), Vector3(0.07, -0.11, 0.615), Vector3(1.05, 0.42, 0.45), Vector3(0, 0, deg_to_rad(-15)))
	# Tiny flower tucked into the moss.
	for i in 5:
		var a := float(i) * TAU / 5.0
		_mi(_body_root, _sphere_mesh(0.062, 8, 4), _solid_mat(Palette.ROSE, 0.35, 0.7), Vector3(-0.24 + cos(a) * 0.085, 0.68 + sin(a) * 0.055, 0.02), Vector3(1.0, 0.6, 1.0))
	_mi(_body_root, _sphere_mesh(0.055, 8, 4), _solid_mat(Palette.GOLD_SOFT, 0.7, 0.5), Vector3(-0.24, 0.70, 0.03))


func _build_tinker() -> void:
	_build_visual_root()
	var body_mat := _solid_mat(Color("#7f92df"), 0.06, 0.34, 0.52)
	var brass := _solid_mat(Color("#e0b36e"), 0.18, 0.3, 0.68)
	var dark_metal := _solid_mat(Color("#3b3d70"), 0.04, 0.45, 0.4)
	_mi(_body_root, _sphere_mesh(0.56, 28, 16), body_mat, Vector3.ZERO, Vector3(1.0, 1.02, 0.98))
	# Round brass chest plate, like a tiny boiler door.
	_mi(_body_root, _sphere_mesh(0.33, 22, 12), brass, Vector3(0, -0.1, 0.35), Vector3(1.0, 1.0, 0.4))
	_mi(_body_root, _torus_mesh(0.28, 0.36, 32, 8), dark_metal, Vector3(0, -0.1, 0.51), Vector3(1.0, 1.0, 0.6))
	for i in 4:
		var a := float(i) * TAU / 4.0 + TAU / 8.0
		_mi(_body_root, _sphere_mesh(0.035, 8, 4), brass, Vector3(cos(a) * 0.25, -0.1 + sin(a) * 0.25, 0.59))
	var heart_glow := OmniLight3D.new()
	heart_glow.name = "TinkerGlow"
	heart_glow.position = Vector3(0, 0.0, 0.55)
	heart_glow.light_color = Palette.CYAN
	heart_glow.light_energy = 0.7
	heart_glow.omni_range = 6.0
	heart_glow.omni_attenuation = 1.8
	heart_glow.shadow_enabled = false
	_body_root.add_child(heart_glow)
	# Big turning gear, tilted like a Saturn ring.
	_spinner = Node3D.new()
	_spinner.position = Vector3(0, 0.04, 0)
	_spinner.rotation = Vector3(deg_to_rad(68), 0, deg_to_rad(22))
	_body_root.add_child(_spinner)
	var gear_mat := _solid_mat(Color("#d9b478"), 0.12, 0.34, 0.62)
	_mi(_spinner, _torus_mesh(0.67, 0.84, 12, 8), gear_mat, Vector3.ZERO, Vector3(1.0, 0.38, 1.0))
	for i in 8:
		var a := float(i) * TAU / 8.0
		var tooth := _mi(_spinner, _box_mesh(Vector3(0.15, 0.1, 0.22)), gear_mat, Vector3(cos(a) * 0.84, 0, sin(a) * 0.84), Vector3.ONE, Vector3(0, -a, 0))
		tooth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Antenna and a little curl on top.
	_mi(_body_root, _cylinder_mesh(0.025, 0.035, 0.38, 8), dark_metal, Vector3(0.08, 0.73, -0.02), Vector3.ONE, Vector3(0, 0, deg_to_rad(-8)))
	_mi(_body_root, _sphere_mesh(0.105, 12, 6), _solid_mat(Palette.CYAN, 2.0, 0.25, 0.1), Vector3(0.14, 0.95, -0.02))
	_mi(_body_root, _torus_mesh(0.1, 0.2, 24, 6), brass, Vector3(-0.11, 0.68, -0.02), Vector3(1.0, 0.42, 1.0), Vector3(deg_to_rad(15), 0, deg_to_rad(20)))
	# Wind-up key at the back.
	_mi(_body_root, _cylinder_mesh(0.055, 0.055, 0.34, 10), brass, Vector3(-0.14, 0.07, -0.62), Vector3.ONE, Vector3(deg_to_rad(90), 0, deg_to_rad(16)))
	_mi(_body_root, _sphere_mesh(0.17, 12, 6), brass, Vector3(-0.07, 0.07, -0.83), Vector3(0.95, 1.28, 0.42))
	# Goggle eyes: one large, one small.
	var eye_white := _solid_mat(Palette.WHITE, 0.26, 0.25, 0.0, true)
	var eye_dark := _solid_mat(Color("#24274c"), 0.0, 0.2, 0.0, true)
	var glint := _solid_mat(Palette.WHITE, 1.0, 0.2, 0.0, true)
	_mi(_body_root, _sphere_mesh(0.205, 20, 12), eye_white, Vector3(-0.17, 0.14, 0.47), Vector3(1.0, 1.0, 0.52))
	_mi(_body_root, _sphere_mesh(0.092, 16, 8), eye_dark, Vector3(-0.17, 0.13, 0.575), Vector3(1.0, 1.0, 0.5))
	_mi(_body_root, _sphere_mesh(0.029, 8, 5), glint, Vector3(-0.198, 0.173, 0.615))
	_mi(_body_root, _torus_mesh(0.2, 0.29, 34, 8), brass, Vector3(-0.17, 0.14, 0.55), Vector3(1.0, 1.0, 0.38), Vector3(0, 0, deg_to_rad(0)))
	_mi(_body_root, _sphere_mesh(0.12, 18, 10), eye_white, Vector3(0.255, 0.14, 0.465), Vector3(0.92, 1.08, 0.52))
	_mi(_body_root, _sphere_mesh(0.055, 14, 8), eye_dark, Vector3(0.252, 0.137, 0.538), Vector3(0.9, 1.1, 0.5))
	_mi(_body_root, _sphere_mesh(0.018, 8, 5), glint, Vector3(0.236, 0.16, 0.558))
	# A tiny smile and little ear bolts.
	_mi(_body_root, _sphere_mesh(0.05, 10, 5), brass, Vector3(0.0, -0.2, 0.51), Vector3(1.5, 0.38, 0.4))
	_mi(_body_root, _sphere_mesh(0.11, 12, 6), dark_metal, Vector3(-0.54, -0.02, 0.02), Vector3(0.46, 1.0, 1.0))
	_mi(_body_root, _sphere_mesh(0.1, 12, 6), dark_metal, Vector3(0.55, -0.02, 0.02), Vector3(0.46, 1.0, 1.0))


func _process(delta: float) -> void:
	_time += delta
	if is_instance_valid(_body_root):
		_body_root.position.y = _base_y + sin(_time * 2.05 + _phase) * 0.095
		_body_root.rotation.z = sin(_time * 1.3 + _phase) * 0.025
	if is_instance_valid(_halo):
		_halo.rotate_y(delta * 0.8)
		_halo.rotate_z(delta * 0.25)
	if is_instance_valid(_spinner):
		_spinner.rotate_y(delta * 0.75)
	_highlight = move_toward(_highlight, _highlight_target, delta * 5.0)
	if is_instance_valid(_ground_glow):
		_ground_glow.scale = Vector3.ONE * (1.0 + sin(_time * 2.4 + _phase) * 0.045 + _highlight * 0.12)
		_ground_glow.rotation.y += delta * 0.34
	if is_instance_valid(_ring_material):
		_ring_material.emission_energy_multiplier = 1.1 + _highlight * 1.5


func set_highlighted(on: bool) -> void:
	_highlight_target = 1.0 if on else 0.0


func face_toward(target_pos: Vector3, delta: float, strength: float = 1.0) -> void:
	var flat := Vector3(target_pos.x - global_position.x, 0.0, target_pos.z - global_position.z)
	if flat.length() < 0.05:
		return
	var target_yaw := atan2(flat.x, flat.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-5.0 * delta * strength))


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


func _sphere_mesh(radius: float, segments: int = 18, rings: int = 10) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	return mesh


func _cylinder_mesh(top: float, bottom: float, height: float, segments: int = 16) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	return mesh


func _torus_mesh(inner: float, outer: float, rings: int = 32, ring_segments: int = 8) -> TorusMesh:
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
