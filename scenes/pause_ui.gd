extends CanvasLayer

func _ready():
	hide()

func _process(delta):
	if get_tree().paused:
		show()
	else:
		hide()


func _on_RESUME_pressed():
	print("RESUME CLICKED 🔥")
	get_tree().paused = false


func _on_RESTART_pressed():
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_QUIT_pressed():
	get_tree().quit()
