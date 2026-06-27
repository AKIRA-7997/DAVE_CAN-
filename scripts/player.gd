extends KinematicBody2D
var lives = 3
var can_take_damage= true

export var speed = 200

var velocity = Vector2()
var interactable = null

onready var anim = $AnimatedSprite


func set_interactable(obj):
	interactable = obj


func clear_interactable(obj):
	if interactable == obj:
		interactable = null


func _physics_process(delta):
	if Input.is_action_just_pressed("pause"):
		get_tree().paused = !get_tree().paused
	velocity = Vector2()

	# INPUT
	if Input.is_key_pressed(KEY_D):
		velocity.x += 1
	if Input.is_key_pressed(KEY_A):
		velocity.x -= 1
	if Input.is_key_pressed(KEY_S):
		velocity.y += 1
	if Input.is_key_pressed(KEY_W):
		velocity.y -= 1

	velocity = velocity.normalized()
	move_and_slide(velocity * speed)

	# INTERACT
	if Input.is_action_just_pressed("interact"):
		print("E PRESSED")
		if interactable:
			print("INTERACT:", interactable.name)
			interactable.interact()

	# ANIMATION
	if velocity == Vector2():
		anim.play("idle")
	else:
		if abs(velocity.x) > abs(velocity.y):
			if velocity.x > 0:
				anim.play("walk_ri")
			else:
				anim.play("walk_lf")
		else:
			if velocity.y > 0:
				anim.play("walk_dn")
			else:
				anim.play("walk_up")



func die():
	get_tree().reload_current_scene()
func _on_hurt_body_entered(body):
	print("TOUCHED:", body.name)

	lives -= 1

	print("LIVES NOW:", lives)

	if lives <= 0:
		print("GAME OVER 💀")
		die()
