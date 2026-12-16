extends Node3D

const GRID_SIZE := 20
const TILE_SIZE := 9.0
var clean_radius := 5.0
var clean_interval := 0.22
var upgrade_level := 0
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
var clean_field: MeshInstance3D
var dust_effect: GPUParticles3D

var joystick: VirtualJoystick
var camera_yaw := 0.0
var camera_pitch := 0.48
var camera_distance := 8.5
var clean_timer := 0.0
var drag_camera := false
var last_touch_position := Vector2.ZERO
var shop_panel: PanelContainer
var shop_status: Label
var upgrade_button: Button
var sell_button: Button

class VirtualJoystick extends Control:
	signal vector_changed(value: Vector2)
	var stick_value := Vector2.ZERO
	var knob_offset := Vector2.ZERO
	var pointer_id := -1
	var mouse_active := false
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		queue_redraw()
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and pointer_id == -1:
				pointer_id = event.index
				_update_stick(event.position)
				accept_event()
			elif not event.pressed and event.index == pointer_id:
				pointer_id = -1
				_reset_stick()
				accept_event()
		elif event is InputEventScreenDrag and event.index == pointer_id:
			_update_stick(event.position)
			accept_event()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			mouse_active = event.pressed
			if mouse_active:
				_update_stick(event.position)
			else:
				_reset_stick()
			accept_event()
		elif event is InputEventMouseMotion and mouse_active:
			_update_stick(event.position)
			accept_event()
	func _update_stick(point: Vector2) -> void:
		var center := size * 0.5
		var radius := min(size.x, size.y) * 0.34
		var delta := point - center
		if delta.length() > radius:
			delta = delta.normalized() * radius
		knob_offset = delta
		stick_value = Vector2(delta.x / radius, delta.y / radius)
		if stick_value.length() < 0.12:
			stick_value = Vector2.ZERO
		vector_changed.emit(stick_value)
		queue_redraw()
	func _reset_stick() -> void:
		stick_value = Vector2.ZERO
		knob_offset = Vector2.ZERO
		vector_changed.emit(stick_value)
		queue_redraw()
	func _draw() -> void:
		var center := size * 0.5
		var radius := min(size.x, size.y) * 0.34
		draw_circle(center, radius + 7.0, Color(0.01, 0.025, 0.045, 0.42))
		draw_circle(center, radius, Color(0.035, 0.075, 0.11, 0.72))
		draw_arc(center, radius, 0.0, TAU, 64, Color(0.28, 0.72, 0.82, 0.85), 2.0, true)
		draw_circle(center + knob_offset, radius * 0.48, Color(0.12, 0.62, 0.72, 0.92))
		draw_arc(center + knob_offset, radius * 0.48, 0.0, TAU, 48, Color(0.72, 0.96, 0.98, 0.95), 2.0, true)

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
	_build_cleaning_effects()
	_build_hud()
	_update_hud()

func _process(delta: float) -> void:
	if player == null:
		return
	var horizontal := cos(camera_pitch) * camera_distance
	var offset := Vector3(sin(camera_yaw) * horizontal, sin(camera_pitch) * camera_distance, cos(camera_yaw) * horizontal)
	var target := player.global_position + offset
	camera.global_position = camera.global_position.lerp(target, min(delta * 7.0, 1.0))
	camera.look_at(player.global_position + Vector3(0.0, 0.9, 0.0), Vector3.UP)
	if clean_mode:
		clean_timer += delta
		if clean_timer >= clean_interval:
			clean_timer = 0.0
			_clean_nearby()
	if clean_field:
		clean_field.global_position = Vector3(player.global_position.x, 0.17, player.global_position.z)
		clean_field.visible = clean_mode
	if dust_effect:
		dust_effect.global_position = player.global_position + Vector3(0.0, 0.35, -0.8)
		dust_effect.emitting = clean_mode

func _physics_process(_delta: float) -> void:
	if player == null:
		return
	var forward := Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right := Vector3(-forward.z, 0.0, forward.x)
	var direction := right * move_state.x + forward * move_state.y
	if direction.length() > 1.0:
		direction = direction.normalized()
	player.velocity.x = direction.x * 4.2
	player.velocity.z = direction.z * 4.2
	if player.global_position.y < -2.0:
		player.global_position = Vector3(0, 2.0, 0)
		player.velocity = Vector3.ZERO
	elif not player.is_on_floor():
		player.velocity.y -= 22.0 * get_physics_process_delta_time()
	else:
		player.velocity.y = 0.0
	player.move_and_slide()
	if direction.length() > 0.1:
		var look_dir := Vector3(direction.x, 0, direction.z)
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-look_dir.x, -look_dir.z), 0.18)


func _input(event: InputEvent) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			drag_camera = event.position.x >= viewport_size.x * 0.42 and event.position.y < viewport_size.y - 118.0
			last_touch_position = event.position
		else:
			drag_camera = false
	elif event is InputEventScreenDrag and drag_camera:
		var delta := event.position - last_touch_position
		last_touch_position = event.position
		camera_yaw -= delta.x * 0.006
		camera_pitch = clamp(camera_pitch - delta.y * 0.004, 0.22, 0.92)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drag_camera = event.position.x >= viewport_size.x * 0.42 and event.position.y < viewport_size.y - 118.0
			last_touch_position = event.position
		else:
			drag_camera = false
	elif event is InputEventMouseMotion and drag_camera:
		var delta := event.position - last_touch_position
		last_touch_position = event.position
		camera_yaw -= delta.x * 0.006
		camera_pitch = clamp(camera_pitch - delta.y * 0.004, 0.22, 0.92)
	

func _setup_world() -> void:
	mat_ground = _material(Color(0.24, 0.25, 0.27), 1.0)
	mat_dust = _material(Color(0.48, 0.45, 0.39), 1.0)
	mat_clean = _material(Color(0.29, 0.30, 0.31), 1.0)
	var regolith_noise := FastNoiseLite.new()
	regolith_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	regolith_noise.frequency = 0.075
	regolith_noise.fractal_octaves = 3
	var regolith_texture := NoiseTexture2D.new()
	regolith_texture.width = 256
	regolith_texture.height = 256
	regolith_texture.noise = regolith_noise
	regolith_texture.seamless = true
	mat_dust.albedo_texture = regolith_texture
	mat_clean.albedo_texture = regolith_texture
	mat_dust.uv1_triplanar = true
	mat_clean.uv1_triplanar = true
	mat_dust.uv1_scale = Vector3(0.18, 0.18, 0.18)
	mat_clean.uv1_scale = Vector3(0.18, 0.18, 0.18)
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
	plane.size = Vector2(220, 220)
	floor_mesh.mesh = plane
	floor_mesh.material_override = mat_ground
	floor_body.add_child(floor_mesh)
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(220, 0.3, 220)
	floor_shape.shape = box
	floor_shape.position.y = -0.16
	floor_body.add_child(floor_shape)
	add_child(floor_body)
	_add_world_boundaries()
	_add_crater(Vector3(-9, 0.02, -7), 3.2)
	_add_crater(Vector3(10, 0.02, -11), 2.1)
	_add_crater(Vector3(12, 0.02, 9), 3.7)
	_add_outpost()
	_add_rover()
	_add_surface_details()
	_add_rocks()
	_add_earth()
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
	var door := MeshInstance3D.new()
	var door_mesh := BoxMesh.new()
	door_mesh.size = Vector3(1.05, 1.7, 0.12)
	door.mesh = door_mesh
	door.position = Vector3(-8.0, 1.05, 3.68)
	door.material_override = _material(Color(0.12, 0.19, 0.25), 0.55)
	add_child(door)
	var door_light := MeshInstance3D.new()
	var door_light_mesh := BoxMesh.new()
	door_light_mesh.size = Vector3(0.12, 0.48, 0.05)
	door_light.mesh = door_light_mesh
	door_light.position = Vector3(-7.28, 1.55, 3.6)
	door_light.material_override = mat_accent
	add_child(door_light)
	for side in [-1.0, 1.0]:
		var support := MeshInstance3D.new()
		var support_mesh := CylinderMesh.new()
		support_mesh.top_radius = 0.07
		support_mesh.bottom_radius = 0.11
		support_mesh.height = 1.7
		support.mesh = support_mesh
		support.position = Vector3(-8.0 + side * 1.45, 0.95, 6.25)
		support.material_override = _material(Color(0.48, 0.53, 0.57), 0.55)
		add_child(support)
	var dish := MeshInstance3D.new()
	var dish_mesh := SphereMesh.new()
	dish_mesh.radius = 0.7
	dish_mesh.height = 0.25
	dish.mesh = dish_mesh
	dish.position = Vector3(-5.5, 3.8, 6.0)
	dish.rotation_degrees.x = -35
	dish.material_override = _material(Color(0.72, 0.76, 0.79), 0.4)
	add_child(dish)


func _add_rover() -> void:
	var rover := Node3D.new()
	rover.position = Vector3(-1.8, 0.0, 7.4)
	rover.rotation.y = deg_to_rad(-24)
	add_child(rover)
	var chassis := MeshInstance3D.new()
	var chassis_mesh := BoxMesh.new()
	chassis_mesh.size = Vector3(2.0, 0.42, 1.28)
	chassis.mesh = chassis_mesh
	chassis.position.y = 0.78
	chassis.material_override = _material(Color(0.72, 0.75, 0.73), 0.62)
	rover.add_child(chassis)
	var lower := MeshInstance3D.new()
	var lower_mesh := BoxMesh.new()
	lower_mesh.size = Vector3(2.25, 0.2, 1.38)
	lower.mesh = lower_mesh
	lower.position.y = 0.52
	lower.material_override = _material(Color(0.15, 0.20, 0.24), 0.75)
	rover.add_child(lower)
	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.0, 0.62, 0.9)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0.0, 1.28, -0.05)
	cabin.material_override = _material(Color(0.18, 0.39, 0.49), 0.35)
	rover.add_child(cabin)
	for side in [-1.0, 1.0]:
		for front_back in [-1.0, 1.0]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.43
			wheel_mesh.bottom_radius = 0.43
			wheel_mesh.height = 0.24
			wheel.mesh = wheel_mesh
			wheel.position = Vector3(side * 1.0, 0.48, front_back * 0.46)
			wheel.rotation.z = deg_to_rad(90)
			wheel.material_override = _material(Color(0.09, 0.12, 0.15), 0.95)
			rover.add_child(wheel)
			var hub := MeshInstance3D.new()
			var hub_mesh := CylinderMesh.new()
			hub_mesh.top_radius = 0.17
			hub_mesh.bottom_radius = 0.17
			hub_mesh.height = 0.255
			hub.mesh = hub_mesh
			hub.position = wheel.position
			hub.rotation.z = deg_to_rad(90)
			hub.material_override = _material(Color(0.58, 0.65, 0.68), 0.45)
			rover.add_child(hub)
	for side in [-1.0, 1.0]:
		var lamp := MeshInstance3D.new()
		var lamp_mesh := SphereMesh.new()
		lamp_mesh.radius = 0.11
		lamp.mesh = lamp_mesh
		lamp.position = Vector3(side * 0.62, 0.82, -0.68)
		lamp.material_override = mat_accent
		rover.add_child(lamp)
	var sensor := MeshInstance3D.new()
	var sensor_mesh := CylinderMesh.new()
	sensor_mesh.top_radius = 0.08
	sensor_mesh.bottom_radius = 0.12
	sensor_mesh.height = 0.55
	sensor.mesh = sensor_mesh
	sensor.position = Vector3(0.0, 1.78, 0.25)
	sensor.material_override = _material(Color(0.9, 0.48, 0.16), 0.4)
	rover.add_child(sensor)
	var cargo := MeshInstance3D.new()
	var cargo_mesh := BoxMesh.new()
	cargo_mesh.size = Vector3(0.72, 0.34, 0.65)
	cargo.mesh = cargo_mesh
	cargo.position = Vector3(0.0, 1.18, 0.78)
	cargo.material_override = _material(Color(0.25, 0.32, 0.36), 0.7)
	rover.add_child(cargo)

func _add_surface_details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4421
	var pebble_mat := _material(Color(0.31, 0.32, 0.33), 1.0)
	var glint_mat := _material(Color(0.49, 0.46, 0.39), 0.95)
	for i in range(320):
		var pebble := MeshInstance3D.new()
		var pebble_mesh := SphereMesh.new()
		var radius := rng.randf_range(0.035, 0.11)
		pebble_mesh.radius = radius
		pebble_mesh.height = radius * rng.randf_range(0.7, 1.4)
		pebble.mesh = pebble_mesh
		pebble.scale = Vector3(rng.randf_range(0.8, 1.8), 0.55, rng.randf_range(0.8, 1.6))
		pebble.position = Vector3(rng.randf_range(-84, 84), 0.045, rng.randf_range(-84, 84))
		pebble.rotation.y = rng.randf_range(0.0, TAU)
		pebble.material_override = glint_mat if i % 7 == 0 else pebble_mat
		add_child(pebble)
	for i in range(16):
		var marker := MeshInstance3D.new()
		var marker_mesh := BoxMesh.new()
		marker_mesh.size = Vector3(0.08, 0.025, 0.8)
		marker.mesh = marker_mesh
		marker.position = Vector3(-8.0 + cos(float(i) * TAU / 16.0) * 2.65, 0.27, 5.0 + sin(float(i) * TAU / 16.0) * 2.65)
		marker.rotation.y = -float(i) * TAU / 16.0
		marker.material_override = mat_accent
		add_child(marker)

func _add_earth() -> void:
	var earth := MeshInstance3D.new()
	var earth_mesh := SphereMesh.new()
	earth_mesh.radius = 2.15
	earth_mesh.height = 4.3
	earth.mesh = earth_mesh
	earth.position = Vector3(28.0, 17.0, -32.0)
	var earth_mat := _material(Color(0.10, 0.28, 0.48), 0.35)
	earth_mat.metallic = 0.08
	earth.material_override = earth_mat
	add_child(earth)
	var glow := OmniLight3D.new()
	glow.position = earth.position
	glow.light_color = Color(0.12, 0.36, 0.75)
	glow.light_energy = 0.35
	glow.omni_range = 8.0
	add_child(glow)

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
		var distance := rng.randf_range(10.0, 76.0)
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
		star.position = Vector3(rng.randf_range(-100, 100), rng.randf_range(18, 48), rng.randf_range(-100, 100))
		add_child(star)

func _build_terrain() -> void:
	for x in range(GRID_SIZE):
		for z in range(GRID_SIZE):
			var tile := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(TILE_SIZE - 0.015, 0.07, TILE_SIZE - 0.015)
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
	var suit_mat := _material(Color(0.79, 0.83, 0.83), 0.52)
	var dark_mat := _material(Color(0.11, 0.17, 0.22), 0.7)
	var orange_mat := _material(Color(0.95, 0.48, 0.16), 0.55)
	var emissive := _material(Color(0.18, 0.76, 0.88), 0.35)
	emissive.emission_enabled = true
	emissive.emission = Color(0.08, 0.42, 0.55)
	var torso := MeshInstance3D.new()
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.39
	torso_mesh.height = 1.12
	torso.mesh = torso_mesh
	torso.position.y = -0.05
	torso.material_override = suit_mat
	player.add_child(torso)
	var helmet := MeshInstance3D.new()
	var helmet_mesh := SphereMesh.new()
	helmet_mesh.radius = 0.48
	helmet_mesh.height = 0.88
	helmet.mesh = helmet_mesh
	helmet.position.y = 0.62
	helmet.material_override = suit_mat
	player.add_child(helmet)
	var visor_rim := MeshInstance3D.new()
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 0.29
	rim_mesh.outer_radius = 0.34
	visor_rim.mesh = rim_mesh
	visor_rim.position = Vector3(0, 0.63, -0.31)
	visor_rim.rotation.x = deg_to_rad(90)
	visor_rim.scale = Vector3(1.0, 0.78, 1.0)
	visor_rim.material_override = dark_mat
	player.add_child(visor_rim)
	var visor := MeshInstance3D.new()
	var visor_mesh := SphereMesh.new()
	visor_mesh.radius = 0.31
	visor_mesh.height = 0.3
	visor.mesh = visor_mesh
	visor.position = Vector3(0, 0.64, -0.32)
	visor.scale = Vector3(1.0, 0.58, 0.28)
	visor.material_override = emissive
	player.add_child(visor)
	var backpack := MeshInstance3D.new()
	var pack_mesh := BoxMesh.new()
	pack_mesh.size = Vector3(0.72, 0.84, 0.38)
	backpack.mesh = pack_mesh
	backpack.position = Vector3(0, 0.02, 0.48)
	backpack.material_override = dark_mat
	player.add_child(backpack)
	for side in [-1.0, 1.0]:
		var tank := MeshInstance3D.new()
		var tank_mesh := CylinderMesh.new()
		tank_mesh.top_radius = 0.13
		tank_mesh.bottom_radius = 0.15
		tank_mesh.height = 0.65
		tank.mesh = tank_mesh
		tank.position = Vector3(side * 0.27, 0.04, 0.72)
		tank.material_override = suit_mat
		player.add_child(tank)
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.14
		arm_mesh.height = 0.82
		arm.mesh = arm_mesh
		arm.position = Vector3(side * 0.48, -0.13, -0.02)
		arm.rotation.z = side * deg_to_rad(-13)
		arm.material_override = suit_mat
		player.add_child(arm)
		var glove := MeshInstance3D.new()
		var glove_mesh := SphereMesh.new()
		glove_mesh.radius = 0.17
		glove.mesh = glove_mesh
		glove.position = Vector3(side * 0.52, -0.52, -0.02)
		glove.material_override = dark_mat
		player.add_child(glove)
		var boot := MeshInstance3D.new()
		var boot_mesh := BoxMesh.new()
		boot_mesh.size = Vector3(0.3, 0.2, 0.42)
		boot.mesh = boot_mesh
		boot.position = Vector3(side * 0.2, -0.83, -0.04)
		boot.material_override = dark_mat
		player.add_child(boot)
	var chest_badge := MeshInstance3D.new()
	var badge_mesh := BoxMesh.new()
	badge_mesh.size = Vector3(0.22, 0.16, 0.035)
	chest_badge.mesh = badge_mesh
	chest_badge.position = Vector3(0, 0.16, -0.385)
	chest_badge.material_override = orange_mat
	player.add_child(chest_badge)
	var tool := MeshInstance3D.new()
	var tool_mesh := CylinderMesh.new()
	tool_mesh.top_radius = 0.045
	tool_mesh.bottom_radius = 0.07
	tool_mesh.height = 0.82
	tool.mesh = tool_mesh
	tool.position = Vector3(0.57, -0.34, -0.28)
	tool.rotation.z = deg_to_rad(22)
	tool.material_override = dark_mat
	player.add_child(tool)
	add_child(player)
	camera = Camera3D.new()
	camera.position = Vector3(0, 5.5, 8.0)
	camera.current = true
	camera.fov = 68
	add_child(camera)
	camera.look_at(player.global_position, Vector3.UP)


func _build_cleaning_effects() -> void:
	clean_field = MeshInstance3D.new()
	var field_mesh := CylinderMesh.new()
	field_mesh.top_radius = clean_radius
	field_mesh.bottom_radius = clean_radius
	field_mesh.height = 0.018
	clean_field.mesh = field_mesh
	var field_material := _material(Color(0.12, 0.72, 0.82, 0.15), 0.8)
	field_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	field_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	clean_field.material_override = field_material
	clean_field.visible = false
	add_child(clean_field)
	dust_effect = GPUParticles3D.new()
	dust_effect.amount = 36
	dust_effect.lifetime = 0.7
	dust_effect.emitting = false
	dust_effect.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
	var particle_process := ParticleProcessMaterial.new()
	particle_process.direction = Vector3(0.0, 1.0, 0.0)
	particle_process.spread = 48.0
	particle_process.initial_velocity_min = 0.3
	particle_process.initial_velocity_max = 1.0
	particle_process.gravity = Vector3(0.0, 0.25, 0.0)
	particle_process.scale_min = 0.04
	particle_process.scale_max = 0.11
	dust_effect.process_material = particle_process
	var particle_mesh := SphereMesh.new()
	particle_mesh.radius = 0.06
	particle_mesh.height = 0.12
	var particle_material := _material(Color(0.72, 0.66, 0.54, 0.72), 1.0)
	particle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_effect.draw_pass_1 = particle_mesh
	dust_effect.material_override = particle_material
	add_child(dust_effect)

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
	top.add_theme_constant_override("margin_left", 8)
	var top_box := VBoxContainer.new()
	top_box.add_theme_constant_override("separation", 3)
	top.add_child(top_box)
	var title := Label.new()
	title.text = "ЛУННАЯ СЛУЖБА   /   СЕКТОР 01"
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
	hint_label.text = "ПРОВЕДИТЕ ПАЛЬЦЕМ СПРАВА, ЧТОБЫ ПОВЕРНУТЬ КАМЕРУ"
	hint_label.position = Vector2(22, 190)
	hint_label.add_theme_font_size_override("font_size", 15)
	hint_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.91))
	root.add_child(hint_label)
	joystick = VirtualJoystick.new()
	joystick.name = "MovementJoystick"
	joystick.anchor_left = 0.0
	joystick.anchor_right = 0.0
	joystick.anchor_top = 1.0
	joystick.anchor_bottom = 1.0
	joystick.offset_left = 20
	joystick.offset_top = -178
	joystick.offset_right = 180
	joystick.offset_bottom = -18
	joystick.vector_changed.connect(func(value: Vector2): move_state = Vector2(value.x, -value.y))
	root.add_child(joystick)
	clean_button = Button.new()
	clean_button.text = "▶  ОЧИСТКА"
	clean_button.position = Vector2(-214, -94)
	clean_button.size = Vector2(190, 66)
	clean_button.anchor_left = 1.0
	clean_button.anchor_right = 1.0
	clean_button.anchor_top = 1.0
	clean_button.anchor_bottom = 1.0
	clean_button.add_theme_font_size_override("font_size", 16)
	clean_button.add_theme_color_override("font_color", Color(0.04, 0.09, 0.12))
	var clean_style := _panel_style(Color(0.38, 0.84, 0.88), Color(0.65, 0.96, 0.98))
	clean_button.add_theme_stylebox_override("normal", clean_style)
	clean_button.add_theme_stylebox_override("hover", clean_style)
	clean_button.add_theme_stylebox_override("pressed", _panel_style(Color(0.22, 0.65, 0.72), Color(0.65, 0.96, 0.98)))
	clean_button.pressed.connect(_toggle_cleaning)
	root.add_child(clean_button)
	var shop_button := Button.new()
	shop_button.text = "МАГАЗИН / ПРОДАЖА"
	shop_button.position = Vector2(-250, -174)
	shop_button.size = Vector2(226, 58)
	shop_button.anchor_left = 1.0
	shop_button.anchor_right = 1.0
	shop_button.anchor_top = 1.0
	shop_button.anchor_bottom = 1.0
	shop_button.add_theme_font_size_override("font_size", 15)
	shop_button.add_theme_color_override("font_color", Color(0.82, 0.94, 0.98))
	var shop_style := _panel_style(Color(0.045, 0.12, 0.17, 0.96), Color(0.25, 0.72, 0.82))
	shop_button.add_theme_stylebox_override("normal", shop_style)
	shop_button.add_theme_stylebox_override("hover", shop_style)
	shop_button.pressed.connect(_toggle_shop)
	root.add_child(shop_button)
	_build_shop(root)
	var save_button := Button.new()
	save_button.text = "СОХРАНИТЬ"
	save_button.position = Vector2(-148, 18)
	save_button.size = Vector2(128, 48)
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
	clean_button.text = "Ⅱ  ПАУЗА" if clean_mode else "▶  ОЧИСТКА"
	if clean_mode:
		_clean_nearby()
	_update_hud()

func _clean_nearby() -> void:
	var changed := false
	var chosen := -1
	var best_distance := INF
	for i in range(tiles.size()):
		if tiles[i]["clean"]:
			continue
		var tile_pos: Vector3 = tiles[i]["position"]
		var distance := Vector2(tile_pos.x - player.position.x, tile_pos.z - player.position.z).length()
		if distance <= clean_radius + TILE_SIZE * 0.45 and distance < best_distance:
			best_distance = distance
			chosen = i
	if chosen >= 0:
		tiles[chosen]["clean"] = true
		(tiles[chosen]["node"] as MeshInstance3D).material_override = mat_clean
		cleaned_count += 1
		dust_total += 3
		changed = true
	if changed:
		_update_hud()
		if shop_status:
			_refresh_shop()
		if cleaned_count >= tiles.size():
			hint_label.text = "СЕКТОР ОЧИЩЕН  •  Отличная работа, оператор!"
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
	var data := {"cleaned_count": cleaned_count, "dust_total": dust_total, "credits": credits, "upgrade_level": upgrade_level, "cleaned_tiles": cleaned_indices}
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
		upgrade_level = int(parsed.get("upgrade_level", 0))
		clean_radius = 5.0 + float(upgrade_level) * 1.5
		clean_interval = maxf(0.22 - float(upgrade_level) * 0.035, 0.09)
		var stored_tiles = parsed.get("cleaned_tiles", [])
		if stored_tiles is Array:
			saved_tiles = stored_tiles


func _add_world_boundaries() -> void:
	var wall_shape := BoxShape3D.new()
	var wall_material := _material(Color(0.12, 0.15, 0.19), 1.0)
	for side in [-1.0, 1.0]:
		for axis in [0, 1]:
			var wall := StaticBody3D.new()
			var visual := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			var shape := CollisionShape3D.new()
			var collision_box := BoxShape3D.new()
			if axis == 0:
				mesh.size = Vector3(2.0, 5.0, 190.0)
				collision_box.size = mesh.size
				wall.position = Vector3(side * 94.0, 2.0, 0.0)
			else:
				mesh.size = Vector3(190.0, 5.0, 2.0)
				collision_box.size = mesh.size
				wall.position = Vector3(0.0, 2.0, side * 94.0)
			visual.mesh = mesh
			visual.material_override = wall_material
			visual.visible = false
			wall.add_child(visual)
			shape.shape = collision_box
			wall.add_child(shape)
			add_child(wall)


func _build_shop(root: Control) -> void:
	shop_panel = PanelContainer.new()
	shop_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	shop_panel.position = Vector2(-220, -170)
	shop_panel.size = Vector2(440, 340)
	shop_panel.custom_minimum_size = Vector2(440, 340)
	shop_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.045, 0.075, 0.98), Color(0.22, 0.68, 0.78)))
	root.add_child(shop_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	shop_panel.add_child(box)
	var title := Label.new()
	title.text = "ЛУННАЯ БИРЖА / ОБОРУДОВАНИЕ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(0.55, 0.9, 0.96))
	box.add_child(title)
	shop_status = Label.new()
	shop_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_status.add_theme_font_size_override("font_size", 15)
	box.add_child(shop_status)
	var info := Label.new()
	info.text = "Сдайте собранную пыль и получите кредиты."
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", Color(0.7, 0.79, 0.87))
	box.add_child(info)
	sell_button = Button.new()
	sell_button.text = "ПРОДАТЬ ВСЮ ПЫЛЬ  •  1 u = 1 КРЕДИТ"
	sell_button.custom_minimum_size.y = 54
	sell_button.pressed.connect(_sell_dust)
	box.add_child(sell_button)
	upgrade_button = Button.new()
	upgrade_button.custom_minimum_size.y = 54
	upgrade_button.pressed.connect(_buy_upgrade)
	box.add_child(upgrade_button)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ"
	close_button.custom_minimum_size.y = 46
	close_button.pressed.connect(func(): shop_panel.visible = false)
	box.add_child(close_button)
	shop_panel.visible = false
	_refresh_shop()


func _toggle_shop() -> void:
	shop_panel.visible = not shop_panel.visible
	_refresh_shop()


func _refresh_shop() -> void:
	if shop_status == null:
		return
	shop_status.text = "Пыль: %d u     Кредиты: %d" % [dust_total, credits]
	var cost := 40 + upgrade_level * 60
	upgrade_button.text = "УЛУЧШИТЬ ПЫЛЕСОС  •  %d КРЕДИТОВ  •  УР. %d/5" % [cost, upgrade_level]
	upgrade_button.disabled = upgrade_level >= 5 or credits < cost
	sell_button.disabled = dust_total <= 0


func _sell_dust() -> void:
	if dust_total <= 0:
		shop_status.text = "На складе пока нет пыли для продажи."
		return
	var sold := dust_total
	dust_total = 0
	credits += sold
	_save_progress()
	_update_hud()
	_refresh_shop()
	shop_status.text = "Продано %d u пыли. Начислено %d кредитов." % [sold, sold]


func _buy_upgrade() -> void:
	if upgrade_level >= 5:
		shop_status.text = "Оборудование уже улучшено до максимума."
		return
	var cost := 40 + upgrade_level * 60
	if credits < cost:
		shop_status.text = "Недостаточно кредитов для покупки."
		return
	credits -= cost
	upgrade_level += 1
	clean_radius = 5.0 + float(upgrade_level) * 1.5
	clean_interval = maxf(0.22 - float(upgrade_level) * 0.035, 0.09)
	if clean_field:
		var field_mesh := clean_field.mesh as CylinderMesh
		field_mesh.top_radius = clean_radius
		field_mesh.bottom_radius = clean_radius
	_save_progress()
	_update_hud()
	_refresh_shop()
	shop_status.text = "Улучшение установлено. Радиус уборки: %.1f м." % clean_radius


func _add_world_boundaries() -> void:
	var wall_material := _material(Color(0.12, 0.15, 0.19), 1.0)
	for side in [-1.0, 1.0]:
		for axis in [0, 1]:
			var wall := StaticBody3D.new()
			var visual := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			var shape := CollisionShape3D.new()
			var collision_box := BoxShape3D.new()
			if axis == 0:
				mesh.size = Vector3(2.0, 5.0, 190.0)
				collision_box.size = mesh.size
				wall.position = Vector3(side * 94.0, 2.0, 0.0)
			else:
				mesh.size = Vector3(190.0, 5.0, 2.0)
				collision_box.size = mesh.size
				wall.position = Vector3(0.0, 2.0, side * 94.0)
			visual.mesh = mesh
			visual.material_override = wall_material
			visual.visible = false
			wall.add_child(visual)
			shape.shape = collision_box
			wall.add_child(shape)
			add_child(wall)


func _build_shop(root: Control) -> void:
	shop_panel = PanelContainer.new()
	shop_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	shop_panel.position = Vector2(-220, -170)
	shop_panel.size = Vector2(440, 340)
	shop_panel.custom_minimum_size = Vector2(440, 340)
	shop_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.045, 0.075, 0.98), Color(0.22, 0.68, 0.78)))
	root.add_child(shop_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	shop_panel.add_child(box)
	var title := Label.new()
	title.text = "ЛУННАЯ БИРЖА / ОБОРУДОВАНИЕ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(0.55, 0.9, 0.96))
	box.add_child(title)
	shop_status = Label.new()
	shop_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_status.add_theme_font_size_override("font_size", 15)
	box.add_child(shop_status)
	var info := Label.new()
	info.text = "Сдайте собранную пыль и получите кредиты."
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 13)
	info.add_theme_color_override("font_color", Color(0.7, 0.79, 0.87))
	box.add_child(info)
	sell_button = Button.new()
	sell_button.text = "ПРОДАТЬ ВСЮ ПЫЛЬ  •  1 u = 1 КРЕДИТ"
	sell_button.custom_minimum_size.y = 54
	sell_button.pressed.connect(_sell_dust)
	box.add_child(sell_button)
	upgrade_button = Button.new()
	upgrade_button.custom_minimum_size.y = 54
	upgrade_button.pressed.connect(_buy_upgrade)
	box.add_child(upgrade_button)
	var close_button := Button.new()
	close_button.text = "ЗАКРЫТЬ"
	close_button.custom_minimum_size.y = 46
	close_button.pressed.connect(func(): shop_panel.visible = false)
	box.add_child(close_button)
	shop_panel.visible = false
	_refresh_shop()


func _toggle_shop() -> void:
	shop_panel.visible = not shop_panel.visible
	_refresh_shop()


func _refresh_shop() -> void:
	if shop_status == null:
		return
	shop_status.text = "Пыль: %d u     Кредиты: %d" % [dust_total, credits]
	var cost := 40 + upgrade_level * 60
	upgrade_button.text = "УЛУЧШИТЬ ПЫЛЕСОС  •  %d КРЕДИТОВ  •  УР. %d/5" % [cost, upgrade_level]
	upgrade_button.disabled = upgrade_level >= 5 or credits < cost
	sell_button.disabled = dust_total <= 0


func _sell_dust() -> void:
	if dust_total <= 0:
		shop_status.text = "На складе пока нет пыли для продажи."
		return
	var sold := dust_total
	dust_total = 0
	credits += sold
	_save_progress()
	_update_hud()
	_refresh_shop()
	shop_status.text = "Продано %d u пыли. Начислено %d кредитов." % [sold, sold]


func _buy_upgrade() -> void:
	if upgrade_level >= 5:
		shop_status.text = "Оборудование уже улучшено до максимума."
		return
	var cost := 40 + upgrade_level * 60
	if credits < cost:
		shop_status.text = "Недостаточно кредитов для покупки."
		return
	credits -= cost
	upgrade_level += 1
	clean_radius = 5.0 + float(upgrade_level) * 1.5
	clean_interval = maxf(0.22 - float(upgrade_level) * 0.035, 0.09)
	if clean_field:
		var field_mesh := clean_field.mesh as CylinderMesh
		field_mesh.top_radius = clean_radius
		field_mesh.bottom_radius = clean_radius
	_save_progress()
	_update_hud()
	_refresh_shop()
	shop_status.text = "Улучшение установлено. Радиус уборки: %.1f м." % clean_radius
