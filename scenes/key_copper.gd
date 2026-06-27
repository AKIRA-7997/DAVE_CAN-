extends Area2D

onready var prompt = $Label

func _ready():
	prompt.visible = false
	connect("body_entered", self, "_on_body_entered")
	connect("body_exited", self, "_on_body_exited")


func _on_body_entered(body):
	if body.name == "player":
		prompt.visible = true
		body.set_interactable(self)


func _on_body_exited(body):
	if body.name == "player":
		prompt.visible = false
		body.clear_interactable(self)


func interact():
	GameState.keys_collected += 1
	print("KEY COLLECTED:", GameState.keys_collected)
	queue_free()
