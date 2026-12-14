extends Node2D

@export var troop_name: String = "Scout"
@export var damage: int = 12
@export var fire_interval: float = 0.8
@export var attack_range: float = 135.0
@export var troop_color: Color = Color.WHITE
@export var troop_texture: Texture2D
@export var attack_type: String = "normal"
@export var can_hit_flying: bool = false
@export var bullet_spread: float = 0.0
@export_range(0.0, 1.0) var accuracy: float = 1.0
@export var stun_time: float = 0.0
@export var slow_time: float = 0.0
@export_range(0.0, 1.0) var slow_amount: float = 1.0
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

func _find_target() -> Node2D:
	var closest_target: Node2D = null
	var closest_distance: float = attack_range

	for node in get_tree().get_nodes_in_group("mobs"):
		if not is_instance_valid(node) or not node is Node2D:
			continue

		var mob := node as Node2D

		if bool(mob.get("is_flying")) and not can_hit_flying:
			continue

		var distance: float = global_position.distance_to(mob.global_position)
		if distance <= closest_distance:
			closest_distance = distance
			closest_target = mob

	return closest_target

func _shoot() -> void:
	if frozen_time > 0.0:
		return

	var target := _find_target()
	if target == null:
		return

	match attack_type:
		"sniper":
			_fire_tracer(
				target,
				Color(0.65, 0.9, 1.0),
				5.0,
				1800.0,
				Vector2.ZERO,
				true
			)
		"machine_gun":
			var offset := Vector2(
				randf_range(-bullet_spread, bullet_spread),
				randf_range(-bullet_spread, bullet_spread)
			)
			var hit: bool = randf() <= accuracy and offset.length() <= 48.0
			_fire_tracer(
				target,
				Color(1.0, 0.8, 0.35),
				2.0,
				1500.0,
				offset,
				hit
			)
		"lightning":
			_chain_lightning(target)
		"stun":
			_slam()
		"shuriken":
			_throw_shuriken(target)
		_:
			target.call("take_damage", damage)

func _fire_tracer(
	target: Node2D,
	color: Color,
	line_width: float,
	projectile_speed: float,
	offset: Vector2,
	hit_target: bool
) -> void:
	var scene := get_tree().current_scene as Node2D
	if scene == null:
		return

	var line := Line2D.new()
	line.width = line_width
	line.default_color = color
	line.z_index = 100
	scene.add_child(line)

	var start_position := global_position
	var target_position := target.global_position + offset
	line.add_point(scene.to_local(start_position))
	line.add_point(scene.to_local(start_position))

	var distance: float = start_position.distance_to(target_position)
	var duration: float = maxf(0.04, distance / projectile_speed)

	projectiles.append({
		"type": "tracer",
		"visual": line,
		"target": target,
		"start": start_position,
		"end": target_position,
		"elapsed": 0.0,
		"duration": duration,
		"hit_target": hit_target,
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

	var scene := get_tree().current_scene
	if scene == null:
		return

	scene.add_child(shuriken)
	shuriken.global_position = global_position

	projectiles.append({
		"type": "shuriken",
		"visual": shuriken,
		"target": target,
		"damage": damage,
		"speed": 430.0
	})

func _chain_lightning(first_target: Node2D) -> void:
	var hit_targets: Array[Node2D] = []
	var current_target := first_target
	var previous_position := global_position

	for chain_index in range(4):
		if not is_instance_valid(current_target):
			break

		hit_targets.append(current_target)
		_draw_lightning(previous_position, current_target.global_position)
		current_target.call(
			"take_damage",
			maxi(1, roundi(float(damage) * pow(0.72, chain_index)))
		)
		previous_position = current_target.global_position

		var next_target: Node2D = null
		var closest_distance: float = attack_range * 0.7

		for node in get_tree().get_nodes_in_group("mobs"):
			if not is_instance_valid(node) or not node is Node2D:
				continue

			var candidate := node as Node2D
			if candidate in hit_targets:
				continue

			if bool(candidate.get("is_flying")) and not can_hit_flying:
				continue

			var distance: float = previous_position.distance_to(candidate.global_position)
			if distance < closest_distance:
				closest_distance = distance
				next_target = candidate

		if next_target == null:
			break

		current_target = next_target

func _draw_lightning(start_position: Vector2, end_position: Vector2) -> void:
	var scene := get_tree().current_scene as Node2D
	if scene == null:
		return

	var line := Line2D.new()
	line.width = 4.0
	line.default_color = Color(0.4, 0.85, 1.0)
	line.z_index = 100
	scene.add_child(line)

	var points := PackedVector2Array()
	var start_local: Vector2 = scene.to_local(start_position)
	var end_local: Vector2 = scene.to_local(end_position)
	points.append(start_local)

	for i in range(1, 5):
		var part: float = float(i) / 5.0
		var point: Vector2 = start_local.lerp(end_local, part)
		point += Vector2(randf_range(-12.0, 12.0), randf_range(-12.0, 12.0))
		points.append(point)

	points.append(end_local)
	line.points = points

	var tween := scene.create_tween()
	tween.tween_property(line, "modulate:a", 0.0, 0.18)
	tween.tween_callback(line.queue_free)

func _slam() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return

	_draw_ground_cracks()

	for node in get_tree().get_nodes_in_group("mobs"):
		if not is_instance_valid(node) or not node is Node2D:
			continue

		var mob := node as Node2D
		if bool(mob.get("is_flying")):
			continue

		if global_position.distance_to(mob.global_position) <= attack_range:
			mob.call("take_damage", damage)
			mob.call("apply_stun_and_slow", stun_time, slow_time, slow_amount)

func _draw_ground_cracks() -> void:
	var scene := get_tree().current_scene as Node2D
	if scene == null:
		return

	for i in range(6):
		var angle: float = TAU * float(i) / 6.0
		var end_position := global_position + Vector2(cos(angle), sin(angle)) * attack_range
		var line := Line2D.new()
		line.width = 3.0
		line.default_color = Color(0.65, 0.48, 0.32)
		line.z_index = 50
		scene.add_child(line)
		line.add_point(scene.to_local(global_position))
		line.add_point(scene.to_local(global_position + (end_position - global_position) * 0.5))
		line.add_point(scene.to_local(end_position))

		var tween := scene.create_tween()
		tween.tween_property(line, "modulate:a", 0.0, 0.5)
		tween.tween_callback(line.queue_free)

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var projectile: Dictionary = projectiles[i]
		var visual = projectile["visual"]

		if not is_instance_valid(visual):
			projectiles.remove_at(i)
			continue

		if projectile["type"] == "tracer":
			_update_tracer(i, projectile, delta)
		else:
			_update_shuriken(i, projectile, delta)

func _update_tracer(index: int, projectile: Dictionary, delta: float) -> void:
	var line := projectile["visual"] as Line2D
	var target = projectile["target"]
	var scene := get_tree().current_scene as Node2D

	if scene == null:
		line.queue_free()
		projectiles.remove_at(index)
		return

	var start_position: Vector2 = projectile["start"]
	var end_position: Vector2 = projectile["end"]

	if is_instance_valid(target):
		end_position = target.global_position

	var elapsed: float = float(projectile["elapsed"]) + delta
	var duration: float = float(projectile["duration"])
	var progress_value: float = clampf(elapsed / duration, 0.0, 1.0)
	var bullet_position: Vector2 = start_position.lerp(end_position, progress_value)

	line.set_point_position(0, scene.to_local(start_position))
	line.set_point_position(1, scene.to_local(bullet_position))

	projectile["elapsed"] = elapsed
	projectiles[index] = projectile

	if progress_value >= 1.0:
		if bool(projectile["hit_target"]) and is_instance_valid(target):
			target.call("take_damage", int(projectile["damage"]))

		var tween := scene.create_tween()
		tween.tween_property(line, "modulate:a", 0.0, 0.08)
		tween.tween_callback(line.queue_free)
		projectiles.remove_at(index)

func _update_shuriken(index: int, projectile: Dictionary, delta: float) -> void:
	var visual := projectile["visual"] as Polygon2D
	var target = projectile["target"]

	if not is_instance_valid(target):
		visual.queue_free()
		projectiles.remove_at(index)
		return

	var target_position: Vector2 = target.global_position
	var distance: float = visual.global_position.distance_to(target_position)
	var move_distance: float = float(projectile["speed"]) * delta
	visual.rotation += delta * 14.0

	if distance <= move_distance:
		target.call("take_damage", int(projectile["damage"]))
		visual.queue_free()
		projectiles.remove_at(index)
	else:
		visual.global_position = visual.global_position.move_toward(
			target_position,
			move_distance
		)
