extends Node
## Turns what happened in a step into sounds.
##
## The rules say what happened (rules.events); which sound that makes, and
## whether it makes one at all, is decided here. To change how the game
## sounds, change this file and the files in assets/sounds.

const Rules := preload("res://core/rules.gd")

const BIRD := preload("res://assets/sounds/bird.wav")
const BONUS := preload("res://assets/sounds/bonus.wav")
const BOOM1 := preload("res://assets/sounds/boom1.wav")
const BOOM2 := preload("res://assets/sounds/boom2.wav")
const CLASH := preload("res://assets/sounds/screech.wav")
const EGG := preload("res://assets/sounds/scrape2.wav")
const FLAP := preload("res://assets/sounds/flap.wav")
const FLAP2 := preload("res://assets/sounds/flap2.wav")
const GRATE := preload("res://assets/sounds/grate.wav")
const LIGHTNING := preload("res://assets/sounds/lightning.wav")
const MUSIC := preload("res://assets/sounds/music.wav")
const SPAWN := preload("res://assets/sounds/spawn.wav")
const SPLASH := preload("res://assets/sounds/splash.wav")
const WALL := preload("res://assets/sounds/wall.wav")

const VOICES := 16
# A bird that goes mad under a ledge flaps every step, and every flap is
# heard, as it is seen: softly, one running into the next, and never two
# quite alike, so that they do not add up to a rattle.
const ENEMY_FLAP_VOLUME := 0.22
const ENEMY_FLAP_PITCHES := Vector2(0.93, 1.07)
# A footstep is a landing in small: the same sound, softer, and the two feet
# do not sound alike.
const FOOTSTEP_VOLUME := 0.5
const STRIDES: Array[int] = [4, 7]  # the rider's pictures with the legs apart, to the right and to the left
const FOOT_PITCHES := Vector2(1.08, 0.92)
# An egg that lands this fast (sixteenths of a pixel a step) knocks at full
# volume, a slower one softer.
const LOUD_EGG_SPEED := 128.0
const WALL_FADE := 0.2  # seconds the wall's grind takes to die away

var _voices: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _second_foot: bool = false
var _striding: bool = false
var _wall: AudioStreamPlayer = AudioStreamPlayer.new()
var _wall_held: bool = false


func _ready() -> void:
	_shape_the_room()
	for i: int in VOICES:
		var voice: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)

	var grind: AudioStreamWAV = WALL.duplicate()
	grind.loop_mode = AudioStreamWAV.LOOP_FORWARD
	grind.loop_begin = 0
	grind.loop_end = int(grind.get_length() * grind.mix_rate)
	_wall.stream = grind
	add_child(_wall)


## Plays what a step's events call for.
func play_events(events: Array[Dictionary]) -> void:
	var enemy_flapped: bool = false
	var egg_knock: float = 0.0

	for event: Dictionary in events:
		match event["kind"]:
			Rules.EV_LIGHTNING:
				_play(LIGHTNING)
			Rules.EV_GAME_OVER:
				_play(MUSIC)
			Rules.EV_PLAYER_STEP:
				pass  # heard when the legs are seen to do it: follow_the_feet()
			Rules.EV_PLAYER_SKID:
				pass  # no sound yet: the skid tried so far was wrong
			Rules.EV_PLAYER_LANDED, Rules.EV_PLAYER_HIT_LEDGE, Rules.EV_PLAYER_HIT_ROOF:
				_play(GRATE)
			Rules.EV_PLAYER_HIT_LAVA:
				_play(SPLASH if event["falling"] else BIRD)
			Rules.EV_PLAYER_BONES:
				_play(BOOM1)
			Rules.EV_PLAYER_FLAP:
				_play(FLAP)
			Rules.EV_PLAYER_KILLED, Rules.EV_ENEMY_KILLED:
				_play(BOOM2)
			Rules.EV_JOUST_DRAW:
				_play(CLASH)
			Rules.EV_EGG_CAUGHT, Rules.EV_EYE_KILLED:
				_play(BONUS)
			Rules.EV_ENEMY_SPAWN:
				_play(SPAWN)
			Rules.EV_ENEMY_HIT_LAVA:
				_play(SPLASH)
			Rules.EV_ENEMY_FLAP:
				enemy_flapped = true
			Rules.EV_ENEMY_SCRAPE:
				# Only an egg knocks on stone. A bird bumping along a ledge
				# says nothing the player needs to hear.
				if event["egg"]:
					var speed: float = absf(float(event["speed"]))
					egg_knock = maxf(egg_knock, minf(1.0, speed / LOUD_EGG_SPEED))

	if enemy_flapped:
		_play(FLAP2, ENEMY_FLAP_VOLUME, randf_range(ENEMY_FLAP_PITCHES.x, ENEMY_FLAP_PITCHES.y))
	if egg_knock > 0.0:
		_play(EGG, egg_knock)


## A footstep for every stride the picture shows, from the first. (The
## original's walking sound waits until the rider is at full speed, so the
## first stride would be silent.) Call it after every step of the rules.
func follow_the_feet(player: Rules.PlayerState) -> void:
	var strides: bool = player.mode == Rules.WALKING and player.src_num in STRIDES
	if strides and not _striding:
		_play(GRATE, FOOTSTEP_VOLUME, FOOT_PITCHES.y if _second_foot else FOOT_PITCHES.x)
		_second_foot = not _second_foot
	_striding = strides


## The wall grinds for as long as it is held, then dies away.
func hold_wall(held: bool) -> void:
	if held == _wall_held:
		return
	_wall_held = held
	if held:
		_wall.volume_db = 0.0
		_wall.play()
	else:
		var fade: Tween = create_tween()
		fade.tween_property(_wall, "volume_db", -60.0, WALL_FADE)
		fade.tween_callback(_wall.stop)


func _play(sound: AudioStream, volume: float = 1.0, pitch: float = 1.0) -> void:
	var voice: AudioStreamPlayer = _a_voice()
	voice.stream = sound
	voice.volume_db = linear_to_db(volume)
	voice.pitch_scale = pitch
	voice.play()


# A voice that is silent, so that many short sounds do not cut a long one
# short. When every voice is busy, the one whose turn it is.
func _a_voice() -> AudioStreamPlayer:
	for i: int in VOICES:
		var voice: AudioStreamPlayer = _voices[(_next_voice + i) % VOICES]
		if not voice.playing:
			_next_voice = (_next_voice + i + 1) % VOICES
			return voice
	var taken: AudioStreamPlayer = _voices[_next_voice]
	_next_voice = (_next_voice + 1) % VOICES
	return taken


# A little room around every sound, and a limiter so that many at once stay
# clean. The sound files are made 6 dB under this limiter.
func _shape_the_room() -> void:
	var master: int = AudioServer.get_bus_index(&"Master")
	if AudioServer.get_bus_effect_count(master) > 0:
		return
	var room: AudioEffectReverb = AudioEffectReverb.new()
	room.room_size = 0.35
	room.damping = 0.6
	room.dry = 1.0
	room.wet = 0.12
	AudioServer.add_bus_effect(master, room)
	var limiter: AudioEffectHardLimiter = AudioEffectHardLimiter.new()
	limiter.pre_gain_db = 6.0
	limiter.ceiling_db = -0.3
	AudioServer.add_bus_effect(master, limiter)
