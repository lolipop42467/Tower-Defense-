extends PathFollow2D

signal died(reward: int)
signal reached_end

@export var speed := 75.0
@export var max_health := 40
@export var reward := 10

var health: int
var finished := false

@onready var health_bar: ProgressBar = $HealthBar

func _ready() -> void:
	loop = false
	rotates = false

	health = max_health
	health_bar.max_value = max_health
	health_bar.value = health

	var path := get_parent() as Path2D
	if path == null or path.curve == null:
		push_error("Mob must be a direct child of a Path2D that has a Curve2D.")
	elif path.curve.get_baked_length() <= 0.0:
		push_error("Path2D has no usable curve. Add points to its Curve2D.")

func _process(delta: float) -> void:
	if finished:
		return

	var path := get_parent() as Path2D
	if path == null or path.curve == null:
		return

	var path_length := path.curve.get_baked_length()
	if path_length <= 0.0:
		return

	if progress + speed * delta >= path_length:
		finished = true
		reached_end.emit()
		queue_free()
	else:
		progress += speed * delta

func take_damage(amount: int) -> void:
	if finished:
		return

	health -= amount
	health_bar.value = health

	if health <= 0:
		finished = true
		died.emit(reward)
		queue_free()
