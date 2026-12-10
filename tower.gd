extends Node2D

@export var troop_name: String = "Scout"
@export var damage: int = 12
@export var fire_interval: float = 0.8
@export var attack_range: float = 135.0
@export var troop_color: Color = Color.WHITE
@export var troop_texture: Texture2D
@export var uses_shuriken: bool = false
@export var purchase_price: int = 0

@onready var range_area: Area2D = $RangeArea
@onready var fire_timer: Timer = $FireTimer
@onready var range_shape: CollisionShape2D = $RangeArea/CollisionShape2D
@onready var sprite: Sprite2D = $Sprite2D

var frozen_time: float = 0.0
var projectiles: Array[Dictionary] = []

func _ready() -> void:
	add_to_group("troops")

	if troop_texture != null:
		sprite.texture = troop_texture

	sprite.modulate = Color.WHITE.lerp(troop_color, 0.2)

	if range_shape.shape is CircleShape2D:
		range_shape.shape.radius = attack_range

	fire_timer.wait_time = fire_interval
	fire_timer.timeout.connect(_shoot)
	fire_timer.start()

func _process(delta: float) -> void:
	if frozen_time > 0.0:
		frozen_time -= delta
		if frozen_time <= 0.0:
			sprite.modulate = Color.WHITE.lerp(troop_color, 0.2)

	_update_projectiles(delta)

func apply_freeze(duration: float) -> void:
	frozen_time = maxf(frozen_time, duration)
	sprite.modulate = Color(0.55, 0.8, 1.0)

func _shoot() -> void:
	if frozen_time > 0.0:
		return

	var target := _find_target()
	if target == null:
		return

	if troop_name == "Sniper":
		_shoot_sniper(target)
	elif uses_shuriken:
		_throw_shuriken(target)
	else:
		target.take_damage(damage)

func _find_target() -> Node2D:
	var closest_target: Node2D = null
	var closest_distance := attack_range

	for node in get_tree().get_nodes_in_group("mobs"):
		if not is_instance_valid(node) or not node is Node2D:
			continue

		var mob := node as Node2D
		var distance := global_position.distance_to(mob.global_position)

		if distance <= closest_distance:
			closest_distance = distance
			closest_target = mob

	return closest_target

func _shoot_sniper(target: Node2D) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return

	var line := Line2D.new()
	line.width = 5.0
	line.default_color = Color(0.65, 0.9, 1.0)
	line.z_index = 100
	scene.add_child(line)

	var start_position := global_position
	var end_position := target.global_position
	line.add_point(scene.to_local(start_position))
	line.add_point(scene.to_local(start_position))

	projectiles.append({
		"type": "sniper",
		"visual": line,
		"target": target,
		"start": start_position,
		"end": end_position,
		"progress": 0.0,
		"speed": 1800.0,
		"damage": damage
	})

func _throw_shuriken(target: Node2D) -> void:
	var shuriken := Polygon2D.new()
	shuriken.polygon = PackedVector2Array([
		Vector2(0, -12),
		Vector2(3, -3),
		Vector2(12, 0),
		Vector2(3, 3),
		Vector2(0, 12),
		Vector2(-3, 3),
		Vector2(-12, 0),
		Vector2(-3, -3)
	])
	shuriken.color = Color(0.85, 0.95, 1.0)

	get_tree().current_scene.add_child(shuriken)
	shuriken.global_position = global_position

	projectiles.append({
		"type": "shuriken",
		"visual": shuriken,
		"target": target,
		"damage": damage,
		"speed": 430.0
	})

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var projectile: Dictionary = projectiles[i]
		var visual = projectile["visual"]
		var target = projectile["target"]

		if not is_instance_valid(visual):
			projectiles.remove_at(i)
			continue

		if projectile["type"] == "sniper":
			_update_sniper_shot(i, projectile, delta)
		else:
			_update_shuriken(i, projectile, delta)

func _update_sniper_shot(
	index: int,
	projectile: Dictionary,
	delta: float
) -> void:
	var line := projectile["visual"] as Line2D
	var target = projectile["target"]
	var end_position: Vector2 = projectile["end"]

	if is_instance_valid(target):
		end_position = target.global_position

	var start_position: Vector2 = projectile["start"]
	var progress_value: float = float(projectile["progress"])
	progress_value += float(projectile["speed"]) * delta
	progress_value = minf(progress_value, 1.0)

	var bullet_position := start_position.lerp(end_position, progress_value)
	var scene := get_tree().current_scene
	line.set_point_position(0, scene.to_local(start_position))
	line.set_point_position(1, scene.to_local(bullet_position))

	projectile["progress"] = progress_value
	projectile["end"] = end_position
	projectiles[index] = projectile

	if progress_value >= 1.0:
		if is_instance_valid(target) and target.has_method("take_damage"):
			target.take_damage(int(projectile["damage"]))

		var tween := scene.create_tween()
		tween.tween_property(line, "modulate:a", 0.0, 0.12)
		tween.tween_callback(line.queue_free)
		projectiles.remove_at(index)

func _update_shuriken(
	index: int,
	projectile: Dictionary,
	delta: float
) -> void:
	var visual := projectile["visual"] as Polygon2D
	var target = projectile["target"]

	if not is_instance_valid(target):
		visual.queue_free()
		projectiles.remove_at(index)
		return

	var target_position: Vector2 = target.global_position
	var distance := visual.global_position.distance_to(target_position)
	var move_distance: float = float(projectile["speed"]) * delta
	visual.rotation += delta * 14.0

	if distance <= move_distance:
		if target.has_method("take_damage"):
			target.take_damage(int(projectile["damage"]))

		visual.queue_free()
		projectiles.remove_at(index)
	else:
		visual.global_position = visual.global_position.move_toward(
			target_position,
			move_distance
		)
