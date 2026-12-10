extends Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(24.0, 24.0)
	queue_redraw()

func _draw() -> void:
	var points := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(24.0, 0.0),
		Vector2(12.0, 22.0)
	])

	draw_colored_polygon(points, Color.WHITE)
