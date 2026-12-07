class_name BattleAudio
extends Node

const AMBIENCE := preload("res://assets/audio/battle/ambience.wav")
const SOUNDS := {
	"melee": preload("res://assets/audio/battle/melee.wav"),
	"arrow": preload("res://assets/audio/battle/arrow.wav"),
	"critical": preload("res://assets/audio/battle/critical.wav"),
	"death": preload("res://assets/audio/battle/death.wav"),
	"heal": preload("res://assets/audio/battle/heal.wav"),
	"explosion": preload("res://assets/audio/battle/explosion.wav"),
	"ice": preload("res://assets/audio/battle/ice.wav"),
	"lightning": preload("res://assets/audio/battle/lightning.wav"),
	"arcane": preload("res://assets/audio/battle/arcane.wav"),
	"summon": preload("res://assets/audio/battle/summon.wav"),
	"start": preload("res://assets/audio/battle/start.wav"),
	"victory": preload("res://assets/audio/battle/victory.wav"),
	"defeat": preload("res://assets/audio/battle/defeat.wav"),
}
const COOLDOWNS_MS := {
	"melee": 65,
	"arrow": 80,
	"critical": 120,
	"death": 110,
	"heal": 180,
	"explosion": 140,
	"ice": 160,
	"lightning": 130,
	"arcane": 140,
	"summon": 160,
}
const VOLUMES_DB := {
	"melee": -13.0,
	"arrow": -14.0,
	"critical": -9.0,
	"death": -12.0,
	"heal": -12.0,
	"explosion": -10.0,
	"ice": -12.0,
	"lightning": -11.0,
	"arcane": -13.0,
	"summon": -12.0,
	"start": -8.0,
	"victory": -7.0,
	"defeat": -7.0,
}

var _battle: BattleSystem
var _active: bool = false
var _players: Array[AudioStreamPlayer] = []
var _ambience: AudioStreamPlayer
var _last_played: Dictionary = {}
var _next_player: int = 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	for index in range(16):
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)
	_ambience = AudioStreamPlayer.new()
	_ambience.volume_db = -22.0
	var loop := AMBIENCE.duplicate() as AudioStreamWAV
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_begin = 0
	loop.loop_end = int(loop.get_length() * loop.mix_rate)
	_ambience.stream = loop
	add_child(_ambience)

func start_battle(battle: BattleSystem) -> void:
	stop_effects()
	_battle = battle
	_active = true
	_last_played.clear()
	_play("start")
	_ambience.play()

func handle_event(event: Dictionary) -> void:
	if not _active:
		return
	match str(event.get("kind", "")):
		"attack":
			_play("arrow" if _is_archer(int(event.get("source", 0))) else "melee")
		"critical":
			_play("critical")
		"death":
			_play("death")
		"heal":
			_play("heal")
		"aoe":
			_play("explosion")
		"spell":
			_play(_spell_sound(str(event.get("spell_kind", ""))))

func finish_battle(victory: bool) -> void:
	if not _active:
		return
	_active = false
	_battle = null
	_ambience.stop()
	_play("victory" if victory else "defeat")

func stop_effects() -> void:
	_active = false
	_battle = null
	if _ambience != null:
		_ambience.stop()
	for player in _players:
		player.stop()

func _play(sound_id: String) -> void:
	if not SOUNDS.has(sound_id):
		return
	var now := Time.get_ticks_msec()
	var cooldown := int(COOLDOWNS_MS.get(sound_id, 0))
	if now - int(_last_played.get(sound_id, -cooldown)) < cooldown:
		return
	_last_played[sound_id] = now
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stop()
	player.stream = SOUNDS[sound_id]
	player.volume_db = float(VOLUMES_DB.get(sound_id, -12.0))
	player.pitch_scale = _rng.randf_range(0.94, 1.06) if sound_id in ["melee", "arrow", "death"] else 1.0
	player.play()

func _is_archer(source_uid: int) -> bool:
	if _battle == null:
		return false
	for unit in _battle.units:
		if unit.uid == source_uid:
			return unit.data.id in ["archer", "enemy_archer"]
	return false

func _spell_sound(spell_kind: String) -> String:
	match spell_kind:
		"lightning":
			return "lightning"
		"heal_area", "revive":
			return "heal"
		"freeze_all", "ice":
			return "ice"
		"burst", "fire_wall", "meteor_hit":
			return "explosion"
		"summon":
			return "summon"
		_:
			return "arcane"
