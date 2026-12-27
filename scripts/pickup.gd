extends Node3D
## A collectible star, a rare Dewbloom, or Tinker's Brass Heart. Pickup logic
## lives in game.gd; this script only makes the object look lovely and bob.

const Palette = preload("res://scripts/palette.gd")

var pickup_id := ""
var kind := "stardust"
var value := 1
var _visual: Node3D
var _glow_mat: StandardMaterial3D
var _spin_speed := 1.0
var _bob_speed := 2.3
var _bob_amount := 0.1
var _phase := 0.0
var _time := 0.0
var _base_height := 0.0
var _enabled := true


func setup(id: String, pickup_kind: String, pickup_value: int = 1) -> void:
	pickup_id = id
	kind = pickup_kind
	value = pickup_value
	_phase = float(hash(id) % 1000) * 0.031
	_visual = Node3D.new()
	_visual.name = "PickupVisual"
	add_child(_visual)
	match kind:
		"stardust":
			_build_stardust()
		"dewbloom":
			_build_dewbloom()
		"brass_heart":
			_build_brass_heart()


func _build_stardust() -> void:
	_glow_mat = _solid_mat(Palette.GOLD, 2.3, 0.25, 0.25)
	_mi(_visual, _sphere_mesh(0.2, 8, 4), _glow_mat, Vector3.ZERO, Vector3(1.0, 1.16, 1.0))
	var spike_mat := _solid_mat(Palette.GOLD_SOFT, 2.0, 0.3, 0.22)
	_mi(_visual, _sphere_mesh(0.095, 8, 4), spike_mat, Vector3(-0.29, 0, 0), Vector3(2.15, 0.34, 0.34))
	_mi(_visual, _sphere_mesh(0.095, 8, 4), spike_mat, Vector3(0.29, 0, 0), Vector3(2.15, 0.34, 0.34))
	_mi(_visual, _sphere_mesh(0.095, 8, 4), spike_mat, Vector3(0, 0.29, 0), Vector3(0.34, 2.15, 0.34))
	_mi(_visual, _sphere_mesh(0.095, 8, 4), spike_mat, Vector3(0, -0.29, 0), Vector3(0.34, 2.15, 0.34))
	_mi(_visual, _sphere_mesh(0.075, 8, 4), _solid_mat(Palette.CYAN, 1.6, 0.3, 0.2), Vector3(0.02, 0, 0.20), Vector3(0.34, 2.0, 0.34))
	_mi(_visual, _sphere_mesh(0.075, 8, 4), _solid_mat(Palette.ROSE, 1.5, 0.3, 0.2), Vector3(0, 0.02, -0.20), Vector3(2.0, 0.34, 0.34))
	_mi(_visual, _torus_mesh(0.32, 0.39, 30, 6), _solid_mat(Palette.CREAM, 1.25, 0.3, 0.15), Vector3.ZERO, Vector3(1.0, 0.6, 1.0), Vector3(deg_to_rad(62), 0, deg_to_rad(20)))
	_spin_speed = 1.1
	_bob_speed = 2.5
	_bob_amount = 0.11


func _build_dewbloom() -> void:
	var stem_mat := _solid_mat(Color("#58ae73"), 0.06, 0.75)
	_mi(_visual, _cylinder_mesh(0.032, 0.055, 0.65, 7), stem_mat, Vector3(0, -0.48, 0))
	_mi(_visual, _sphere_mesh(0.17, 12, 6), _solid_mat(Palette.MINT, 0.16, 0.75), Vector3(-0.17, -0.4, 0.0), Vector3(1.25, 0.28, 0.65), Vector3(0, 0, deg_to_rad(35)))
	_mi(_visual, _sphere_mesh(0.16, 12, 6), _solid_mat(Color("#58b58a"), 0.1, 0.78), Vector3(0.2, -0.34, 0.0), Vector3(1.2, 0.28, 0.65), Vector3(0, 0, deg_to_rad(-36)))
	_glow_mat = _solid_mat(Palette.GOLD_SOFT, 1.9, 0.3, 0.1)
	_mi(_visual, _sphere_mesh(0.18, 16, 8), _glow_mat, Vector3(0, 0.05, 0))
	var petal_mat := _solid_mat(Palette.ROSE, 1.02, 0.36, 0.05)
	var petal_alt := _solid_mat(Color("#ffc2e0"), 0.9, 0.4, 0.02)
	for i in 6:
		var a := float(i) * TAU / 6.0
		var p := Vector3(cos(a) * 0.27, 0.05 + sin(a) * 0.23, sin(a) * 0.11 - 0.1)
		_mi(_visual, _sphere_mesh(0.19, 14, 8), petal_mat if i % 2 == 0 else petal_alt, p, Vector3(1.02, 0.84, 0.34), Vector3(0, 0, a * 0.28))
	_mi(_visual, _torus_mesh(0.47, 0.56, 32, 6), _solid_mat(Palette.GOLD_SOFT, 1.05, 0.32, 0.15), Vector3(0, 0.03, -0.12), Vector3(1.0, 0.45, 1.0), Vector3(deg_to_rad(68), 0, 0))
	_spin_speed = 0.32
	_bob_speed = 1.8
	_bob_amount = 0.065


func _build_brass_heart() -> void:
	_glow_mat = _solid_mat(Color("#ffc768"), 1.45, 0.21, 0.58)
	var brass := _solid_mat(Color("#d7a557"), 0.25, 0.28, 0.68)
	var light_brass := _solid_mat(Color("#ffe4a0"), 0.55, 0.25, 0.45)
	# A plump, brass heart with a lens-bright centre.
	_mi(_visual, _sphere_mesh(0.29, 20, 12), _glow_mat, Vector3(-0.18, 0.15, 0), Vector3(1.0, 1.0, 0.72))
	_mi(_visual, _sphere_mesh(0.29, 20, 12), _glow_mat, Vector3(0.18, 0.15, 0), Vector3(1.0, 1.0, 0.72))
	_mi(_visual, _sphere_mesh(0.38, 22, 12), _glow_mat, Vector3(0, -0.13, 0), Vector3(0.92, 1.05, 0.68))
	_mi(_visual, _sphere_mesh(0.115, 14, 8), light_brass, Vector3(-0.09, 0.12, 0.25), Vector3(1.0, 1.0, 0.4), Vector3(0, 0, deg_to_rad(-25)))
	# A clockwork gear hugs the heart.
	var gear := Node3D.new()
	gear.position = Vector3(0, 0.02, -0.08)
	gear.rotation = Vector3(deg_to_rad(68), 0, deg_to_rad(16))
	_visual.add_child(gear)
	_mi(gear, _torus_mesh(0.56, 0.68, 14, 8), brass, Vector3.ZERO, Vector3(1.0, 0.46, 1.0))
	for i in 10:
		var a := float(i) * TAU / 10.0
		_mi(gear, _box_mesh(Vector3(0.13, 0.11, 0.21)), brass, Vector3(cos(a) * 0.67, 0, sin(a) * 0.67), Vector3.ONE, Vector3(0, -a, 0))
	_mi(_visual, _torus_mesh(0.46, 0.54, 36, 8), light_brass, Vector3(0, 0.0, -0.16), Vector3(1.0, 0.36, 1.0))
	# A soft golden pillar of light makes the heart easy to spot from far away.
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1.0, 0.86, 0.55, 0.12)
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.disable_fog = true
	var beam := _mi(_visual, _cylinder_mesh(0.34, 0.63, 3.8, 22), beam_mat, Vector3(0, 1.75, 0))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := OmniLight3D.new()
	glow.light_color = Palette.GOLD_SOFT
	glow.light_energy = 1.05
	glow.omni_range = 5.8
	glow.omni_attenuation = 1.6
	glow.shadow_enabled = false
	_visual.add_child(glow)
	_spin_speed = 0.52
	_bob_speed = 2.15
	_bob_amount = 0.14


func _ready() -> void:
	_base_height = position.y


func _process(delta: float) -> void:
	if not _enabled:
		return
	_time += delta
	if is_instance_valid(_visual):
		_visual.position.y = sin(_time * _bob_speed + _phase) * _bob_amount
		_visual.rotation.y += delta * _spin_speed
	if is_instance_valid(_glow_mat) and kind == "brass_heart":
		_glow_mat.emission_energy_multiplier = 1.35 + sin(_time * 3.2) * 0.35


func set_enabled(value: bool) -> void:
	_enabled = value
	visible = value
	set_process(value)


func set_bob_enabled(value: bool) -> void:
	set_process(value)


func _solid_mat(color: Color, emission: float = 0.0, roughness: float = 0.7, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	if emission > 0.0:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = emission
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


func _cylinder_mesh(top: float, bottom: float, height: float, segments: int = 16) -> CylinderMesh:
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
