extends Node2D

@export var damage := 10
@export var fire_interval := 0.7

@onready var range_area: Area2D = $RangeArea
@onready var fire_timer: Timer = $FireTimer

func _ready() -> void:
	fire_timer.wait_time = fire_interval
	fire_timer.timeout.connect(_shoot)
	fire_timer.start()

func _shoot() -> void:
	for area in range_area.get_overlapping_areas():
		var mob := area.get_parent()

		if mob is PathFollow2D and mob.has_method("take_damage"):
			mob.take_damage(damage)
			return
