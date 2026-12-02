
extends Node2D

@export var mob_scene: PackedScene
@export var tower_scene: PackedScene

@export var spin_cost: int = 25
@export var path_clearance: float = 70.0
@export var tower_spacing: float = 48.0
@export var starting_coins: int = 100
@export var starting_lives: int = 10

var coins: int
var lives: int
var wave_number: int = 0

var spinning := false
var dragging_troop := false
var pending_troop: Dictionary = {}
var placed_tower_positions: Array[Vector2] = []

var corner_clicks := 0
var ruler_claimed := false
var ruler_waiting_to_place := false

const TROOP_WEIGHTS: Array[int] = [
	5500,
	2500,
	1200,
	799,
	1
]

var troop_options: Array[Dictionary] = [
	{
		"name": "Scout",
		"damage": 12,
		"fire_interval": 0.8,
		"attack_range": 135.0,
		"color": Color(0.4, 0.8, 1.0),
		"shuriken": false
	},
	{
		"name": "Ninja",
		"damage": 8,
		"fire_interval": 0.45,
		"attack_range": 180.0,
		"color": Color(0.5, 1.0, 0.6),
		"shuriken": true
	},
	{
		"name": "Brute",
		"damage": 65,
		"fire_interval": 1.8,
		"attack_range": 115.0,
		"color": Color(1.0, 0.45, 0.3),
		"shuriken": false
	},
	{
		"name": "Sniper",
		"damage": 42,
		"fire_interval": 1.4,
		"attack_range": 420.0,
		"color": Color(0.65, 0.45, 1.0),
		"shuriken": false
	},
	{
		"name": "The Ruler",
		"damage": 999999,
		"fire_interval": 0.15,
		"attack_range": 10000.0,
		"color": Color(1.0, 0.85, 0.1),
		"shuriken": false
	}
]

@onready var path: Path2D = $Path2D
@onready var coin_label: Label = $HUD/VBoxContainer/CoinLabel
@onready var lives_label: Label = $HUD/VBoxContainer/LivesLabel
@onready var spin_button: Button = $HUD/VBoxContainer/SpinButton
@onready var result_label: Label = $HUD/VBoxContainer/ResultLabel
@onready var place_button: Button = $HUD/VBoxContainer/PlaceTroopButton
@onready var wheel: Control = $HUD/VBoxContainer/RouletteDisplay/Wheel

func _ready() -> void:
	randomize()
	coins = starting_coins
	lives = starting_lives

	spin_button.pressed.connect(_spin_for_troop)
	place_button.button_down.connect(_begin_placing_troop)

	place_button.disabled = true
	result_label.text = "Spin to win a troop"
	_update_hud()

	call_deferred("_run_wave_loop")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton \
	and event.button_index == MOUSE_BUTTON_LEFT \
	and event.pressed:
		if event.position.x <= 70.0 and event.position.y <= 70.0:
			_handle_secret_corner_click()
			return

	if not dragging_troop:
		return

	if event is InputEventKey:
		if event.pressed and event.keycode == KEY_ESCAPE:
			dragging_troop = false
			queue_redraw()
		return

	if event is InputEventMouseButton \
	and event.button_index == MOUSE_BUTTON_LEFT \
	and not event.pressed:
		dragging_troop = false
		_try_place_troop()
		queue_redraw()

func _handle_secret_corner_click() -> void:
	if ruler_claimed:
		return

	corner_clicks += 1
	result_label.text = "Secret clicks: %d/3" % corner_clicks

	if corner_clicks < 3:
		return

	ruler_claimed = true
	corner_clicks = 0

	if pending_troop.is_empty():
		pending_troop = troop_options[4].duplicate()
		place_button.disabled = false
		result_label.text = "Secret unlocked: The Ruler!"
	else:
		ruler_waiting_to_place = true
		result_label.text = "The Ruler is unlocked! Place your current troop first."

func _spin_for_troop() -> void:
	if spinning:
		return

	if not pending_troop.is_empty():
		result_label.text = "Place your won troop before spinning again."
		return

	if coins < spin_cost:
		result_label.text = "Not enough coins."
		return

	spinning = true
	coins -= spin_cost
	spin_button.disabled = true
	place_button.disabled = true
	result_label.text = "Spinning..."
	_update_hud()

	var winning_index := _pick_weighted_troop_index()
	await wheel.call("spin_to", winning_index)

	pending_troop = troop_options[winning_index].duplicate()
	result_label.text = "You won: " + str(pending_troop["name"])

	spinning = false
	spin_button.disabled = false
	place_button.disabled = false
	_update_hud()

func _pick_weighted_troop_index() -> int:
	var total_weight := 0
	for weight in TROOP_WEIGHTS:
		total_weight += weight

	var roll := randi_range(1, total_weight)
	var running_total := 0

	for i in range(TROOP_WEIGHTS.size()):
		running_total += TROOP_WEIGHTS[i]
		if roll <= running_total:
			return i

	return 0

func _begin_placing_troop() -> void:
	if not pending_troop.is_empty():
		dragging_troop = true
		queue_redraw()

func _try_place_troop() -> void:
	if tower_scene == null:
		push_error("Assign tower_scene to tower.tscn on the Main node.")
		return

	var place_position := get_global_mouse_position()

	if not _is_valid_placement(place_position):
		result_label.text = "Too close to the path or another troop."
		return

	var troop = tower_scene.instantiate()
	troop.troop_name = pending_troop["name"]
	troop.damage = pending_troop["damage"]
	troop.fire_interval = pending_troop["fire_interval"]
	troop.attack_range = pending_troop["attack_range"]
	troop.troop_color = pending_troop["color"]
	troop.uses_shuriken = pending_troop["shuriken"]

	add_child(troop)
	troop.global_position = place_position

	placed_tower_positions.append(place_position)
	var troop_name: String = pending_troop["name"]
	pending_troop.clear()
	dragging_troop = false

	if ruler_waiting_to_place:
		ruler_waiting_to_place = false
		pending_troop = troop_options[4].duplicate()
		place_button.disabled = false
		result_label.text = troop_name + " placed. The Ruler is ready!"
	else:
		place_button.disabled = true
		result_label.text = troop_name + " placed!"

	queue_redraw()

func _is_valid_placement(place_position: Vector2) -> bool:
	if path.curve == null:
		return false

	var local_position := path.to_local(place_position)
	var closest_path_point := path.curve.get_closest_point(local_position)
	var closest_global_point := path.to_global(closest_path_point)

	if place_position.distance_to(closest_global_point) < path_clearance:
		return false

	for tower_position in placed_tower_positions:
		if place_position.distance_to(tower_position) < tower_spacing:
			return false

	return true

func _process(_delta: float) -> void:
	if dragging_troop:
		queue_redraw()

func _draw() -> void:
	if not dragging_troop:
		return

	var mouse_position := get_global_mouse_position()
	var can_place := _is_valid_placement(mouse_position)
	var preview_color := Color.GREEN if can_place else Color.RED
	preview_color.a = 0.45

	draw_circle(
		to_local(mouse_position),
		tower_spacing / 2.0,
		preview_color
	)

func _run_wave_loop() -> void:
	while lives > 0:
		wave_number += 1
		result_label.text = "Wave %d incoming" % wave_number
		_update_hud()
		await get_tree().create_timer(2.0).timeout

		var mob_count := mini(5 + wave_number * 2, 30)

		for i in range(mob_count):
			if lives <= 0:
				return

			var mob_type := _choose_mob_type(wave_number)

			# Put a guaranteed boss in every fifth wave.
			if wave_number >= 5 and wave_number % 5 == 0 and i == 0:
				mob_type = "Boss"

			_spawn_mob(mob_type, 0.0, 0)
			await get_tree().create_timer(0.8).timeout

		result_label.text = "Wave %d cleared or still fighting" % wave_number
		await get_tree().create_timer(7.0).timeout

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
		var basic_weight := maxi(10, 40 - (wave - 4) * 3)
		names = ["Basic", "Runner", "Tank"]
		weights = [basic_weight, 30, 30]

	if wave >= 5:
		names.append("Boss")
		weights.append(mini(20, 5 + (wave - 5) * 2))

	if wave >= 6:
		names.append("Splitter")
		weights.append(mini(20, 8 + (wave - 6) * 2))

	var total_weight := 0
	for weight in weights:
		total_weight += weight

	var roll := randi_range(1, total_weight)
	var running_total := 0

	for i in range(weights.size()):
		running_total += weights[i]
		if roll <= running_total:
			return names[i]

	return "Basic"

func _spawn_mob(mob_type: String, start_progress: float, split_depth: int) -> void:
	if mob_scene == null:
		push_error("Assign mob_scene to mob.tscn on the Main node.")
		return

	var mob = mob_scene.instantiate()
	mob.configure(mob_type, start_progress, split_depth)

	mob.died.connect(_on_mob_died)
	mob.reached_end.connect(_on_mob_reached_end)
	mob.split_requested.connect(_on_mob_split_requested)
	mob.freeze_troops_requested.connect(_on_mob_freeze_troops_requested)

	path.add_child(mob)

func _on_mob_split_requested(progress_value: float, next_depth: int) -> void:
	_spawn_mob("Splitter", progress_value, next_depth)
	_spawn_mob("Splitter", progress_value, next_depth)

func _on_mob_freeze_troops_requested(center: Vector2, radius: float, duration: float) -> void:
	for troop in get_tree().get_nodes_in_group("troops"):
		if is_instance_valid(troop) \
		and troop.global_position.distance_to(center) <= radius:
			troop.apply_freeze(duration)

func _on_mob_died(reward: int) -> void:
	coins += reward
	_update_hud()

func _on_mob_reached_end() -> void:
	lives -= 1
	_update_hud()

	if lives <= 0:
		result_label.text = "Game Over"
		spin_button.disabled = true
		place_button.disabled = true

func _update_hud() -> void:
	coin_label.text = "Coins: %d" % coins
	lives_label.text = "Lives: %d | Wave: %d" % [lives, wave_number]
	spin_button.text = "Spin (%d coins)" % spin_cost
