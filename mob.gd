extends PathFollow2D

signal died(drop_amount: int, drop_position: Vector2)
signal reached_end
signal split_requested(progress_value: float, next_depth: int)
signal freeze_troops_requested(center: Vector2, radius: float, duration: float)

@export var speed: float = 75.0
@export var max_health: int = 40
@export var reward: int = 5

var health: int
var mob_type: String = "Basic"
var split_depth: int = 0
var finished: bool = false
var freeze_cooldown: float = 4.0
var mob_color: Color = Color.WHITE
var custom_texture: Texture2D
var health_number: Label

@onready var health_bar: ProgressBar = $HealthBar
@onready var sprite: Sprite2D = $Sprite2D

func configure(
	type_name: String,
	start_progress: float,
	depth: int,
	image: Texture2D = null
) -> void:
	mob_type = type_name
	split_depth = depth
	progress = start_progress
	custom_texture = image

	match mob_type:
		"Basic":
			speed = 75.0
			max_health = 40
			reward = 5
			mob_color = Color.WHITE
		"Runner":
			speed = 135.0
			max_health = 24
			reward = 6
			mob_color = Color(1.0, 0.85, 0.35)
		"Tank":
			speed = 42.0
			max_health = 180
			reward = 12
			mob_color = Color(0.45, 0.8, 0.4)
		"Boss":
			speed = 35.0
			max_health = 600
			reward = 35
			mob_color = Color(0.8, 0.3, 0.9)
		"Splitter":
			speed = 58.0
			max_health = maxi(
				20,
				roundi(100.0 / pow(2.0, float(split_depth)))
			)
			reward = 6 if split_depth == 0 else 2
			mob_color = Color(0.3, 0.9, 0.85)

func _ready() -> void:
	loop = false
	rotates = false
	health = max_health

	health_bar.max_value = max_health
	health_bar.value = health
	health_bar.show_percentage = false

	if custom_texture != null:
		sprite.texture = custom_texture

	sprite.modulate = mob_color
	_create_health_number()

	if mob_type == "Boss":
		freeze_cooldown = 3.0
	add_to_group("mobs")

func _create_health_number() -> void:
	health_number = Label.new()
	health_number.name = "HealthNumber"
	health_number.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	health_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	health_number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_number.add_theme_font_size_override("font_size", 12)
	health_number.add_theme_color_override("font_color", Color.WHITE)
	health_bar.add_child(health_number)
	_update_health_number()

func _update_health_number() -> void:
	if is_instance_valid(health_number):
		health_number.text = str(health)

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
	health_bar.value = maxf(health, 0)
	_update_health_number()
	_show_damage_number(amount)

	if health <= 0:
		finished = true

		if mob_type == "Splitter" and split_depth < 2:
			split_requested.emit(progress, split_depth + 1)

		died.emit(_get_coin_stack(), global_position)
		queue_free()

func _get_coin_stack() -> int:
	match mob_type:
		"Basic":
			return randi_range(1, 3)
		"Runner":
			return randi_range(2, 4)
		"Tank":
			return randi_range(5, 10)
		"Boss":
			return randi_range(20, 35)
		"Splitter":
			return randi_range(1, 2)
		_:
			return 1

func _show_damage_number(amount: int) -> void:
	var label := Label.new()
	label.text = str(amount)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color.YELLOW)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.z_index = 100

	var scene := get_tree().current_scene
	if scene == null:
		label.queue_free()
		return

	scene.add_child(label)
	label.global_position = global_position + Vector2(-12.0, -35.0)

	var tween := scene.create_tween()
	tween.set_parallel(true)
	tween.tween_property(
		label,
		"global_position",
		label.global_position + Vector2(0.0, -45.0),
		0.65
	)
	tween.tween_property(label, "modulate:a", 0.0, 0.65)
	tween.set_parallel(false)
	tween.tween_callback(label.queue_free)
