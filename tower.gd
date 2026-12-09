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

	sprite.modulate = troop_color

	if range_shape.shape is CircleShape2D:
		range_shape.shape.radius = attack_range

	fire_timer.wait_time = fire_interval
	fire_timer.timeout.connect(_shoot)
	fire_timer.start()

func _process(delta: float) -> void:
	if frozen_time > 0.0:
		frozen_time -= delta
		if frozen_time <= 0.0:
			sprite.modulate = troop_color

	_update_projectiles(delta)

func apply_freeze(duration: float) -> void:
	frozen_time = maxf(frozen_time, duration)
	sprite.modulate = Color(0.55, 0.8, 1.0)

func _shoot() -> void:
	if frozen_time > 0.0:
		return

	for area in range_area.get_overlapping_areas():
		var mob := area.get_parent()

		if mob is PathFollow2D and mob.has_method("take_damage"):
			if uses_shuriken:
				_throw_shuriken(mob)
			else:
				mob.take_damage(damage)
			return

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
		"visual": shuriken,
		"target": target,
		"damage": damage,
		"speed": 430.0
	})

func _update_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var projectile: Dictionary = projectiles[i]
		var visual := projectile["visual"] as Polygon2D
		var target = projectile["target"]

		if not is_instance_valid(visual):
			projectiles.remove_at(i)
			continue

		if not is_instance_valid(target):
			visual.queue_free()
			projectiles.remove_at(i)
			continue

		var target_position: Vector2 = target.global_position
		var distance := visual.global_position.distance_to(target_position)
		var move_distance: float = float(projectile["speed"]) * delta
		visual.rotation += delta * 14.0

		if distance <= move_distance:
			if target.has_method("take_damage"):
				target.take_damage(int(projectile["damage"]))

			visual.queue_free()
			projectiles.remove_at(i)
		else:
			visual.global_position = visual.global_position.move_toward(
				target_position,
				move_distance
			)
