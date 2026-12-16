extends Node3D

const GRID_SIZE := 10
const TILE_SIZE := 3.8
const CLEAN_RADIUS := 5.2
const SAVE_PATH := "user://mooncleaner_save.json"

var player: CharacterBody3D
var camera: Camera3D
var tiles: Array[Dictionary] = []
var cleaned_count := 0
var dust_total := 0
var credits := 0
var clean_mode := false
var move_state := Vector2.ZERO
var hud_label: Label
var progress_label: Label
var hint_label: Label
var clean_button: Button
var move_buttons: Dictionary = {}
var saved_tiles: Array = []

var mat_ground: StandardMaterial3D
var mat_dust: StandardMaterial3D
var mat_clean: StandardMaterial3D
var mat_suit: StandardMaterial3D
var mat_accent: StandardMaterial3D

func _ready() -> void:
	_load_progress()
	_setup_world()
	_build_terrain()
	_build_player()
	_build_hud()
	_update_hud()

func _process(delta: float) -> void:
	if player == null:
		return
	var target := player.global_position + Vector3(0.0, 7.5, 10.5)
	camera.global_position = camera.global_position.lerp(target, min(delta * 4.0, 1.0))
	camera.look_at(player.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	if clean_mode:
		_clean_nearby()

func _physics_process(_delta: float) -> void:
	if player == null:
		return
	var direction := Vector3(move_state.x, 0.0, move_state.y)
	if direction.length() > 1.0:
		direction = direction.normalized()
	player.velocity.x = direction.x * 5.0
	player.velocity.z = direction.z * 5.0
	if not player.is_on_floor():
		player.velocity.y -= 22.0 * get_physics_process_delta_time()
	else:
		player.velocity.y = 0.0
	player.move_and_slide()
	if direction.length() > 0.1:
		var look_dir := Vector3(direction.x, 0, direction.z)
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-look_dir.x, -look_dir.z), 0.18)

func _setup_world() -> void:
	mat_ground = _material(Color(0.19, 0.21, 0.24), 0.95)
	mat_dust = _material(Color(0.66, 0.61, 0.49), 0.95)
	mat_clean = _material(Color(0.34, 0.37, 0.40), 0.9)
	mat_suit = _material(Color(0.82, 0.84, 0.82), 0.55)
	mat_accent = _material(Color(0.22, 0.78, 0.86), 0.45)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.012, 0.018, 0.038)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.36, 0.43, 0.58)
	environment.ambient_light_energy = 0.55
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_color = Color(0.83, 0.88, 1.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	var floor_body := StaticBody3D.new()
	floor_body.name = "LunarSurface"
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(48, 48)
	floor_mesh.mesh = plane
	floor_mesh.material_override = mat_ground
	floor_body.add_child(floor_mesh)
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(48, 0.3, 48)
	floor_shape.shape = box
	floor_shape.position.y = -0.16
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	_add_crater(Vector3(-9, 0.02, -7), 3.2)
	_add_crater(Vector3(10, 0.02, -11), 2.1)
	_add_crater(Vector3(12, 0.02, 9), 3.7)
	_add_outpost()
	_add_rocks()
	_add_stars()

func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _add_crater(pos: Vector3, radius: float) -> void:
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = radius * 0.72
	torus.outer_radius = radius
	rim.mesh = torus
	rim.position = pos
	rim.material_override = _material(Color(0.25, 0.27, 0.30), 1.0)
	add_child(rim)
	var center := MeshInstance3D.new()
	var bowl := CylinderMesh.new()
	bowl.top_radius = radius * 0.72
	bowl.bottom_radius = radius * 0.58
	bowl.height = 0.18
	center.mesh = bowl
	center.position = pos + Vector3(0, -0.06, 0)
	center.material_override = _material(Color(0.13, 0.15, 0.18), 1.0)
	add_child(center)


func _add_outpost() -> void:
	var pad := MeshInstance3D.new()
	var pad_mesh := CylinderMesh.new()
	pad_mesh.top_radius = 3.4
	pad_mesh.bottom_radius = 3.4
	pad_mesh.height = 0.22
	pad.mesh = pad_mesh
	pad.position = Vector3(-8.0, 0.12, 5.0)
	pad.material_override = _material(Color(0.23, 0.27, 0.30), 0.8)
	add_child(pad)
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 3.05
	ring_mesh.outer_radius = 3.12
	ring.mesh = ring_mesh
	ring.position = Vector3(-8.0, 0.25, 5.0)
	ring.material_override = mat_accent
	add_child(ring)
	var habitat := MeshInstance3D.new()
	var habitat_mesh := BoxMesh.new()
	habitat_mesh.size = Vector3(3.4, 2.2, 2.5)
	habitat.mesh = habitat_mesh
	habitat.position = Vector3(-8.0, 1.25, 5.0)
	habitat.material_override = _material(Color(0.28, 0.34, 0.40), 0.65)
	add_child(habitat)
	var window := MeshInstance3D.new()
	var window_mesh := BoxMesh.new()
	window_mesh.size = Vector3(1.4, 0.62, 0.08)
	window.mesh = window_mesh
	window.position = Vector3(-8.0, 1.45, 3.72)
	window.material_override = mat_accent
	add_child(window)
	for side in [-1.0, 1.0]:
		var panel := MeshInstance3D.new()
		var panel_mesh := BoxMesh.new()
		panel_mesh.size = Vector3(2.4, 0.08, 1.15)
		panel.mesh = panel_mesh
		panel.position = Vector3(-8.0 + side * 3.2, 1.8, 5.0)
		panel.rotation.z = -0.12 * side
		panel.material_override = _material(Color(0.08, 0.18, 0.29), 0.35)
		add_child(panel)
	var mast := MeshInstance3D.new()
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.035
	mast_mesh.bottom_radius = 0.07
	mast_mesh.height = 3.8
	mast.mesh = mast_mesh
	mast.position = Vector3(-5.5, 2.0, 6.0)
	mast.material_override = _material(Color(0.62, 0.68, 0.72), 0.5)
	add_child(mast)
	var beacon := OmniLight3D.new()
	beacon.position = Vector3(-5.5, 3.7, 6.0)
	beacon.light_color = Color(0.22, 0.82, 0.92)
	beacon.light_energy = 1.4
	beacon.omni_range = 7.0
	add_child(beacon)

func _add_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2086
	var rock_mat := _material(Color(0.25, 0.27, 0.29), 1.0)
	for i in range(26):
		var rock := MeshInstance3D.new()
		var rock_mesh := SphereMesh.new()
		var scale_value := rng.randf_range(0.35, 1.0)
		rock_mesh.radius = scale_value
		rock_mesh.height = scale_value * 1.3
		rock.mesh = rock_mesh
		rock.scale = Vector3(rng.randf_range(0.8, 1.5), rng.randf_range(0.45, 0.9), rng.randf_range(0.8, 1.4))
		var angle := rng.randf_range(0.0, TAU)
		var distance := rng.randf_range(7.0, 21.0)
		rock.position = Vector3(cos(angle) * distance, scale_value * 0.28, sin(angle) * distance)
		rock.rotation = Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.2, 0.2))
		rock.material_override = rock_mat
		add_child(rock)

func _add_stars() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7319
	var star_mat := _material(Color(0.63, 0.78, 1.0), 0.2)
	for i in range(90):
		var star := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = rng.randf_range(0.025, 0.055)
		sphere.height = sphere.radius * 2.0
		star.mesh = sphere
		star.material_override = star_mat
		star.position = Vector3(rng.randf_range(-42, 42), rng.randf_range(13, 28), rng.randf_range(-42, 42))
		add_child(star)

func _build_terrain() -> void:
	for x in range(GRID_SIZE):
		for z in range(GRID_SIZE):
			var tile := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(TILE_SIZE - 0.08, 0.07, TILE_SIZE - 0.08)
			tile.mesh = mesh
			tile.position = Vector3((x - GRID_SIZE / 2.0 + 0.5) * TILE_SIZE, 0.09, (z - GRID_SIZE / 2.0 + 0.5) * TILE_SIZE)
			var tile_index := tiles.size()
			var already_clean := saved_tiles.has(tile_index)
			tile.material_override = mat_clean if already_clean else mat_dust
			add_child(tile)
			tiles.append({"node": tile, "clean": already_clean, "position": tile.position})
			if already_clean:
				cleaned_count += 1

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "LunarOperator"
	player.position = Vector3(0, 1.0, 0)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.8
	collision.shape = capsule
	player.add_child(collision)
	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.42
	body_mesh.height = 1.8
	body.mesh = body_mesh
	body.material_override = mat_suit
	player.add_child(body)
	var visor := MeshInstance3D.new()
	var visor_mesh := SphereMesh.new()
	visor_mesh.radius = 0.29
	visor_mesh.height = 0.32
	visor.mesh = visor_mesh
	visor.position = Vector3(0, 0.43, -0.28)
	visor.scale = Vector3(1.0, 0.72, 0.42)
	visor.material_override = mat_accent
	player.add_child(visor)
	var pack := MeshInstance3D.new()
	var pack_mesh := BoxMesh.new()
	pack_mesh.size = Vector3(0.68, 0.72, 0.32)
	pack.mesh = pack_mesh
	pack.position = Vector3(0, 0.05, 0.48)
	pack.material_override = _material(Color(0.15, 0.21, 0.28), 0.7)
	player.add_child(pack)
	add_child(player)
	camera = Camera3D.new()
	camera.position = Vector3(0, 7.5, 10.5)
	camera.current = true
	camera.fov = 58
	add_child(camera)
	camera.look_at(player.global_position, Vector3.UP)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "HUD"
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	var top := PanelContainer.new()
	top.position = Vector2(22, 18)
	top.size = Vector2(440, 86)
	top.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.055, 0.085, 0.92), Color(0.20, 0.42, 0.52, 0.8)))
	root.add_child(top)
	var top_box := VBoxContainer.new()
	top_box.add_theme_constant_override("separation", 3)
	top.add_child(top_box)
	var title := Label.new()
	title.text = "MOON CLEANER   /   SECTOR 01"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(0.55, 0.88, 0.94))
	top_box.add_child(title)
	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 15)
	hud_label.add_theme_color_override("font_color", Color(0.91, 0.94, 0.98))
	top_box.add_child(hud_label)
	var progress_panel := PanelContainer.new()
	progress_panel.position = Vector2(22, 118)
	progress_panel.size = Vector2(290, 58)
	progress_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.055, 0.085, 0.88), Color(0.14, 0.24, 0.32, 0.8)))
	root.add_child(progress_panel)
	progress_label = Label.new()
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	progress_label.add_theme_font_size_override("font_size", 16)
	progress_panel.add_child(progress_label)
	hint_label = Label.new()
	hint_label.text = "ЗАДАНИЕ 01  •  Очистить пыль вокруг посадочной зоны"
	hint_label.position = Vector2(22, 190)
	hint_label.add_theme_font_size_override("font_size", 15)
	hint_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.91))
	root.add_child(hint_label)
	_add_move_button(root, "↑", Vector2(92, -154), Vector2(64, 58), Vector2(0, -1))
	_add_move_button(root, "↓", Vector2(92, -24), Vector2(64, 58), Vector2(0, 1))
	_add_move_button(root, "←", Vector2(22, -89), Vector2(64, 58), Vector2(-1, 0))
	_add_move_button(root, "→", Vector2(162, -89), Vector2(64, 58), Vector2(1, 0))
	clean_button = Button.new()
	clean_button.text = "▶  НАЧАТЬ ОЧИСТКУ"
	clean_button.position = Vector2(-260, -100)
	clean_button.size = Vector2(238, 72)
	clean_button.anchor_left = 1.0
	clean_button.anchor_right = 1.0
	clean_button.anchor_top = 1.0
	clean_button.anchor_bottom = 1.0
	clean_button.add_theme_font_size_override("font_size", 17)
	clean_button.add_theme_color_override("font_color", Color(0.04, 0.09, 0.12))
	var clean_style := _panel_style(Color(0.38, 0.84, 0.88), Color(0.65, 0.96, 0.98))
	clean_button.add_theme_stylebox_override("normal", clean_style)
	clean_button.add_theme_stylebox_override("hover", clean_style)
	clean_button.add_theme_stylebox_override("pressed", _panel_style(Color(0.22, 0.65, 0.72), Color(0.65, 0.96, 0.98)))
	clean_button.pressed.connect(_toggle_cleaning)
	root.add_child(clean_button)
	var save_button := Button.new()
	save_button.text = "Ⅱ"
	save_button.position = Vector2(-72, 18)
	save_button.size = Vector2(52, 48)
	save_button.anchor_left = 1.0
	save_button.anchor_right = 1.0
	save_button.add_theme_font_size_override("font_size", 20)
	save_button.add_theme_color_override("font_color", Color(0.75, 0.88, 0.95))
	save_button.add_theme_stylebox_override("normal", _panel_style(Color(0.035, 0.055, 0.085, 0.9), Color(0.20, 0.42, 0.52, 0.8)))
	save_button.pressed.connect(_save_progress)
	root.add_child(save_button)

func _add_move_button(parent: Control, caption: String, offset: Vector2, button_size: Vector2, vector: Vector2) -> void:
	var button := Button.new()
	button.text = caption
	button.size = button_size
	button.position = Vector2(offset.x, offset.y)
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_color_override("font_color", Color(0.85, 0.93, 0.98))
	var style := _panel_style(Color(0.045, 0.075, 0.11, 0.86), Color(0.24, 0.42, 0.52, 0.85))
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style)
	button.button_down.connect(func(): move_buttons[caption] = true; _refresh_move())
	button.button_up.connect(func(): move_buttons[caption] = false; _refresh_move())
	parent.add_child(button)

func _refresh_move() -> void:
	move_state = Vector2.ZERO
	if move_buttons.get("←", false): move_state.x -= 1.0
	if move_buttons.get("→", false): move_state.x += 1.0
	if move_buttons.get("↑", false): move_state.y -= 1.0
	if move_buttons.get("↓", false): move_state.y += 1.0

func _panel_style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 9
	style.content_margin_bottom = 9
	return style

func _toggle_cleaning() -> void:
	clean_mode = not clean_mode
	clean_button.text = "Ⅱ  ПРИОСТАНОВИТЬ" if clean_mode else "▶  НАЧАТЬ ОЧИСТКУ"
	if clean_mode:
		_clean_nearby()
	_update_hud()

func _clean_nearby() -> void:
	var changed := false
	for tile_data in tiles:
		if tile_data["clean"]:
			continue
		var tile_pos: Vector3 = tile_data["position"]
		if Vector2(tile_pos.x - player.position.x, tile_pos.z - player.position.z).length() <= CLEAN_RADIUS:
			tile_data["clean"] = true
			(tile_data["node"] as MeshInstance3D).material_override = mat_clean
			cleaned_count += 1
			dust_total += 3
			credits += 2
			changed = true
	if changed:
		_update_hud()
		if cleaned_count >= tiles.size():
			hint_label.text = "СЕКТОР ОЧИЩЕН  •  Отличная работа, оператор!"
		if cleaned_count % 8 == 0:
			_save_progress()

func _update_hud() -> void:
	if hud_label:
		hud_label.text = "ПЫЛЬ  %04d u     КРЕДИТЫ  %04d" % [dust_total, credits]
	if progress_label:
		progress_label.text = "ОЧИЩЕНО  %d / %d" % [cleaned_count, tiles.size()]

func _save_progress() -> void:
	var cleaned_indices: Array[int] = []
	for i in range(tiles.size()):
		if tiles[i]["clean"]:
			cleaned_indices.append(i)
	var data := {"cleaned_count": cleaned_count, "dust_total": dust_total, "credits": credits, "cleaned_tiles": cleaned_indices}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))
		file.close()
	if hint_label:
		hint_label.text = "ПРОГРЕСС СОХРАНЁН ЛОКАЛЬНО"

func _load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		cleaned_count = 0
		dust_total = int(parsed.get("dust_total", 0))
		credits = int(parsed.get("credits", 0))
		var stored_tiles = parsed.get("cleaned_tiles", [])
		if stored_tiles is Array:
			saved_tiles = stored_tiles
