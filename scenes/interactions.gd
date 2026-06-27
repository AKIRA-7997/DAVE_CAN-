extends Area2D

var interactable = null

func _on_InteractionArea_area_entered(area):
	print("TOUCHED:", area.name)
	

	if area.has_method("interact"):
		interactable = area


func _on_InteractionArea_area_exited(area):

	if area == interactable:
		interactable = null


func _input(event):

	if event.is_action_pressed("interact"):

		if interactable:
			interactable.interact()
