extends Area2D

export var required_keys = 3

onready var label = $Label

func _ready():
	label.text = "Need " + str(required_keys) + " more keys"


func _on_Door_body_entered(body):
	print("DOOR HIT:", body.name)
	if body.name == "player":

		var remaining = required_keys - GameState.keys_collected

		if remaining > 0:
			label.text = "Need " + str(remaining) + " more keys ❌"
		else:
			label.text = "OPEN 🚪🔥"
			print("DOOR OPENED")
			queue_free()
			get_tree().paused=true
