extends Node

# ────────────────────────────────────────────────────────────────────
#  HOW TO SET UP
#  1. Attach this script to a Node in your main scene (e.g. "GameManager")
#  2. Fill in the four @export node-paths in the Inspector so this script
#     can find the Player, the Enemies group, the Coins group, and the
#     arena bounds.
#  3. Add rl_bridge.gd as an Autoload named "RLBridge" in
#     Project → Project Settings → Autoload.
# ────────────────────────────────────────────────────────────────────

# ── scene references (set these in the Inspector) ────────────────────
@export var player_path    : NodePath          # your CharacterBody2D player
@export var arena_rect : Rect2 = Rect2(0, 0, 1024, 576)
#   ^ set to your actual arena pixel bounds

# group names (assign these groups in the Godot editor to your nodes)
const ENEMY_GROUP = "enemies"
const COIN_GROUP  = "coins"

# ── reward tuning ────────────────────────────────────────────────────
const REWARD_COIN_COLLECT  =  1.0
const REWARD_ALL_COINS     =  5.0   # bonus when last coin grabbed
const REWARD_DEATH         = -5.0
const REWARD_STEP          = -0.002 # tiny time penalty to encourage speed
const REWARD_CLOSER_COIN   =  0.05  # small shaping: getting nearer a coin

# ── internal state ────────────────────────────────────────────────────
var _player          : CharacterBody2D
var _coins_total     : int   = 0
var _coins_remaining : int   = 0
var _episode_done    : bool  = false
var _prev_nearest_coin_dist : float = INF
var _step            : int   = 0
const MAX_STEPS      : int   = 4000  # force-reset if agent gets stuck

signal episode_ended(total_reward: float, coins_collected: int, steps: int)

var _episode_reward : float = 0.0

# ────────────────────────────────────────────────────────────────────
func _ready() -> void:
	_player = get_node(player_path)
	_reset_episode()

func _physics_process(_delta: float) -> void:
	if _episode_done:
		return

	_step += 1

	# ── build observation ────────────────────────────────────────────
	var obs := _build_observation()

	# ── send obs, get action (bridge writes to RLBridge.current_action)
	RLBridge.send_obs_get_action(obs)

	# ── check terminal conditions ────────────────────────────────────
	var reward : float = REWARD_STEP

	# death by enemy collision is detected via signal (see _on_player_died)
	# death by spike is handled the same way

	if _coins_remaining == 0:
		reward += REWARD_ALL_COINS
		_end_episode(reward)
		return

	if _step >= MAX_STEPS:
		_end_episode(reward)
		return

	# ── coin-approach shaping ────────────────────────────────────────
	var nd := _nearest_coin_distance()
	if _prev_nearest_coin_dist < INF:
		if nd < _prev_nearest_coin_dist:
			reward += REWARD_CLOSER_COIN
	_prev_nearest_coin_dist = nd

	_episode_reward += reward

	# send reward info back to Python as part of next obs,
	# but we also embed it right now in a lightweight status packet
	# (Python will read it on the NEXT send_obs_get_action call
	#  because obs already carries reward + done fields)

# ────────────────────────────────────────────────────────────────────
#  Called by coin Area2D → body_entered signal, connected in editor
#  (select each Coin scene → Area2D → body_entered → game_manager._on_coin_collected)
func _on_coin_collected(body: Node, reward_override: float = REWARD_COIN_COLLECT) -> void:
	if body != _player:
		return
	_coins_remaining -= 1
	_episode_reward  += reward_override

# Called by enemy/spike Area2D → body_entered signal
func _on_player_died() -> void:
	if _episode_done:
		return
	_episode_reward += REWARD_DEATH
	_end_episode(0.0)

# ────────────────────────────────────────────────────────────────────
func _build_observation() -> Dictionary:
	var pw   : float = arena_rect.size.x
	var ph   : float = arena_rect.size.y
	var ppos : Vector2 = _player.global_position
	var pvel : Vector2 = _player.velocity

	# normalise position to [-1, 1]
	var nx   : float = ((ppos.x - arena_rect.position.x) / pw) * 2.0 - 1.0
	var ny   : float = ((ppos.y - arena_rect.position.y) / ph) * 2.0 - 1.0
	var nvx  : float = clamp(pvel.x / 400.0, -1.0, 1.0)
	var nvy  : float = clamp(pvel.y / 600.0, -1.0, 1.0)
	var on_floor : float = 1.0 if _player.is_on_floor() else 0.0

	# nearest enemy delta (normalised)
	var ne_dx : float = 0.0
	var ne_dy : float = 0.0
	var best_e_dist : float = INF
	for enemy in get_tree().get_nodes_in_group(ENEMY_GROUP):
		var d : Vector2 = enemy.global_position - ppos
		if d.length() < best_e_dist:
			best_e_dist = d.length()
			ne_dx = clamp(d.x / pw, -1.0, 1.0)
			ne_dy = clamp(d.y / ph, -1.0, 1.0)

	# nearest coin delta (normalised)
	var nc_dx : float = 0.0
	var nc_dy : float = 0.0
	var best_c_dist : float = INF
	for coin in get_tree().get_nodes_in_group(COIN_GROUP):
		var d : Vector2 = coin.global_position - ppos
		if d.length() < best_c_dist:
			best_c_dist = d.length()
			nc_dx = clamp(d.x / pw, -1.0, 1.0)
			nc_dy = clamp(d.y / ph, -1.0, 1.0)

	_prev_nearest_coin_dist = best_c_dist

	return {
		"obs": [nx, ny, nvx, nvy, on_floor, ne_dx, ne_dy, nc_dx, nc_dy],
		"reward": _episode_reward,    # cumulative so far (Python can diff it)
		"done":   _episode_done,
		"coins_left": _coins_remaining,
		"step": _step
	}

# ────────────────────────────────────────────────────────────────────
func _nearest_coin_distance() -> float:
	var ppos : Vector2 = _player.global_position
	var best : float   = INF
	for coin in get_tree().get_nodes_in_group(COIN_GROUP):
		var d : float = (coin.global_position - ppos).length()
		if d < best:
			best = d
	return best

func _end_episode(extra_reward: float) -> void:
	_episode_reward += extra_reward
	_episode_done    = true

	# tell Python the episode is over
	var final_obs         := _build_observation()
	final_obs["done"]     = true
	final_obs["reward"]   = _episode_reward
	RLBridge.send_obs_get_action(final_obs)

	emit_signal("episode_ended", _episode_reward, _coins_total - _coins_remaining, _step)
	print("[GameManager] episode done | reward=%.2f | coins=%d/%d | steps=%d" \
		% [_episode_reward, _coins_total - _coins_remaining, _coins_total, _step])

	# wait a moment then reset
	await get_tree().create_timer(0.3).timeout
	_reset_episode()

func _reset_episode() -> void:
	_episode_done    = false
	_episode_reward  = 0.0
	_step            = 0
	_prev_nearest_coin_dist = INF

	# reload the scene to reset positions of player, enemies, coins
	get_tree().reload_current_scene()

var score = 0
func add_coin():
	score+=1
	print(score)
