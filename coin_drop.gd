extends Node2D

signal collected(amount: int)

var amount: int = 1

func _ready() -> void:
	add_to_group("coin_drops")
	queue_redraw()

func _draw() -> void:
	var pouch_scale: float = 1.6 if amount >= 10 else 1.0
	var pouch_points := PackedVector2Array([
		Vector2(-13.0, -4.0),
		Vector2(13.0, -4.0),
		Vector2(10.0, 15.0),
		Vector2(-10.0, 15.0)
	])

	draw_colored_polygon(pouch_points, Color(0.55, 0.3, 0.08))
	draw_circle(Vector2(0.0, -7.0), 11.0, Color(1.0, 0.76, 0.1))
	draw_circle(Vector2(-4.0, -8.0), 3.0, Color(1.0, 0.92, 0.45))

	if amount >= 10:
		draw_circle(Vector2(8.0, -10.0), 7.0, Color(1.0, 0.84, 0.2))

	var font := ThemeDB.fallback_font
	var text := str(amount)
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)

	draw_string(
		font,
		Vector2(-text_size.x / 2.0, 33.0),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		14,
		Color.WHITE
	)

func collect() -> void:
	collected.emit(amount)
	queue_free()
