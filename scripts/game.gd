extends Node3D

const OCEAN_SHADER = preload("res://scripts/ocean.gdshader")
const ITEMS := ["Tahta", "Plastik", "Yaprak", "Halat", "Balik"]
const SLOT_COUNT := 15

var rng := RandomNumberGenerator.new()
var inventory: Dictionary = {}
var health := 100.0
var hunger := 82.0
var thirst := 76.0
var day_time := 0.28
var raft_level := 1
var fishing_active := false
var fishing_ready := false
var fishing_clock := 0.0
var fish_timer := 0.0
var joystick_vector := Vector2.ZERO
var dragging_joystick := false
var touch_origin := Vector2.ZERO
var ship_node: Node3D
var raft_node: Node3D
var player_node: CharacterBody3D
var camera_node: Camera3D
var hud: CanvasLayer
var status_label: Label
var inventory_label: Label
var inventory_grid: GridContainer
var inventory_slots: Array[Label] = []
var action_label: Label
var fishing_button: Button
var joystick_knob: Panel

func _ready() -> void:
	rng.randomize()
	_build_world()
	_build_player()
	_build_raft()
	_build_ship()
	_build_hud()
	_add_floating_supplies()
	_update_inventory_ui()
	_show_message("Firtinadan kurtuldun! Salinda hayatta kal.")

func _process(delta: float) -> void:
	_update_player(delta)
	_update_ocean_objects()
	_update_needs(delta)
	_update_day_night(delta)
	if fishing_active:
		fishing_clock += delta
		if not fishing_ready and fishing_clock >= fish_timer:
			fishing_ready = true
			action_label.text = "BALIK ISIRDI! SIMDI AL!"
			fishing_button.text = "AL!"
			fishing_button.modulate = Color(1.0, 0.78, 0.2)
		elif fishing_ready and fishing_clock > fish_timer + 2.8:
			_end_fishing(false)

func _build_world() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.015, 0.045, 0.10)
	sky_mat.sky_horizon_color = Color(0.18, 0.23, 0.28)
	sky_mat.ground_bottom_color = Color(0.025, 0.045, 0.06)
	sky_mat.ground_horizon_color = Color(0.12, 0.17, 0.20)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.50, 0.60)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.20, 0.28, 0.34)
	env.fog_density = 0.0018
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-34, -28, 0)
	sun.light_energy = 0.72
	sun.shadow_enabled = true
	add_child(sun)

	var ocean := MeshInstance3D.new()
	ocean.name = "Okyanus"
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	plane.subdivide_width = 180
	plane.subdivide_depth = 180
	ocean.mesh = plane
	var ocean_mat := ShaderMaterial.new()
	ocean_mat.shader = OCEAN_SHADER
	ocean.material_override = ocean_mat
	ocean.position.y = -0.7
	add_child(ocean)

	var rain := GPUParticles3D.new()
	rain.name = "Yagmur"
	rain.amount = 1800
	rain.lifetime = 1.6
	rain.visibility_aabb = AABB(Vector3(-35, -8, -35), Vector3(70, 35, 70))
	var rain_mesh := SphereMesh.new()
	rain_mesh.radius = 0.018
	rain_mesh.height = 0.12
	var rain_draw := StandardMaterial3D.new()
	rain_draw.albedo_color = Color(0.55, 0.72, 0.85, 0.55)
	rain_draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mesh.material = rain_draw
	rain.draw_pass_1 = rain_mesh
	var rain_process := ParticleProcessMaterial.new()
	rain_process.direction = Vector3(0.04, -1.0, 0.02)
	rain_process.spread = 5.0
	rain_process.initial_velocity_min = 17.0
	rain_process.initial_velocity_max = 25.0
	rain_process.gravity = Vector3(0, -2.0, 0)
	rain_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rain_process.emission_box_extents = Vector3(28, 12, 28)
	rain.process_material = rain_process
	rain.position = Vector3(0, 10, 0)
	rain.emitting = true
	add_child(rain)

func _build_player() -> void:
	player_node = CharacterBody3D.new()
	player_node.name = "Oyuncu"
	player_node.position = Vector3(0, 0.15, 0)
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.32
	capsule.height = 1.65
	body.mesh = capsule
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.78, 0.58, 0.36)
	body_mat.roughness = 0.82
	body.material_override = body_mat
	body.position.y = 0.82
	player_node.add_child(body)
	var shirt := MeshInstance3D.new()
	var shirt_mesh := BoxMesh.new()
	shirt_mesh.size = Vector3(0.66, 0.58, 0.38)
	shirt.mesh = shirt_mesh
	var shirt_mat := StandardMaterial3D.new()
	shirt_mat.albedo_color = Color(0.12, 0.30, 0.42)
	shirt.material_override = shirt_mat
	shirt.position.y = 1.05
	player_node.add_child(shirt)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.32
	shape.height = 1.65
	collision.shape = shape
	collision.position.y = 0.82
	player_node.add_child(collision)
	add_child(player_node)
	camera_node = Camera3D.new()
	camera_node.position = Vector3(0, 5.0, 8.5)
	camera_node.current = true
	player_node.add_child(camera_node)

func _build_raft() -> void:
	if is_instance_valid(raft_node):
		raft_node.queue_free()
	raft_node = Node3D.new()
	raft_node.name = "Sal"
	add_child(raft_node)
	for i in range(5):
		var log := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.22
		mesh.bottom_radius = 0.22
		mesh.height = 3.5
		mesh.radial_segments = 10
		log.mesh = mesh
		log.rotation_degrees.z = 90
		log.position = Vector3(0, -0.15 + float(i % 2) * 0.035, (float(i) - 2.0) * 0.43)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.34, 0.19, 0.09)
		mat.roughness = 0.95
		log.material_override = mat
		raft_node.add_child(log)
	for side in [-1.0, 1.0]:
		var beam := MeshInstance3D.new()
		var beam_mesh := BoxMesh.new()
		beam_mesh.size = Vector3(3.8, 0.18, 0.12)
		beam.mesh = beam_mesh
		beam.position = Vector3(0, 0.12, side * 1.12)
		var beam_mat := StandardMaterial3D.new()
		beam_mat.albedo_color = Color(0.23, 0.13, 0.07)
		beam.material_override = beam_mat
		raft_node.add_child(beam)
	if raft_level >= 2:
		for x in [-1.25, 1.25]:
			var post := MeshInstance3D.new()
			var post_mesh := BoxMesh.new()
			post_mesh.size = Vector3(0.12, 0.55, 0.12)
			post.mesh = post_mesh
			post.position = Vector3(x, 0.38, 0)
			var post_mat := StandardMaterial3D.new()
			post_mat.albedo_color = Color(0.42, 0.28, 0.14)
			post.material_override = post_mat
			raft_node.add_child(post)
	raft_node.position = Vector3.ZERO

func _build_ship() -> void:
	ship_node = Node3D.new()
	ship_node.name = "Batan_Gemi"
	ship_node.position = Vector3(-8, 1.2, -19)
	add_child(ship_node)
	var hull := MeshInstance3D.new()
	var hull_mesh := BoxMesh.new()
	hull_mesh.size = Vector3(12, 3.2, 4.5)
	hull.mesh = hull_mesh
	var hull_mat := StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.12, 0.16, 0.19)
	hull_mat.metallic = 0.25
	hull.material_override = hull_mat
	ship_node.add_child(hull)
	for deck in range(2):
		var cabin := MeshInstance3D.new()
		var cabin_mesh := BoxMesh.new()
		cabin_mesh.size = Vector3(5.0 - deck * 0.8, 1.5, 3.0 - deck * 0.4)
		cabin.mesh = cabin_mesh
		cabin.position = Vector3(0.2, 1.7 + deck * 1.2, 0)
		var cabin_mat := StandardMaterial3D.new()
		cabin_mat.albedo_color = Color(0.62, 0.64, 0.61)
		cabin.material_override = cabin_mat
		ship_node.add_child(cabin)
	var mast := MeshInstance3D.new()
	var mast_mesh := CylinderMesh.new()
	mast_mesh.top_radius = 0.10
	mast_mesh.bottom_radius = 0.16
	mast_mesh.height = 7.5
	mast.mesh = mast_mesh
	mast.position = Vector3(-1.5, 5.4, 0)
	var mast_mat := StandardMaterial3D.new()
	mast_mat.albedo_color = Color(0.22, 0.17, 0.12)
	mast.material_override = mast_mat
	ship_node.add_child(mast)
	get_tree().create_timer(12.0).timeout.connect(_sink_ship)

func _sink_ship() -> void:
	if is_instance_valid(ship_node):
		var tween := create_tween()
		tween.set_parallel(true)
		tween.tween_property(ship_node, "position:y", -8.0, 18.0).set_trans(Tween.TRANS_SINE)
		tween.tween_property(ship_node, "rotation:z", deg_to_rad(24.0), 18.0)
		_show_message("Gemi batıyor! Salda kal ve kaynak topla.")

func _add_floating_supplies() -> void:
	for i in range(18):
		var supply := _make_supply(ITEMS[rng.randi_range(0, 3)])
		supply.position = Vector3(rng.randf_range(-5.5, 5.5), 0.25, rng.randf_range(-5.5, 5.5))
		add_child(supply)

func _make_supply(item_name: String) -> Area3D:
	var area := Area3D.new()
	area.name = "Yuzeydeki_Kaynak"
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.0
	collision.shape = sphere
	area.add_child(collision)
	var visual := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.65, 0.35, 0.65)
	visual.mesh = box
	var mat := StandardMaterial3D.new()
	match item_name:
		"Tahta": mat.albedo_color = Color(0.42, 0.25, 0.12)
		"Plastik": mat.albedo_color = Color(0.78, 0.82, 0.76)
		"Yaprak": mat.albedo_color = Color(0.20, 0.42, 0.19)
		_: mat.albedo_color = Color(0.55, 0.55, 0.58)
	visual.material_override = mat
	area.add_child(visual)
	area.set_meta("item", item_name)
	area.body_entered.connect(_on_supply_body_entered.bind(area))
	return area

func _on_supply_body_entered(body: Node3D, supply: Area3D) -> void:
	if body != player_node or not is_instance_valid(supply):
		return
	var item_name := str(supply.get_meta("item", "Tahta"))
	_add_item(item_name, 1)
	_show_message("%s toplandı!" % item_name)
	supply.queue_free()
	var replacement := _make_supply(ITEMS[rng.randi_range(0, 3)])
	replacement.position = Vector3(rng.randf_range(-5.5, 5.5), 0.25, rng.randf_range(-5.5, 5.5))
	add_child(replacement)

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(root)
	var top := PanelContainer.new()
	top.position = Vector2(18, 16)
	top.custom_minimum_size = Vector2(350, 205)
	root.add_child(top)
	var top_box := VBoxContainer.new()
	top.add_child(top_box)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 18)
	top_box.add_child(status_label)
	inventory_label = Label.new()
	inventory_label.add_theme_font_size_override("font_size", 15)
	top_box.add_child(inventory_label)
	inventory_grid = GridContainer.new()
	inventory_grid.columns = 5
	inventory_grid.add_theme_constant_override("h_separation", 5)
	inventory_grid.add_theme_constant_override("v_separation", 4)
	top_box.add_child(inventory_grid)
	for slot_index in range(SLOT_COUNT):
		var slot := Label.new()
		slot.text = "[ boş ]"
		slot.custom_minimum_size = Vector2(62, 22)
		slot.add_theme_font_size_override("font_size", 12)
		inventory_grid.add_child(slot)
		inventory_slots.append(slot)
	var hint := Label.new()
	hint.text = "WASD / Joystick: Hareket"
	top_box.add_child(hint)
	action_label = Label.new()
	action_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	action_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	action_label.position.y = 145
	action_label.add_theme_font_size_override("font_size", 22)
	root.add_child(action_label)
	var bottom := HBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	bottom.position = Vector2(-470, -92)
	bottom.add_theme_constant_override("separation", 8)
	root.add_child(bottom)
	fishing_button = _make_button("BALIK TUT", Vector2(120, 58))
	fishing_button.pressed.connect(_on_fishing_pressed)
	bottom.add_child(fishing_button)
	var eat_button := _make_button("YE / İÇ", Vector2(100, 58))
	eat_button.pressed.connect(_eat_food)
	bottom.add_child(eat_button)
	var craft_button := _make_button("SALI GELİŞTİR", Vector2(150, 58))
	craft_button.pressed.connect(_craft_raft)
	bottom.add_child(craft_button)
	var base := Panel.new()
	base.position = Vector2(28, -190)
	base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	base.size = Vector2(150, 150)
	base.modulate = Color(0.65, 0.78, 0.9, 0.35)
	root.add_child(base)
	joystick_knob = Panel.new()
	joystick_knob.position = Vector2(74, -116)
	joystick_knob.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick_knob.size = Vector2(58, 58)
	joystick_knob.modulate = Color(0.88, 0.94, 1.0, 0.8)
	root.add_child(joystick_knob)

func _make_button(caption: String, button_size: Vector2) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = button_size
	button.add_theme_font_size_override("font_size", 17)
	return button

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and event.position.x < 220 and event.position.y > get_viewport().get_visible_rect().size.y - 220:
			dragging_joystick = true
			touch_origin = event.position
			_update_joystick(event.position)
		elif not event.pressed:
			dragging_joystick = false
			joystick_vector = Vector2.ZERO
			if is_instance_valid(joystick_knob):
				joystick_knob.position = Vector2(74, -116)
	elif event is InputEventScreenDrag and dragging_joystick:
		_update_joystick(event.position)

func _update_joystick(screen_pos: Vector2) -> void:
	joystick_vector = (screen_pos - touch_origin).limit_length(55.0) / 55.0
	if is_instance_valid(joystick_knob):
		joystick_knob.position = Vector2(74, -116) + joystick_vector * 42.0

func _update_player(delta: float) -> void:
	if not is_instance_valid(player_node):
		return
	var keyboard := Vector2(Input.get_action_strength("move_right") - Input.get_action_strength("move_left"), Input.get_action_strength("move_back") - Input.get_action_strength("move_forward"))
	var direction := keyboard if keyboard.length() > 0.1 else joystick_vector
	if direction.length() > 0.08:
		var move := Vector3(direction.x, 0, direction.y).normalized()
		player_node.position += move * 4.2 * delta
		player_node.rotation.y = lerp_angle(player_node.rotation.y, atan2(move.x, move.z), delta * 8.0)
	player_node.position.x = clampf(player_node.position.x, -6.0, 6.0)
	player_node.position.z = clampf(player_node.position.z, -6.0, 6.0)
	player_node.position.y = 0.12 + sin(Time.get_ticks_msec() * 0.0018) * 0.045
	if is_instance_valid(camera_node):
		camera_node.position = Vector3(0, 5.0, 8.5)
		camera_node.look_at(player_node.global_position + Vector3(0, 0.5, 0), Vector3.UP)

func _update_ocean_objects() -> void:
	if is_instance_valid(raft_node):
		raft_node.rotation.z = sin(Time.get_ticks_msec() * 0.0008) * 0.035
		raft_node.rotation.x = cos(Time.get_ticks_msec() * 0.0007) * 0.025

func _update_needs(delta: float) -> void:
	hunger = maxf(0.0, hunger - delta * 0.16)
	thirst = maxf(0.0, thirst - delta * 0.24)
	if hunger <= 0.0 or thirst <= 0.0:
		health = maxf(0.0, health - delta * 1.5)
	status_label.text = "CAN %.0f  |  AÇLIK %.0f  |  SUSUZLUK %.0f" % [health, hunger, thirst]
	if health <= 0.0:
		action_label.text = "Hayatta kalamadın. Oyunu yeniden başlat."

func _update_day_night(delta: float) -> void:
	day_time = fposmod(day_time + delta * 0.0007, 1.0)
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.light_energy = 0.22 + (sin(day_time * TAU - PI * 0.5) + 1.0) * 0.36
		sun.rotation_degrees.x = -25.0 - sin(day_time * TAU) * 28.0

func _add_item(item_name: String, amount: int) -> void:
	var total := 0
	for value in inventory.values():
		total += int(value)
	if total >= SLOT_COUNT:
		_show_message("Envanter dolu!")
		return
	inventory[item_name] = int(inventory.get(item_name, 0)) + amount
	_update_inventory_ui()

func _update_inventory_ui() -> void:
	var total := 0
	var parts: Array[String] = []
	var slot_items: Array[String] = []
	for key in inventory.keys():
		var count := int(inventory[key])
		total += count
		parts.append("%s x%d" % [str(key), count])
		for unit in range(count):
			slot_items.append(str(key))
	inventory_label.text = "ENVANTER %d/%d  |  %s" % [total, SLOT_COUNT, "  ".join(parts)]
	for i in range(inventory_slots.size()):
		inventory_slots[i].text = slot_items[i] if i < slot_items.size() else "[ boş ]"

func _on_fishing_pressed() -> void:
	if fishing_active:
		if fishing_ready:
			_add_item("Balik", 1)
			_end_fishing(true)
		else:
			_show_message("Henüz ısırmadı, bekle!")
		return
	fishing_active = true
	fishing_ready = false
	fishing_clock = 0.0
	fish_timer = rng.randf_range(2.5, 6.0)
	fishing_button.text = "BEKLE..."
	action_label.text = "Oltan suyun altında... balığın gelmesini bekle."

func _end_fishing(success: bool) -> void:
	fishing_active = false
	fishing_ready = false
	fishing_clock = 0.0
	fishing_button.text = "BALIK TUT"
	fishing_button.modulate = Color.WHITE
	if success:
		_show_message("Balık yakaladın! +1")
	else:
		_show_message("Balık kaçtı. Tekrar deneyebilirsin.")

func _eat_food() -> void:
	if int(inventory.get("Balik", 0)) > 0:
		inventory["Balik"] = int(inventory["Balik"]) - 1
		hunger = minf(100.0, hunger + 28.0)
		thirst = minf(100.0, thirst + 4.0)
		_show_message("Balık yedin. Açlığın azaldı.")
		_update_inventory_ui()
	else:
		thirst = minf(100.0, thirst + 8.0)
		_show_message("Temiz su bulmalısın. Deniz suyu içilemez.")

func _craft_raft() -> void:
	if raft_level >= 3:
		_show_message("Salın en yüksek seviyede!")
		return
	if int(inventory.get("Tahta", 0)) < 5 or int(inventory.get("Halat", 0)) < 2:
		_show_message("Gerekli: 5 Tahta ve 2 Halat. Yüzen kaynakları topla.")
		return
	inventory["Tahta"] = int(inventory["Tahta"]) - 5
	inventory["Halat"] = int(inventory["Halat"]) - 2
	raft_level += 1
	_build_raft()
	_update_inventory_ui()
	_show_message("Sal seviyesi %d oldu!" % raft_level)

func _show_message(message: String) -> void:
	if is_instance_valid(action_label):
		action_label.text = message
