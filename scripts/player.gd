extends CharacterBody2D

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

const SPEED         = 130.0
const JUMP_VELOCITY = -300.0

# ── set to true to control with keyboard (debug / human play) ────────
@export var human_control : bool = false

func _physics_process(delta: float) -> void:
	# ── gravity ──────────────────────────────────────────────────────
	if not is_on_floor():
		velocity += get_gravity() * delta

	# ── resolve action ────────────────────────────────────────────────
	var direction : float = 0.0
	var want_jump : bool  = false

	if human_control:
		# original keyboard path – unchanged
		want_jump = Input.is_action_just_pressed("jump") and is_on_floor()
		direction = Input.get_axis("move_left", "move_right")
	else:
		# RL path: read from the bridge singleton
		var action : int = RLBridge.current_action
		match action:
			RLBridge.ACTION_LEFT:
				direction = -1.0
			RLBridge.ACTION_RIGHT:
				direction =  1.0
			RLBridge.ACTION_JUMP:
				want_jump = is_on_floor()   # only jump when grounded
			_:
				direction = 0.0             # ACTION_IDLE or unknown

	# ── jump ─────────────────────────────────────────────────────────
	if want_jump:
		velocity.y = JUMP_VELOCITY

	# ── animation ────────────────────────────────────────────────────
	if direction > 0:
		animated_sprite.flip_h = false
	elif direction < 0:
		animated_sprite.flip_h = true

	if is_on_floor():
		if not direction:
			animated_sprite.play("idle")
		else:
			animated_sprite.play("run")
	else:
		animated_sprite.play("jump")

	# ── movement ─────────────────────────────────────────────────────
	if direction:
		velocity.x = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)

	move_and_slide()
