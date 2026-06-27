extends StaticBody2D

onready var anim = $AnimatedSprite

func _ready():
	anim.play("fire")
