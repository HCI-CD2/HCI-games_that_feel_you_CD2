extends Node
## Autoload: plays the game's sounds, so any scene can write Sound.play_music("hum")
## or Sound.play_sfx("click"). The sound files are made by tools/make_sounds.py.
##
## Music is one looping background sound at a time; changing it fades the old one out and the
## new one in. Effects are short sounds played once; several can overlap.
## Browsers only allow sound after the player's first click or key press, so the very first
## line of the game may be silent. Godot starts the sound by itself once the player interacts.

const FOLDER := "res://sounds/%s.wav"
const FADE_SECONDS := 1.2
const SILENT_DB := -40.0  # quiet enough to count as off; -80 would make the fade sound abrupt
const EFFECT_PLAYERS := 4  # how many effects can play at the same moment

## How loud each sound plays, in decibels (0 = as recorded, -6 = about half as loud).
const VOLUME_DB := {
	"hum": -6.0, "drone": -4.0, "heartbeat": -2.0, "music_box": -6.0,
	"scare": 0.0, "tick": -14.0, "click": -8.0,
}

var _music: AudioStreamPlayer
var _music_name := ""
var _fade: Tween  # the running music fade, kept so a newer one can stop it
var _effects: Array[AudioStreamPlayer] = []
var _next_effect := 0


func _ready() -> void:
	# Keep playing while the game is paused or a scene is changing.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	add_child(_music)
	for i in EFFECT_PLAYERS:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_effects.append(player)


## Fades to the named looping sound. "" fades to silence. Asking for what is already
## playing does nothing, so every scene can ask for its music without restarting it.
func play_music(sound_name: String) -> void:
	if sound_name == _music_name:
		return
	_music_name = sound_name
	_stop_fade()
	_fade = create_tween()
	if _music.playing:
		_fade.tween_property(_music, "volume_db", SILENT_DB, FADE_SECONDS / 2.0)
	if sound_name == "":
		_fade.tween_callback(_music.stop)
		return
	_fade.tween_callback(_start_music.bind(sound_name))
	_fade.tween_property(_music, "volume_db", VOLUME_DB.get(sound_name, 0.0), FADE_SECONDS / 2.0)


## Swaps in the new loop at silent volume, ready to fade in.
func _start_music(sound_name: String) -> void:
	var stream := _load(sound_name)
	if stream == null:
		return
	_music.stream = stream
	_music.volume_db = SILENT_DB
	_music.play()


## Stops the music at once, with no fade. For hard cuts, like the moment before the scare.
func cut_music() -> void:
	_music_name = ""
	_stop_fade()
	_music.stop()


## Stops a music fade that is still running, so two fades never fight over the volume.
func _stop_fade() -> void:
	if _fade:
		_fade.kill()


## Plays a short sound once. Uses the players in turn, so a new effect doesn't cut off
## one that's still ringing.
func play_sfx(sound_name: String) -> void:
	var stream := _load(sound_name)
	if stream == null:
		return
	var player := _effects[_next_effect]
	_next_effect = (_next_effect + 1) % EFFECT_PLAYERS
	player.stream = stream
	player.volume_db = VOLUME_DB.get(sound_name, 0.0)
	player.play()


## Loads sounds/<name>.wav, or returns null (with a warning) if it's missing.
## Whether a sound loops is set in its import settings, not here: hum, drone and heartbeat
## have "Loop Mode: Forward" (edit/loop_mode=2 in sounds/<name>.wav.import).
func _load(sound_name: String) -> AudioStream:
	var path := FOLDER % sound_name
	if not ResourceLoader.exists(path):
		push_warning("Missing sound: " + path)
		return null
	return load(path)

