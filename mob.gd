extends PathFollow2D

signal died(reward: int)
signal reached_end
signal split_requested(progress_value: float, next_depth: int)
signal freeze_troops_requested(center: Vector2, radius: float, duration: float)

@export var speed: float = 75.0
@export var max_health: int = 40
@export var reward: int = 10

var health: int
var mob_type: String = "Basic"
var split_depth: int = 0
var finished: bool = false
var freeze_cooldown: float = 4.0
var mob_color: Color = Color.WHITE

@onready var health_bar: ProgressBar = $HealthBar
@onready var sprite: Sprite2D = $Sprite2D

func configure(type_name: String, start_progress: float, depth: int) -> void:
	# This is called before the mob enters the scene tree.
	# Set data here; apply it to nodes later in _ready().
	mob_type = type_name
	split_depth = depth
	progress = start_progress

	match mob_type:
		"Basic":
			speed = 75.0
			max_health = 40
			reward = 10
			mob_color = Color.WHITE

		"Runner":
			speed = 135.0
			max_health = 24
			reward = 12
			mob_color = Color(1.0, 0.85, 0.35)

		"Tank":
			speed = 42.0
			max_health = 180
			reward = 25
			mob_color = Color(0.45, 0.8, 0.4)

		"Boss":
			speed = 35.0
			max_health = 600
			reward = 100
			mob_color = Color(0.8, 0.3, 0.9)

		"Splitter":
			speed = 58.0
			var divided_health := 100.0 / pow(2.0, float(split_depth))
			max_health = maxi(20, roundi(divided_health))
			reward = 15 if split_depth == 0 else 5
			mob_color = Color(0.3, 0.9, 0.85)

func _ready() -> void:
	loop = false
	rotates = false

	health = max_health
	health_bar.max_value = max_health
	health_bar.value = health
	sprite.modulate = mob_color

	if mob_type == "Boss":
		freeze_cooldown = 3.0

func _process(delta: float) -> void:
	if finished:
		return

	var path_node := get_parent() as Path2D
	if path_node == null or path_node.curve == null:
		return

	var path_length := path_node.curve.get_baked_length()
	if path_length <= 0.0:
		return

	var next_progress := progress + speed * delta

	if next_progress >= path_length:
		finished = true
		reached_end.emit()
		queue_free()
	else:
		progress = next_progress

	if mob_type == "Boss":
		freeze_cooldown -= delta

		if freeze_cooldown <= 0.0:
			freeze_cooldown = 6.0
			freeze_troops_requested.emit(global_position, 175.0, 2.0)

func take_damage(amount: int) -> void:
	if finished:
		return

	health -= amount
	health_bar.value = health

	if health <= 0:
		finished = true

		if mob_type == "Splitter" and split_depth < 2:
			split_requested.emit(progress, split_depth + 1)

		died.emit(reward)
		queue_free()
