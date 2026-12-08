extends Node
## Autoload: plays the game's sounds, so any scene can write Sound.play_music("room")
## or Sound.play_sfx("click"). The sound files are made by tools/elevenlabs_sounds.py;
## sounds/README.md lists them and says where each one plays.
##
## Music is one looping background sound at a time; changing it fades the old one out and the
## new one in. Effects are short sounds played once; several can overlap.
## A sound whose file is missing is skipped, so the game still runs without it.
## Browsers only allow sound after the player's first click or key press, so the very first
## line of the game may be silent. Godot starts the sound by itself once the player interacts.

const FOLDER := "res://sounds/%s.wav"
const FADE_SECONDS := 1.2
const SILENT_DB := -40.0  # quiet enough to count as off; -80 would make the fade sound abrupt
const EFFECT_PLAYERS := 4  # how many effects can play at the same moment

## How loud each sound plays, in decibels (0 = as recorded, -6 = about half as loud).
## tools/elevenlabs_sounds.py saves every file at the same loudness, so this table alone
## decides the mix: to make one sound quieter or louder, change its number here.
const VOLUME_DB := {
	# background sounds (they loop)
	"city": -10.0, "room": -14.0, "dread": -9.0, "heartbeat": -5.0, "bus": -8.0, "music_box": -8.0,
	# story effects
	"scare": 0.0, "fall": -4.0, "cell_door": -3.0, "door": -6.0, "knock": -6.0,
	"puppy_cry": -8.0, "puppy_happy": -8.0, "camera_on": -10.0, "bag": -12.0, "box_open": -10.0,
	# the text tick and the answer click
	"tick": -18.0, "click": -12.0,
}

var _music: AudioStreamPlayer
var _music_name := ""
var _fade: Tween  # the running music fade, kept so a newer one can stop it
var _effects: Array[AudioStreamPlayer] = []
var _next_effect := 0
var _missing: Array[String] = []  # sounds already reported as missing, so each is named once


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
	# Background sounds repeat: when the file ends, it starts again from the beginning.
	# (Set here and not in each file's import settings, so a new file needs no extra step.)
	var wav := stream as AudioStreamWAV
	if wav:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(wav.get_length() * wav.mix_rate)  # the loop ends at the last sample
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


## Loads sounds/<name>.wav, or returns null if it's missing (with one warning per sound,
## not one every time it is asked for).
func _load(sound_name: String) -> AudioStream:
	var path := FOLDER % sound_name
	if not ResourceLoader.exists(path):
		if sound_name not in _missing:
			_missing.append(sound_name)
			push_warning("Missing sound: " + path)
		return null
	return load(path)

