extends KinematicBody2D

enum State {
	PATROL,
	CHASE,
	SEARCH
}

# Dog-specific constants and export variables
export(float) var patrol_speed := 45.0
export(float) var chase_speed := 120.0
export(float) var search_speed := 75.0      

export(float) var vision_range := 220.0
export(float) var search_duration := 5.0     
export(float) var arrival_tolerance := 16.0   
export(float) var lose_sight_buffer := 1.5
export(float) var repath_interval := 0.3

var player: Node2D = null
var velocity: Vector2 = Vector2.ZERO

var state = State.PATROL

# Dog patrol points generation
var patrol_points = []
var patrol_index := 0
var home_position := Vector2.ZERO  

var last_seen_position := Vector2.ZERO
var search_timer := 0.0
var lost_sight_timer := 0.0
var repath_timer := 0.0

var path: PoolVector2Array = PoolVector2Array()
var path_index := 0
var path_target := Vector2.INF

var last_direction = "d"

onready var anim = $AnimatedSprite
onready var nav = get_parent().get_node("Navigation_dog")


func _ready() -> void:
	randomize()
	home_position = global_position 
	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		player = players[0]
	
	generate_random_patrol_points()
	play_idle_animation()


func _physics_process(delta: float) -> void:
	if !is_instance_valid(player):
		stop_movement()
		return

	var can_see = can_see_player()

	if can_see:
		last_seen_position = player.global_position
		lost_sight_timer = 0.0

	match state:
		State.PATROL:
			handle_patrol(delta, can_see)
		State.CHASE:
			handle_chase(delta, can_see)
		State.SEARCH:
			handle_search(delta, can_see)


func handle_patrol(delta: float, can_see: bool) -> void:
	if can_see:
		change_state(State.CHASE)
		return

	if patrol_points.size() == 0:
		generate_random_patrol_points()

	var target = patrol_points[patrol_index]
	if global_position.distance_to(target) <= arrival_tolerance:
		patrol_index = (patrol_index + 1) % patrol_points.size()
		if patrol_index == 0:
			generate_random_patrol_points()
		target = patrol_points[patrol_index]

	follow_path(target, patrol_speed, delta)


func handle_chase(delta: float, can_see: bool) -> void:
	if can_see:
		follow_path(player.global_position, chase_speed, delta)
	else:
		lost_sight_timer += delta
		follow_path(last_seen_position, chase_speed, delta)

		if lost_sight_timer >= lose_sight_buffer:
			change_state(State.SEARCH)


func handle_search(delta: float, can_see: bool) -> void:
	if can_see:
		change_state(State.CHASE)
		return

	if global_position.distance_to(last_seen_position) > arrival_tolerance:
		follow_path(last_seen_position, search_speed, delta)
	else:
		# Removed mid-frame slide-calls that caused jittering
		velocity = Vector2.ZERO
		play_idle_animation()

	search_timer += delta
	if search_timer >= search_duration:
		change_state(State.PATROL)


func follow_path(target_pos: Vector2, move_speed: float, delta: float) -> void:
	repath_timer += delta

	var needs_repath = false
	if path.size() == 0:
		needs_repath = true
	elif target_pos.distance_to(path_target) > 2.0:
		needs_repath = true
	elif repath_timer >= repath_interval:
		needs_repath = true

	if needs_repath:
		path = nav.get_simple_path(global_position, target_pos, false)
		path_target = target_pos
		path_index = 0
		repath_timer = 0.0

		while path_index < path.size() and global_position.distance_to(path[path_index]) <= arrival_tolerance:
			path_index += 1

	if path_index >= path.size():
		var direct_dir = (target_pos - global_position).normalized()
		if direct_dir.length_squared() > 0.001:
			velocity = direct_dir * move_speed
			velocity = move_and_slide(velocity)
			update_anim(direct_dir)
		else:
			stop_movement()
		return

	var next_point = path[path_index]
	if global_position.distance_to(next_point) <= arrival_tolerance:
		path_index += 1
		if path_index >= path.size():
			stop_movement()
			return
		next_point = path[path_index]

	var dir = (next_point - global_position).normalized()
	velocity = dir * move_speed
	velocity = move_and_slide(velocity)
	update_anim(dir)


func stop_movement() -> void:
	velocity = Vector2.ZERO
	# Only run move_and_slide if there is residual physics movement needed
	var _v = move_and_slide(velocity)
	play_idle_animation()


func change_state(new_state) -> void:
	if state == new_state:
		return

	var old_state = state
	state = new_state
	
	search_timer = 0.0
	lost_sight_timer = 0.0
	repath_timer = 0.0
	path_index = 0
	path = PoolVector2Array()
	path_target = Vector2.INF 

	velocity = Vector2.ZERO
	
	# FIX: Explicitly play "idle_st_d" when transitioning into SEARCH after losing sight
	if new_state == State.SEARCH and old_state == State.CHASE:
		last_direction = "d"
		play_anim("idle_st_d")
	else:
		play_idle_animation()


func can_see_player() -> bool:
	if global_position.distance_to(player.global_position) > vision_range:
		return false

	var space_state = get_world_2d().direct_space_state
	var result = space_state.intersect_ray(
		global_position,
		player.global_position,
		[self],
		collision_mask
	)

	if result:
		return result.collider.is_in_group("player")

	return true


func generate_random_patrol_points() -> void:
	patrol_points.clear()
	var anchor = home_position if home_position != Vector2.ZERO else global_position
	
	for i in range(2):
		var point = anchor
		for j in range(20):
			var random_point = anchor + Vector2(rand_range(-150, 150), rand_range(-150, 150))
			var test_path = nav.get_simple_path(global_position, random_point, false)
			if test_path.size() > 1:
				point = random_point
				break
		patrol_points.append(point)
	patrol_index = 0


func update_anim(dir: Vector2) -> void:
	if dir.length_squared() < 0.01:
		play_idle_animation()
		return

	if state == State.CHASE:
		play_run_animation(dir)
	else:
		play_walk_animation(dir)


func play_anim(anim_name: String) -> void:
	if anim.animation != anim_name or !anim.is_playing():
		anim.play(anim_name)


func play_walk_animation(dir: Vector2) -> void:
	if abs(dir.x) > abs(dir.y):
		if dir.x > 0:
			play_anim("w_r_d")
			last_direction = "r"
		else:
			play_anim("w_l_d")
			last_direction = "l"
	else:
		if dir.y > 0:
			play_anim("w_d_d")
			last_direction = "d"
		else:
			play_anim("w_u_d")
			last_direction = "up"


func play_run_animation(dir: Vector2) -> void:
	if abs(dir.x) > abs(dir.y):
		if dir.x > 0:
			play_anim("r_r_d")
			last_direction = "r"
		else:
			play_anim("r_l_d")
			last_direction = "l"
	else:
		if dir.y > 0:
			play_anim("r_d_d")
			last_direction = "d"
		else:
			play_anim("r_u_d")
			last_direction = "up"


func play_idle_animation() -> void:
	match last_direction:
		"d":
			play_anim("idle_st_d")
		"l":
			play_anim("idle_st_l")
		"r":
			play_anim("idle_st_r")
		"up":
			play_anim("idle_st_up")
