extends Node2D

export(PackedScene) var key_scene

onready var spawn_points = get_node("../key_spawnpoints").get_children()

func _ready():

	randomize()

	print("Spawner Running")
	print("Spawn Points:", spawn_points.size())

	# TEST KEY
	var test_key = key_scene.instance()
	test_key.global_position = Vector2(500, 500)
	test_key.z_index = 999
	get_parent().add_child(test_key)

	var available = spawn_points.duplicate()

	for i in range(min(3, available.size())):

		print("Spawning key ", i)

		var key = key_scene.instance()

		key.global_position = available[i].global_position

		key.z_index = 999


