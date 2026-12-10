extends CharacterBody2D


@export var SPEED = 300.0
@export var JUMP_VELOCITY = -400.0
@export var gravity = 1200.0

@export var TENSION_PULL := 22.0      # How hard the ball yanks you when the chain goes tight
@export var SLINGSHOT_FORCE := 800.0  # Speed you launch toward the ball
@export var SWING_FORCE := 500.0      # Left/right pumping speed while hanging from the ball

const LINK_COUNT := 8
const LINK_SPACING := 22.0
const LINK_RADIUS := 4.0
const LINK_HEIGHT := 26.0
const LINK_SCALE := 0.1 #this is the Sprite Sclae
const LINK_MASS := 0.5
const CHAIN_START := Vector2(0, 10) # This IS reletive to the Player, so like it determines if tis connected to the feet or head
const BALL_RADIUS := 40.0
const BALL_SCALE := 0.34
const BALL_MASS := 4.0

const CHAIN_TEXTURE := preload("res://Assets/Chain.png")
const BALL_TEXTURE := preload("res://Assets/HeavyBall.png")

const LAYER_WORLD := 1
const LAYER_PLAYER := 2
const LAYER_CHAIN := 3

var _chain_nodes: Array[Node] = []
var _ball: RigidBody2D
var _ball_locked := false
var _max_reach := (LINK_COUNT * LINK_SPACING) + BALL_RADIUS


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	set_collision_layer_value(LAYER_PLAYER, true)
	set_collision_mask_value(LAYER_WORLD, true)

	_build_chain.call_deferred()


func _exit_tree() -> void:
	for node in _chain_nodes:
		if is_instance_valid(node):
			node.queue_free()


func _build_chain() -> void:
	var previous: PhysicsBody2D = self 
	var joint_pos := global_position + CHAIN_START

	for i in LINK_COUNT:
		var link := _make_link(joint_pos + Vector2(0, LINK_SPACING / 2.0))
		_add_joint(joint_pos, previous, link)
		previous = link
		joint_pos.y += LINK_SPACING

	_ball = _make_ball(joint_pos + Vector2(0, BALL_RADIUS))
	_add_joint(_ball.global_position, previous, _ball)


func _make_link(pos: Vector2) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.mass = LINK_MASS
	body.angular_damp = 1.0
	_set_chain_collision(body)

	var shape := CapsuleShape2D.new()
	shape.radius = LINK_RADIUS
	shape.height = LINK_HEIGHT
	var col := CollisionShape2D.new()
	col.shape = shape
	body.add_child(col)

	var sprite := Sprite2D.new()
	sprite.texture = CHAIN_TEXTURE
	sprite.scale = Vector2.ONE * LINK_SCALE
	body.add_child(sprite)

	_spawn(body, pos)
	return body


func _make_ball(pos: Vector2) -> RigidBody2D:
	var body := RigidBody2D.new()
	body.mass = BALL_MASS
	body.angular_damp = 1.0
	_set_chain_collision(body)

	var shape := CircleShape2D.new()
	shape.radius = BALL_RADIUS
	var col := CollisionShape2D.new()
	col.shape = shape
	body.add_child(col)

	var sprite := Sprite2D.new()
	sprite.texture = BALL_TEXTURE
	sprite.scale = Vector2.ONE * BALL_SCALE
	body.add_child(sprite)

	_spawn(body, pos)
	return body


func _add_joint(pos: Vector2, a: PhysicsBody2D, b: PhysicsBody2D) -> void:
	var joint := PinJoint2D.new()
	_spawn(joint, pos)
	joint.node_a = joint.get_path_to(a)
	joint.node_b = joint.get_path_to(b)
	joint.bias = 0.2


func _set_chain_collision(body: CollisionObject2D) -> void:
	body.collision_layer = 0
	body.collision_mask = 0
	body.set_collision_layer_value(LAYER_CHAIN, true)
	body.set_collision_mask_value(LAYER_CHAIN, false)
	body.set_collision_mask_value(LAYER_PLAYER, false)
	body.set_collision_mask_value(LAYER_WORLD, true)


func _spawn(node: Node2D, pos: Vector2) -> void:
	get_parent().add_child(node)
	node.global_position = pos
	_chain_nodes.append(node)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_ball):
		return

	# 1. LOCK / UNLOCK BALL (Down Arrow / S)
	# Freezes the ball in place so you can hang and swing from it like a grapple anchor
	if Input.is_action_just_pressed("ui_down"):
		_ball_locked = !_ball_locked
		_ball.freeze = _ball_locked
		_ball.modulate = Color.CYAN if _ball_locked else Color.WHITE

	# 2. SLINGSHOT TO BALL (Up Arrow / W)
	# Launches you straight toward the ball and unlocks it so you carry momentum
	if Input.is_action_just_pressed("GoToBall"):
		var dir_to_ball := (_ball.global_position - global_position).normalized()
		velocity = dir_to_ball * SLINGSHOT_FORCE
		_ball_locked = false
		_ball.freeze = false
		_ball.modulate = Color.WHITE

	# 3. TWO-WAY CHAIN TENSION
	# When the chain stretches past max length, the heavy ball pulls YOU
	var to_ball := _ball.global_position - global_position
	var dist := to_ball.length()
	if dist > _max_reach:
		velocity += to_ball.normalized() * (dist - _max_reach) * TENSION_PULL * delta

	if not is_on_floor():
		velocity.y += gravity * delta

	if Input.is_action_just_pressed("Jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var direction := Input.get_axis("moveLeft", "moveRight")
	if _ball_locked and not is_on_floor():
		# Swing momentum while hanging from the locked ball
		velocity.x += direction * SWING_FORCE * delta
	elif direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	move_and_slide()
