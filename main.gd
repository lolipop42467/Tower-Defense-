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
var spinning: bool = false
var dragging_troop: bool = false
var pending_troop: Dictionary = {}
var placed_tower_positions: Array[Vector2] = []

var troop_options: Array[Dictionary] = [
	{
		"name": "Scout",
		"damage": 6,
		"fire_interval": 0.4,
		"color": Color(0.4, 0.8, 1.0)
	},
	{
		"name": "Ranger",
		"damage": 12,
		"fire_interval": 0.8,
		"color": Color(0.5, 1.0, 0.5)
	},
	{
		"name": "Heavy",
		"damage": 25,
		"fire_interval": 1.5,
		"color": Color(1.0, 0.5, 0.4)
	}
]

@onready var path: Path2D = $Path2D
@onready var spawn_timer: Timer = $SpawnTimer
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

	spawn_timer.timeout.connect(_spawn_mob)
	spin_button.pressed.connect(_spin_for_troop)
	place_button.button_down.connect(_begin_placing_troop)

	place_button.disabled = true
	_update_hud()

func _spawn_mob() -> void:
	if mob_scene == null:
		push_error("Assign mob_scene to mob.tscn.")
		return

	var mob = mob_scene.instantiate()
	path.add_child(mob)
	mob.died.connect(_on_mob_died)
	mob.reached_end.connect(_on_mob_reached_end)

func _spin_for_troop() -> void:
	if spinning:
		return

	if coins < spin_cost:
		result_label.text = "Not enough coins"
		return

	spinning = true
	coins -= spin_cost
	pending_troop.clear()
	spin_button.disabled = true
	place_button.disabled = true
	result_label.text = "Spinning..."
	_update_hud()

	var winning_index := randi_range(0, troop_options.size() - 1)
	await wheel.spin_to(winning_index)

	pending_troop = troop_options[winning_index].duplicate()
	result_label.text = "You won: " + str(pending_troop["name"])

	spinning = false
	spin_button.disabled = false
	place_button.disabled = false
	_update_hud()

func _begin_placing_troop() -> void:
	if not pending_troop.is_empty():
		dragging_troop = true
		queue_redraw()

func _input(event: InputEvent) -> void:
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

func _try_place_troop() -> void:
	if tower_scene == null:
		push_error("Assign tower_scene to tower.tscn.")
		return

	var place_position := get_global_mouse_position()

	if not _is_valid_placement(place_position):
		result_label.text = "Too close to the path or another troop"
		return

	var troop = tower_scene.instantiate()
	troop.damage = pending_troop["damage"]
	troop.fire_interval = pending_troop["fire_interval"]

	add_child(troop)
	troop.global_position = place_position

	var sprite := troop.get_node_or_null("Sprite2D") as Sprite2D
	if sprite != null:
		sprite.modulate = pending_troop["color"]

	placed_tower_positions.append(place_position)
	result_label.text = str(pending_troop["name"]) + " placed!"
	pending_troop.clear()
	place_button.disabled = true
	queue_redraw()

func _is_valid_placement(place_position: Vector2) -> bool:
	if path == null or path.curve == null:
		push_error("Path2D needs a Curve2D.")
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

func _on_mob_died(reward: int) -> void:
	coins += reward
	_update_hud()

func _on_mob_reached_end() -> void:
	lives -= 1
	_update_hud()

	if lives <= 0:
		spawn_timer.stop()
		spin_button.disabled = true
		place_button.disabled = true
		result_label.text = "Game Over"

func _update_hud() -> void:
	coin_label.text = "Coins: %d" % coins
	lives_label.text = "Lives: %d" % lives
	spin_button.text = "Spin (%d coins)" % spin_cost
