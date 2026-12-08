extends "res://scripts/dialogue_scene.gd"
## The story script's Scene 9, "We see your face": the detective stops pretending. He tells the
## player, not the hero, that the game reads their face, and the "camera on" light appears.

const NEXT_SCENE := "res://scenes/scene5.tscn"
## The second picture: the detective smiling, the camera on the ceiling.
const WATCHING := "res://backgrounds/scene5.webp"


func _setup() -> void:
	Sound.play_music("room")  # the interrogation room: the lamp's buzz
	# The detective leans in at the centre and the door is centre-right; a narrower box
	# sits on the plain wall right of the door, level with his face.
	place_box(Vector2(900, 180), 348.0)
	set_queue([
		{"who": "Detective", "text": "Good. You have learned something today."},
		{"who": "Detective", "text": "You understand now that emotions must be controlled."},
		{"who": "Detective", "text": "But every muscle in your face is visible. Around the eyes. At the corner of the mouth. Even when you try to hold it."},
		{"who": "Detective", "text": "...", "music": ""},  # the room goes silent
		{"text": "He is not looking at the hero. He is looking at you, through the screen.",
		 "bg": WATCHING, "camera": true, "sfx": "camera_on", "music": "dread"},
		{"who": "Detective", "text": "Yes, you. On the other side."},
		{"who": "Detective", "text": "Your face is the only thing that talks."},
		{"who": "Detective", "text": "Now. Let's talk seriously. Once more."},
	])


## The line marked "camera" turns on the light, at the moment he looks out of the screen.
func _on_line_shown() -> void:
	if queue[step].get("camera", false):
		show_camera_light()


func _on_queue_finished() -> void:
	go_to(NEXT_SCENE)
