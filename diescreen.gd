extends CanvasLayer

@onready var stat1: Label = $Stat1
@onready var stat2: Label = $Stat2
@onready var stat3: Label = $Stat3

@onready var play_again_button: Button = get_node("Play Again")
@onready var main_menu_button: Button = get_node("Main Menu")
@onready var quit_button: Button = get_node("Quit")

func _ready() -> void:
	stat1.text = "Coins Collected: %d" % RunStats.coins_collected
	stat2.text = "Waves Completed: %d" % RunStats.waves_completed
	stat3.text = "Damage Dealt: %d" % RunStats.damage_dealt
	RunStats.reset_run()

	play_again_button.pressed.connect(_on_play_again_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

func _on_play_again_pressed() -> void:
	get_tree().change_scene_to_file("res://main.tscn")

func _on_main_menu_pressed() -> void:
	get_tree().change_scene_to_file("res://startscreen.tscn")

func _on_quit_pressed() -> void:
	get_tree().quit()
