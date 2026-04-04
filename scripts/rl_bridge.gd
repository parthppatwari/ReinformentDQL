extends Node

# ── connection settings ──────────────────────────────────────────────
const HOST       = "127.0.0.1"
const PORT       = 9999
const RECONNECT_DELAY = 2.0          # seconds before retrying on failure

# ── action constants (matches Python side) ───────────────────────────
const ACTION_IDLE  = 0
const ACTION_LEFT  = 1
const ACTION_RIGHT = 2
const ACTION_JUMP  = 3

# ── internal state ───────────────────────────────────────────────────
var _socket        : StreamPeerTCP = null
var _connected     : bool          = false
var _reconnect_timer : float       = 0.0
var current_action : int           = ACTION_IDLE   # read by player.gd

# ── called by game_manager.gd each physics frame ─────────────────────
# obs_dict must be a Dictionary that is JSON-serialisable
func send_obs_get_action(obs_dict: Dictionary) -> int:
	if not _connected:
		current_action = ACTION_IDLE
		return ACTION_IDLE

	# ── send observation ──────────────────────────────────────────────
	var json_str : String = JSON.stringify(obs_dict) + "\n"
	var err = _socket.put_data(json_str.to_utf8_buffer())
	if err != OK:
		_on_disconnect()
		return ACTION_IDLE

	# ── receive action (blocking poll) ───────────────────────────────
	var raw   : String = ""
	var deadline : int = Time.get_ticks_msec() + 100   # 100 ms timeout

	while Time.get_ticks_msec() < deadline:
		_socket.poll()
		var available : int = _socket.get_available_bytes()
		if available > 0:
			var result = _socket.get_partial_data(available)
			if result[0] == OK:
				raw += result[1].get_string_from_utf8()
			if raw.contains("\n"):
				break

	if raw.is_empty():
		return ACTION_IDLE

	var line   : String = raw.strip_edges()
	var parsed          = JSON.parse_string(line)
	if parsed == null or not parsed.has("action"):
		return ACTION_IDLE

	current_action = int(parsed["action"])
	return current_action

# ── lifecycle ────────────────────────────────────────────────────────
func _ready() -> void:
	_try_connect()

func _process(delta: float) -> void:
	if _connected:
		_socket.poll()
		if _socket.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_on_disconnect()
	else:
		_reconnect_timer -= delta
		if _reconnect_timer <= 0.0:
			_try_connect()

func _try_connect() -> void:
	_socket = StreamPeerTCP.new()
	var err  = _socket.connect_to_host(HOST, PORT)
	if err == OK:
		# poll once to let the OS handshake
		_socket.poll()
		if _socket.get_status() == StreamPeerTCP.STATUS_CONNECTED or \
		   _socket.get_status() == StreamPeerTCP.STATUS_CONNECTING:
			_connected = true
			print("[RLBridge] connected to Python server at %s:%d" % [HOST, PORT])
			return
	_on_disconnect()

func _on_disconnect() -> void:
	_connected          = false
	_reconnect_timer    = RECONNECT_DELAY
	current_action      = ACTION_IDLE
	print("[RLBridge] disconnected – retrying in %.1fs" % RECONNECT_DELAY)
