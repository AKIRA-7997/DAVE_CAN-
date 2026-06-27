extends KinematicBody2D

enum State {
	PATROL,
	CHASE,
	SEARCH
}

export(float) var patrol_speed := 70.0
export(float) var chase_speed := 155.0
export(float) var search_speed := 95.0

export(float) var vision_range := 520.0
export(float) var search_duration := 6.0
export(float) var arrival_tolerance := 14.0
export(float) var lose_sight_buffer := 3.5
export(float) var repath_interval := 0.12

# ---- Buff system ----
export(float) var buff_interval := 45.0          # how often a buff roll happens
export(int) var max_buff_stacks := 3             # max stacks PER buff type
export(float) var vision_buff_amount := 100.0    # flat vision added per stack
export(float) var speed_buff_percent := 0.15     # +15% speed per stack
export(float) var reaction_buff_percent := 0.20  # -20% lose_sight_buffer / repath_interval per stack
export(int) var buffs_per_roll_min := 1
export(int) var buffs_per_roll_max := 2
export(Color) var buff_flash_color := Color(1.0, 0.25, 0.25)
export(float) var buff_flash_duration := 0.3

var buff_timer := 0.0

# base values captured at _ready(), so buffs always compute off the original numbers
var base_vision_range := 0.0
var base_patrol_speed := 0.0
var base_chase_speed := 0.0
var base_search_speed := 0.0
var base_lose_sight_buffer := 0.0
var base_repath_interval := 0.0

# independent stack counters so one buff type maxing out doesn't block the others
var vision_stacks := 0
var speed_stacks := 0
var reaction_stacks := 0
# ---- end buff system ----

var player: Node2D = null
var velocity: Vector2 = Vector2.ZERO

var state = State.PATROL

var patrol_points = [
	Vector2(300, 200),
	Vector2(700, 200)
]
var patrol_index := 0

var last_seen_position := Vector2.ZERO
var search_timer := 0.0
var lost_sight_timer := 0.0
var repath_timer := 0.0

var path: PoolVector2Array = PoolVector2Array()
var path_index := 0
var path_target := Vector2.INF

onready var anim = $AnimatedSprite
onready var nav = get_parent().get_node("Navigation2D")


func _ready() -> void:
	randomize()

	# snapshot the original stats so buffs always scale off the true base values
	base_vision_range = vision_range
	base_patrol_speed = patrol_speed
	base_chase_speed = chase_speed
	base_search_speed = search_speed
	base_lose_sight_buffer = lose_sight_buffer
	base_repath_interval = repath_interval

	var players = get_tree().get_nodes_in_group("player")
	if players.size() > 0:
		player = players[0]
	play_idle_animation()


func _physics_process(delta: float) -> void:
	buff_timer += delta
	if buff_timer >= buff_interval:
		buff_timer = 0.0
		roll_for_buff()

	if !is_instance_valid(player):
		velocity = Vector2.ZERO
		var _v = move_and_slide(velocity)
		play_idle_animation()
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


# ---------------- Buff system ----------------

func roll_for_buff() -> void:
	var available_types := []
	if vision_stacks < max_buff_stacks:
		available_types.append("vision")
	if speed_stacks < max_buff_stacks:
		available_types.append("speed")
	if reaction_stacks < max_buff_stacks:
		available_types.append("reaction")

	if available_types.empty():
		return  # fully maxed out on every buff type

	available_types.shuffle()

	var roll_count = clamp(buffs_per_roll_min + (randi() % (buffs_per_roll_max - buffs_per_roll_min + 1)), 1, available_types.size())

	var applied := []
	for i in range(roll_count):
		var buff_type = available_types[i]
		apply_buff(buff_type)
		applied.append(buff_type)

	play_buff_feedback()
	print("Enemy buffed: ", applied, " | vision_stacks=", vision_stacks, " speed_stacks=", speed_stacks, " reaction_stacks=", reaction_stacks)


func apply_buff(buff_type: String) -> void:
	match buff_type:
		"vision":
			vision_stacks += 1
			vision_range = base_vision_range + vision_buff_amount * vision_stacks

		"speed":
			speed_stacks += 1
			var mult = 1.0 + speed_buff_percent * speed_stacks
			patrol_speed = base_patrol_speed * mult
			chase_speed = base_chase_speed * mult
			search_speed = base_search_speed * mult

		"reaction":
			reaction_stacks += 1
			var factor = max(0.0, 1.0 - reaction_buff_percent * reaction_stacks)
			lose_sight_buffer = max(0.5, base_lose_sight_buffer * factor)
			repath_interval = max(0.02, base_repath_interval * factor)


func play_buff_feedback() -> void:
	# quick color flash so the buff is visible; safe even if anim is mid-animation
	if anim == null:
		return
	var original_modulate = anim.modulate
	anim.modulate = buff_flash_color
	yield(get_tree().create_timer(buff_flash_duration), "timeout")
	if is_instance_valid(anim):
		anim.modulate = original_modulate

# -------------- end buff system ---------------


func handle_patrol(delta: float, can_see: bool) -> void:
	if can_see:
		change_state(State.CHASE)
		return

	var target = patrol_points[patrol_index]
	if global_position.distance_to(target) <= arrival_tolerance:
		patrol_index = (patrol_index + 1) % patrol_points.size()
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
		velocity = Vector2.ZERO
		var _v = move_and_slide(velocity)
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
			velocity = Vector2.ZERO
			var _v = move_and_slide(velocity)
			play_idle_animation()
		return

	var next_point = path[path_index]
	if global_position.distance_to(next_point) <= arrival_tolerance:
		path_index += 1
		if path_index >= path.size():
			velocity = Vector2.ZERO
			var _v = move_and_slide(velocity)
			play_idle_animation()
			return
		next_point = path[path_index]

	var dir = (next_point - global_position).normalized()
	velocity = dir * move_speed
	velocity = move_and_slide(velocity)
	update_anim(dir)


func stop_movement() -> void:
	velocity = Vector2.ZERO
	var _v = move_and_slide(velocity)
	play_idle_animation()


func change_state(new_state) -> void:
	if state == new_state:
		return

	state = new_state
	search_timer = 0.0
	lost_sight_timer = 0.0
	repath_timer = 0.0
	path_index = 0
	path = PoolVector2Array()

	velocity = Vector2.ZERO
	var _v = move_and_slide(velocity)
	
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


func update_anim(dir: Vector2) -> void:
	if dir.length_squared() < 0.01:
		play_idle_animation()
		return

	var next_anim = ""

	if abs(dir.x) > abs(dir.y):
		if dir.x > 0:
			next_anim = "walk_R"
		else:
			next_anim = "walk_L"
	else:
		if dir.y > 0:
			next_anim = "walk_D"
		else:
			next_anim = "walk_U"

	if anim.animation != next_anim:
		anim.play(next_anim)


func play_idle_animation() -> void:
	# Cleaned up to play only your exact "idle" animation
	if anim.frames.has_animation("idle"):
		if anim.animation != "idle":
			anim.play("idle")
