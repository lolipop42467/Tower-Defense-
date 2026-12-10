extends Node2D

@export var mob_scene: PackedScene
@export var tower_scene: PackedScene

@export_group("Game Balance")
@export var base_spin_cost: int = 50
@export var spin_cost_increase_per_round: int = 15
@export var path_clearance: float = 70.0
@export var tower_spacing: float = 48.0
@export var starting_coins: int = 100
@export var starting_lives: int = 10

@export_group("Troop Images")
@export var scout_image: Texture2D
@export var ninja_image: Texture2D
@export var brute_image: Texture2D
@export var sniper_image: Texture2D
@export var ruler_image: Texture2D

@export_group("Mob Images")
@export var basic_mob_image: Texture2D
@export var runner_mob_image: Texture2D
@export var tank_mob_image: Texture2D
@export var boss_mob_image: Texture2D
@export var splitter_mob_image: Texture2D

const TROOP_WEIGHTS: Array[int] = [5500, 2500, 1200, 799, 1]

var troop_options: Array[Dictionary] = []

var coins: int
var lives: int
var wave_number: int = 0
var active_mobs: int = 0

var intermission: bool = true
var spawning_wave: bool = false
var spinning: bool = false
var dragging_troop: bool = false
var ruler_secret_used: bool = false
var ruler_waiting_to_place: bool = false
var secret_corner_clicks: int = 0

var pending_troop: Dictionary = {}
var placed_tower_positions: Array[Vector2] = []
var selected_troop: Node2D = null
var rounds_with_spin: int = 0
var spin_used_this_round: bool = false

@onready var path: Path2D = $Path2D
@onready var hud_box: VBoxContainer = $HUD/VBoxContainer
@onready var coin_label: Label = $HUD/VBoxContainer/CoinLabel
@onready var lives_label: Label = $HUD/VBoxContainer/LivesLabel
@onready var spin_button: Button = $HUD/VBoxContainer/SpinButton
@onready var result_label: Label = $HUD/VBoxContainer/ResultLabel
@onready var place_button: Button = $HUD/VBoxContainer/PlaceTroopButton
@onready var next_wave_button: Button = $HUD/VBoxContainer/NextWaveButton
@onready var sell_button: Button = $HUD/VBoxContainer/SellTroopButton
@onready var roulette_display: Control = $HUD/VBoxContainer/RouletteDisplay
@onready var wheel: Control = $HUD/VBoxContainer/RouletteDisplay/Wheel
@onready var pointer: Control = $HUD/VBoxContainer/RouletteDisplay/Pointer
@onready var range_overlay: Control = $HUD/RangeOverlay
@onready var speed_2x_button: Button = $HUD/VBoxContainer/Speed2xButton
@onready var speed_4x_button: Button = $HUD/VBoxContainer/Speed4xButton

func _ready() -> void:
	randomize()
	coins = starting_coins
	lives = starting_lives

	_build_troop_options()
	_layout_hud()

	spin_button.pressed.connect(_spin_for_troop)
	place_button.button_down.connect(_begin_placing_troop)
	next_wave_button.pressed.connect(_start_next_wave)
	sell_button.pressed.connect(_sell_selected_troop)
	speed_2x_button.pressed.connect(_set_game_speed.bind(2.0))
	speed_4x_button.pressed.connect(_set_game_speed.bind(4.0))

	result_label.text = "Spin or start the next wave."
	_update_hud()
func _set_game_speed(speed: float) -> void:
	Engine.time_scale = speed

func _build_troop_options() -> void:
	troop_options = [
		{
			"name": "Scout",
			"damage": 12,
			"fire_interval": 0.8,
			"attack_range": 135.0,
			"color": Color(0.4, 0.8, 1.0),
			"texture": scout_image,
			"shuriken": false
		},
		{
			"name": "Ninja",
			"damage": 8,
			"fire_interval": 0.45,
			"attack_range": 180.0,
			"color": Color(0.5, 1.0, 0.6),
			"texture": ninja_image,
			"shuriken": true
		},
		{
			"name": "Brute",
			"damage": 65,
			"fire_interval": 1.8,
			"attack_range": 115.0,
			"color": Color(1.0, 0.45, 0.3),
			"texture": brute_image,
			"shuriken": false
		},
		{
			"name": "Sniper",
			"damage": 42,
			"fire_interval": 1.4,
			"attack_range": 420.0,
			"color": Color(0.65, 0.45, 1.0),
			"texture": sniper_image,
			"shuriken": false
		},
		{
			"name": "The Ruler",
			"damage": 999999,
			"fire_interval": 0.15,
			"attack_range": 10000.0,
			"color": Color(1.0, 0.85, 0.1),
			"texture": ruler_image,
			"shuriken": false
		}
	]

func _layout_hud() -> void:
	hud_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	hud_box.position = Vector2(680.0, 20.0)
	hud_box.size = Vector2(380.0, 900.0)

	roulette_display.custom_minimum_size = Vector2(380.0, 250.0)
	wheel.position = Vector2(80.0, 15.0)
	wheel.size = Vector2(220.0, 220.0)
	wheel.z_index = 0

	pointer.position = Vector2(178.0, 0.0)
	pointer.size = Vector2(24.0, 24.0)
	pointer.z_index = 10

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index != MOUSE_BUTTON_LEFT:
			return

		if event.pressed:
			if event.position.x <= 70.0 and event.position.y <= 70.0:
				_handle_secret_corner_click()
				return

			if get_viewport().gui_get_hovered_control() != null:
				return

			if not dragging_troop:
				var mouse_position := get_global_mouse_position()

				if _try_collect_coin(mouse_position):
					return

				_select_troop_at(mouse_position)
		elif dragging_troop:
			dragging_troop = false
			_try_place_troop()
			queue_redraw()

	elif event is InputEventKey and dragging_troop:
		if event.pressed and event.keycode == KEY_ESCAPE:
			dragging_troop = false
			queue_redraw()

func _handle_secret_corner_click() -> void:
	if ruler_secret_used:
		return

	secret_corner_clicks += 1
	result_label.text = "Secret clicks: %d/3" % secret_corner_clicks

	if secret_corner_clicks < 3:
		return

	ruler_secret_used = true

	if pending_troop.is_empty():
		pending_troop = troop_options[4].duplicate()
		pending_troop["paid_cost"] = 0
		result_label.text = "The Ruler is ready to place."
	else:
		ruler_waiting_to_place = true
		result_label.text = "Place your troop, then The Ruler is ready."

	_update_hud()

func _current_spin_cost() -> int:
	return base_spin_cost + rounds_with_spin * spin_cost_increase_per_round

func _spin_for_troop() -> void:
	if not intermission or spinning:
		return

	if not pending_troop.is_empty():
		result_label.text = "Place your troop before spinning again."
		return

	var cost := _current_spin_cost()
	if coins < cost:
		result_label.text = "Not enough coins to spin."
		return

	spinning = true
	coins -= cost
	result_label.text = "Spinning..."
	_update_hud()

	var winning_index := _pick_weighted_troop_index()
	await wheel.call("spin_to", winning_index)

	pending_troop = troop_options[winning_index].duplicate()
	pending_troop["paid_cost"] = cost
	result_label.text = "You won: " + str(pending_troop["name"])
	spin_used_this_round = true

	spinning = false
	_update_hud()

func _pick_weighted_troop_index() -> int:
	var total_weight := 0

	for weight in TROOP_WEIGHTS:
		total_weight += weight

	var roll := randi_range(1, total_weight)
	var accumulated := 0

	for i in range(TROOP_WEIGHTS.size()):
		accumulated += TROOP_WEIGHTS[i]
		if roll <= accumulated:
			return i

	return 0

func _begin_placing_troop() -> void:
	if intermission and not pending_troop.is_empty():
		dragging_troop = true
		queue_redraw()

func _try_place_troop() -> void:
	if tower_scene == null:
		push_error("Assign tower_scene to tower.tscn on Main.")
		return

	if pending_troop.is_empty():
		return

	var place_position := get_global_mouse_position()

	if not _is_valid_placement(place_position):
		result_label.text = "That is outside the play area or blocked."
		return

	var troop = tower_scene.instantiate()
	troop.troop_name = pending_troop["name"]
	troop.damage = pending_troop["damage"]
	troop.fire_interval = pending_troop["fire_interval"]
	troop.attack_range = pending_troop["attack_range"]
	troop.troop_color = pending_troop["color"]
	troop.troop_texture = pending_troop["texture"]
	troop.uses_shuriken = pending_troop["shuriken"]
	troop.purchase_price = int(pending_troop.get("paid_cost", 0))

	add_child(troop)
	troop.global_position = place_position
	placed_tower_positions.append(place_position)

	var placed_name: String = pending_troop["name"]
	pending_troop.clear()
	dragging_troop = false

	if ruler_waiting_to_place:
		ruler_waiting_to_place = false
		pending_troop = troop_options[4].duplicate()
		pending_troop["paid_cost"] = 0
		result_label.text = placed_name + " placed. The Ruler is ready."
	else:
		result_label.text = placed_name + " placed."

	_update_hud()
	queue_redraw()

func _is_valid_placement(place_position: Vector2) -> bool:
	var viewport_size := get_viewport_rect().size
	var canvas_transform := get_viewport().get_canvas_transform()
	var screen_position: Vector2 = canvas_transform * place_position
	var field_width := viewport_size.x * 0.316
	var play_area := Rect2(Vector2.ZERO, Vector2(field_width, viewport_size.y))

	if not play_area.has_point(screen_position):
		return false

	if get_viewport().gui_get_hovered_control() != null:
		return false

	if path.curve == null:
		return false

	var local_position := path.to_local(place_position)
	var closest_point := path.curve.get_closest_point(local_position)
	var closest_global_point := path.to_global(closest_point)

	if place_position.distance_to(closest_global_point) < path_clearance:
		return false

	for tower_position in placed_tower_positions:
		if place_position.distance_to(tower_position) < tower_spacing:
			return false

	return true

func _try_collect_coin(world_position: Vector2) -> bool:
	var closest_coin: Node2D = null
	var closest_distance := 35.0

	for node in get_tree().get_nodes_in_group("coin_drops"):
		if not is_instance_valid(node) or not node is Node2D:
			continue

		var coin := node as Node2D
		var distance := coin.global_position.distance_to(world_position)

		if distance <= closest_distance:
			closest_distance = distance
			closest_coin = coin

	if closest_coin == null:
		return false

	closest_coin.call("collect")
	return true

func _spawn_coin_drop(amount: int, drop_position: Vector2) -> void:
	var coin = preload("res://coin_drop.gd").new()
	coin.amount = amount
	coin.collected.connect(_on_coin_collected)
	add_child(coin)
	coin.global_position = drop_position

func _on_coin_collected(amount: int) -> void:
	coins += amount
	result_label.text = "Collected %d coins." % amount
	_update_hud()

func _select_troop_at(world_position: Vector2) -> void:
	selected_troop = null
	var closest_distance := 48.0

	for node in get_tree().get_nodes_in_group("troops"):
		if not is_instance_valid(node) or not node is Node2D:
			continue

		var troop := node as Node2D
		var distance := troop.global_position.distance_to(world_position)

		if distance < closest_distance:
			closest_distance = distance
			selected_troop = troop

	_update_range_overlay()
	_update_hud()

func _update_range_overlay() -> void:
	if not is_instance_valid(selected_troop):
		range_overlay.call("hide_range")
		return

	var troop_range := float(selected_troop.get("attack_range"))
	var canvas_transform := get_viewport().get_canvas_transform()
	var screen_position: Vector2 = canvas_transform * selected_troop.global_position
	var screen_radius := canvas_transform.basis_xform(Vector2(troop_range, 0.0)).length()

	range_overlay.call("show_range", screen_position, screen_radius)

func _sell_selected_troop() -> void:
	if not is_instance_valid(selected_troop):
		return

	var paid_price := int(selected_troop.get("purchase_price"))
	var refund := floori(float(paid_price) * 0.75)
	var troop_position := selected_troop.global_position

	coins += refund
	placed_tower_positions.erase(troop_position)
	selected_troop.queue_free()
	selected_troop = null

	range_overlay.call("hide_range")
	result_label.text = "Troop sold for %d coins." % refund
	_update_hud()

func _process(_delta: float) -> void:
	if is_instance_valid(selected_troop):
		_update_range_overlay()

	if dragging_troop:
		queue_redraw()

func _draw() -> void:
	if not dragging_troop:
		return

	var mouse_position := get_global_mouse_position()
	var preview_color := Color.GREEN if _is_valid_placement(mouse_position) else Color.RED
	preview_color.a = 0.45
	draw_circle(to_local(mouse_position), tower_spacing / 2.0, preview_color)

func _start_next_wave() -> void:
	if not intermission or lives <= 0 or not pending_troop.is_empty():
		return
	if spin_used_this_round:
		rounds_with_spin += 1
		spin_used_this_round = false
	wave_number += 1
	intermission = false
	spawning_wave = true
	result_label.text = "Wave %d starting." % wave_number
	_update_hud()

	await _spawn_wave()

	spawning_wave = false
	_check_wave_finished()

func _spawn_wave() -> void:
	var mob_count := mini(5 + wave_number * 2, 30)

	for i in range(mob_count):
		if lives <= 0:
			return

		var type_name := _choose_mob_type(wave_number)

		if wave_number >= 5 and wave_number % 5 == 0 and i == 0:
			type_name = "Boss"

		_spawn_mob(type_name, 0.0, 0)
		await get_tree().create_timer(0.8).timeout

func _choose_mob_type(wave: int) -> String:
	var names: Array[String] = ["Basic"]
	var weights: Array[int] = [100]

	if wave >= 2:
		names = ["Basic", "Runner"]
		weights = [70, 30]

	if wave >= 3:
		names = ["Basic", "Runner", "Tank"]
		weights = [50, 30, 20]

	if wave >= 4:
		names = ["Basic", "Runner", "Tank"]
		weights = [35, 35, 30]

	if wave >= 5:
		names.append("Boss")
		weights.append(10)

	if wave >= 6:
		names.append("Splitter")
		weights.append(20)

	var total := 0
	for weight in weights:
		total += weight

	var roll := randi_range(1, total)
	var accumulated := 0

	for i in range(weights.size()):
		accumulated += weights[i]
		if roll <= accumulated:
			return names[i]

	return "Basic"

func _mob_texture_for(type_name: String) -> Texture2D:
	match type_name:
		"Basic":
			return basic_mob_image
		"Runner":
			return runner_mob_image
		"Tank":
			return tank_mob_image
		"Boss":
			return boss_mob_image
		"Splitter":
			return splitter_mob_image
		_:
			return null

func _spawn_mob(type_name: String, start_progress: float, split_depth: int) -> void:
	if mob_scene == null:
		push_error("Assign mob_scene to mob.tscn on Main.")
		return

	var mob = mob_scene.instantiate()
	mob.configure(
		type_name,
		start_progress,
		split_depth,
		_mob_texture_for(type_name)
	)
	mob.died.connect(_on_mob_died)
	mob.reached_end.connect(_on_mob_reached_end)
	mob.split_requested.connect(_on_mob_split_requested)
	mob.freeze_troops_requested.connect(_on_mob_freeze_troops_requested)

	path.add_child(mob)
	active_mobs += 1

func _on_mob_died(drop_amount: int, drop_position: Vector2) -> void:
	_spawn_coin_drop(drop_amount, drop_position)
	active_mobs = maxi(0, active_mobs - 1)
	_update_hud()
	_check_wave_finished()

func _on_mob_reached_end() -> void:
	lives -= 1
	active_mobs = maxi(0, active_mobs - 1)

	if lives <= 0:
		intermission = false
		spawning_wave = false
		result_label.text = "Game Over"

	_update_hud()
	_check_wave_finished()

func _on_mob_split_requested(progress_value: float, next_depth: int) -> void:
	_spawn_mob("Splitter", progress_value, next_depth)
	_spawn_mob("Splitter", progress_value, next_depth)

func _on_mob_freeze_troops_requested(
	center: Vector2,
	radius: float,
	duration: float
) -> void:
	for troop in get_tree().get_nodes_in_group("troops"):
		if is_instance_valid(troop):
			if troop.global_position.distance_to(center) <= radius:
				troop.apply_freeze(duration)

func _check_wave_finished() -> void:
	if lives > 0 and not spawning_wave and active_mobs == 0:
		intermission = true
		result_label.text = "Wave %d cleared. Spin or start the next wave." % wave_number
		_update_hud()

func _update_hud() -> void:
	coin_label.text = "Coins: %d" % coins
	lives_label.text = "Lives: %d | Wave: %d" % [lives, wave_number]
	spin_button.text = "Spin (%d coins)" % _current_spin_cost()

	spin_button.disabled = (
		not intermission
		or spinning
		or coins < _current_spin_cost()
		or not pending_troop.is_empty()
		or lives <= 0
	)

	place_button.disabled = (
		not intermission
		or pending_troop.is_empty()
		or spinning
		or lives <= 0
	)

	next_wave_button.disabled = (
		not intermission
		or spawning_wave
		or lives <= 0
		or not pending_troop.is_empty()
	)

	sell_button.visible = is_instance_valid(selected_troop)
	sell_button.disabled = not is_instance_valid(selected_troop)
