extends PathFollow2D

signal died(drop_amount: int, drop_position: Vector2)
signal reached_end
signal split_requested(progress_value: float, next_depth: int)
signal summon_requested(progress_value: float)
signal freeze_troops_requested(center: Vector2, radius: float, duration: float)
signal fireball_requested(start_position: Vector2, target_position: Vector2, radius: float)

@export var speed: float = 75.0
@export var max_health: int = 40
@export var reward: int = 5

var health: int
var mob_type: String = "Basic"
var split_depth: int = 0
var finished: bool = false
var is_flying: bool = false
var phase_two: bool = false
var wave_number: int = 1
var custom_texture: Texture2D
var health_number: Label
var stun_time_left: float = 0.0
var slow_time_left: float = 0.0
var slow_multiplier: float = 1.0
var healer_timer: float = 3.0
var summon_timer: float = 5.0
var special_timer: float = 6.0
var wave_health_scale := 1.0 + float(maxi(0, wave_number - 1)) * 0.09

@onready var health_bar: ProgressBar = $HealthBar
@onready var sprite: Sprite2D = $Sprite2D

func configure(
	type_name: String,
	start_progress: float,
	depth: int,
	image: Texture2D = null,
	wave: int = 1
) -> void:
	mob_type = type_name
	split_depth = depth
	progress = start_progress
	custom_texture = image
	wave_number = wave

	match mob_type:
		"Basic":
			speed = 75.0
			max_health = 40
		"Runner":
			speed = 135.0
			max_health = 24
		"Tank":
			speed = 42.0
			max_health = 180
		"Splitter":
			speed = 58.0
			max_health = maxi(18, roundi(100.0 / pow(2.0, float(split_depth))))
		"Healer":
			speed = 32.0
			max_health = 100
		"Summoner":
			speed = 48.0
			max_health = 140
		"Flyer":
			speed = 95.0
			max_health = 35
			is_flying = true
		"TankFlyer":
			speed = 38.0
			max_health = 220
			is_flying = true
		"FinalBoss":
			speed = 40.0
			max_health = 1800
		"UltimateDragon":
			speed = 32.0
			max_health = 2800
			is_flying = true
		_:
			speed = 75.0
			max_health = 40

	var wave_health_scale := 1.0 + float(maxi(0, wave_number - 1)) * 0.035
	max_health = maxi(1, roundi(float(max_health) * wave_health_scale))
	health = max_health

func _ready() -> void:
	loop = false
	rotates = false
	add_to_group("mobs")

	health_bar.max_value = max_health
	health_bar.value = health
	health_bar.show_percentage = false

	if custom_texture != null:
		sprite.texture = custom_texture

	if is_flying:
		sprite.position.y = -24.0

	if mob_type == "TankFlyer":
		sprite.scale = Vector2(1.25, 1.25)

	if mob_type == "FinalBoss":
		sprite.scale = Vector2(1.8, 1.8)

	if mob_type == "UltimateDragon":
		sprite.scale = Vector2(2.0, 2.0)

	_create_health_number()
	_update_look()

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

func _update_look() -> void:
	match mob_type:
		"Runner":
			sprite.modulate = Color(1.0, 0.85, 0.35)
		"Tank":
			sprite.modulate = Color(0.45, 0.8, 0.4)
		"Splitter":
			sprite.modulate = Color(0.3, 0.9, 0.85)
		"Healer":
			sprite.modulate = Color(0.45, 1.0, 0.55)
		"Summoner":
			sprite.modulate = Color(0.75, 0.4, 1.0)
		"Flyer":
			sprite.modulate = Color(0.45, 0.85, 1.0)
		"TankFlyer":
			sprite.modulate = Color(0.35, 0.65, 0.9)
		"FinalBoss":
			sprite.modulate = Color(0.8, 0.25, 0.25)
		"UltimateDragon":
			sprite.modulate = Color(1.0, 0.25, 0.05)
		_:
			sprite.modulate = Color.WHITE

func _process(delta: float) -> void:
	if finished:
		return

	if stun_time_left > 0.0:
		stun_time_left = maxf(0.0, stun_time_left - delta)

	if slow_time_left > 0.0:
		slow_time_left = maxf(0.0, slow_time_left - delta)
		if slow_time_left == 0.0:
			slow_multiplier = 1.0

	var path_node := get_parent() as Path2D
	if path_node == null or path_node.curve == null:
		return

	var path_length := path_node.curve.get_baked_length()
	if path_length <= 0.0:
		return

	if stun_time_left <= 0.0:
		var movement_speed := speed * slow_multiplier
		progress += movement_speed * delta

	if progress >= path_length:
		finished = true
		reached_end.emit()
		queue_free()
		return

	_process_special_ability(delta)

func _process_special_ability(delta: float) -> void:
	if mob_type == "Healer":
		healer_timer -= delta
		if healer_timer <= 0.0:
			healer_timer = 3.5
			_heal_nearby_mobs()

	if mob_type == "Summoner":
		summon_timer -= delta
		if summon_timer <= 0.0:
			summon_timer = 6.0
			summon_requested.emit(progress)

	if mob_type == "FinalBoss":
		special_timer -= delta
		if special_timer <= 0.0:
			special_timer = 7.0
			freeze_troops_requested.emit(global_position, 150.0, 1.5)

	if mob_type == "UltimateDragon":
		special_timer -= delta
		if special_timer <= 0.0:
			special_timer = 7.0
			_fire_at_random_troop()

func _heal_nearby_mobs() -> void:
	for node in get_tree().get_nodes_in_group("mobs"):
		if node == self or not is_instance_valid(node):
			continue

		if node.global_position.distance_to(global_position) <= 165.0:
			node.call("heal", 22)

func heal(amount: int) -> void:
	if finished:
		return

	health = mini(max_health, health + amount)
	health_bar.value = health
	_update_health_number()

func _fire_at_random_troop() -> void:
	var troops := get_tree().get_nodes_in_group("troops")
	var living_troops: Array[Node2D] = []

	for node in troops:
		if is_instance_valid(node) and node is Node2D:
			living_troops.append(node as Node2D)

	if living_troops.is_empty():
		return

	var target := living_troops[randi_range(0, living_troops.size() - 1)]
	fireball_requested.emit(global_position, target.global_position, 68.0)

func apply_stun_and_slow(
	stun_duration: float,
	slow_duration: float,
	slow_factor: float
) -> void:
	stun_time_left = maxf(stun_time_left, stun_duration)
	slow_time_left = maxf(slow_time_left, slow_duration)
	slow_multiplier = minf(slow_multiplier, slow_factor)

func take_damage(amount: int) -> void:
	if finished:
		return

	var old_health: int = health
	health = maxi(0, health - amount)

	var damage_applied: int = old_health - health
	RunStats.damage_dealt += damage_applied
	health_bar.value = health
	_update_health_number()
	_show_damage_number(damage_applied)

	if mob_type == "FinalBoss" and not phase_two and health <= max_health / 2:
		_start_second_phase()

	if health <= 0:
		finished = true

		if mob_type == "Splitter" and split_depth < 2:
			split_requested.emit(progress, split_depth + 1)

		died.emit(_get_coin_stack(), global_position)
		queue_free()
		
		

	health -= amount
	health_bar.value = maxf(health, 0)
	_update_health_number()
	_show_damage_number(amount)

	if mob_type == "FinalBoss" and not phase_two and health <= max_health / 2:
		_start_second_phase()

	if health <= 0:
		finished = true

		if mob_type == "Splitter" and split_depth < 2:
			split_requested.emit(progress, split_depth + 1)

		died.emit(_get_coin_stack(), global_position)
		queue_free()

func _start_second_phase() -> void:
	phase_two = true
	speed *= 1.4
	health = maxi(health, roundi(float(max_health) * 0.55))
	health_bar.value = health
	_update_health_number()
	sprite.modulate = Color(1.0, 0.35, 0.05)
	freeze_troops_requested.emit(global_position, 180.0, 2.0)
	summon_requested.emit(progress - 20.0)
	summon_requested.emit(progress + 20.0)

func _get_coin_stack() -> int:
	var wave_bonus: int = roundi(float(wave_number) * 1.0)
	var heavy_bonus: int = roundi(float(wave_number) * 1.5)

	match mob_type:
		"Basic":
			return randi_range(2, 4) + wave_bonus
		"Runner":
			return randi_range(3, 5) + wave_bonus
		"Tank":
			return randi_range(6, 9) + heavy_bonus
		"Splitter":
			return randi_range(1, 2) + wave_bonus
		"Healer":
			return randi_range(4, 6) + wave_bonus
		"Summoner":
			return randi_range(5, 8) + wave_bonus
		"Flyer":
			return randi_range(3, 5) + wave_bonus
		"TankFlyer":
			return randi_range(7, 10) + heavy_bonus
		"FinalBoss":
			return 90 + wave_number * 8
		"UltimateDragon":
			return 180 + wave_number * 10
		_:
			return 2 + wave_bonus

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
