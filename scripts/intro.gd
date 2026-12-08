extends "res://scripts/dialogue_scene.gd"
## The opening of the game: how the hero ended up at the police station.
## Text and pictures come from the story script "Script Begging.pdf" (eight scenes, 20 pictures).
##
## The story is written as "beats". One beat is one picture with the lines shown over it:
##   "bg"     which picture: a number, 1 to 20 (backgrounds/intro/intro01.webp ...), or the
##            path of a picture added later, e.g. FIGHT
##   "fade"   true when a new scene starts: the picture comes up from black
##   "top"    true to put the text box at the top, when the picture's subject is at the bottom
##   "lines"  the lines. Plain text is the narrator. Text inside *stars* is the hero's
##            inner voice (shown in italics). A line said out loud is written as
##            {"name": "Neighbor", "text": "..."} and gets a name plate.
##            A line written as {"text": "...", "sfx": "fall"} plays a sound with it, and
##            "music" changes the background sound ("" for silence).

const NEXT_SCENE := "res://scenes/scene1.tscn"
const PICTURE := "res://backgrounds/intro/intro%02d.webp"
## The struggle on the landing, drawn after the first 20 pictures (December).
const FIGHT := "res://backgrounds/intro/fight.webp"

# The text box sits bottom-centre, like subtitles, so it stays clear of the pictures.
const BOX_WIDTH := 760.0
const BOX_UP_FROM_BOTTOM := 230.0
const BOX_DOWN_FROM_TOP := 48.0

var chosen := false  # true once the player has answered the one choice (scene 5)

# Everything up to the choice. The last line here is the question.
var before_choice := [
	# Scene 1: the Age of Calm
	{"bg": 1, "fade": true, "lines": [
		"Humanity entered the Age of Calm a long time ago.",
		"Showing emotion in public is forbidden. Anger, fear, joy are called vices, and everyone is taught to hide them from childhood.",
	]},
	# Scene 2: three losses
	{"bg": 2, "fade": true, "lines": [
		"*First, my mother died. I kept my face still at the funeral, like everyone does.*",
	]},
	{"bg": 3, "lines": [
		"*Then my father. Same face. Same silence.*",
	]},
	{"bg": 4, "lines": [
		"*Then the company let me go. 'Thank you for your calm,' my manager said.*",
	]},
	# Scene 3: the office
	{"bg": 5, "fade": true, "lines": [
		"*Everyone keeps typing. No one looks up. They all know what happened, and not one face shows it.*",
		"*I used to think this was respect. Now it feels like we are all pretending to be furniture.*",
		"*My whole life I was taught that feelings are a weakness. That a calm face is a good face.*",
	]},
	{"bg": 6, "lines": [
		"*But I lost my mother, my father and my job in one year. And I felt nothing I was allowed to show.*",
		"*Is this how it is supposed to be?*",
		"*For the first time, that question did not feel like a crime. Something in my head cracked.*",
	]},
	# Scene 4: the store and the alley
	{"bg": 7, "fade": true, "lines": [
		"*I did not want to go home yet. I stopped at the store and took a bottle of water.*",
		"*The cashier did not look at me. I did not look at her. It was easy, like always.*",
	]},
	{"bg": 8, "lines": [
		{"text": "*I stood at the door. Something small was crying in the alley.*", "sfx": "puppy_cry"},
		"*It sounded like a voice. A voice that wasn't hiding anything.*",
	]},
	# Scene 5: the box
	{"bg": 9, "fade": true, "lines": [
		"*There was a cardboard box by the wall. It was moving.*",
		"*I opened it.*",
	]},
	{"bg": 10, "lines": [
		"*A puppy. So small. Shaking from cold.*",
		"*What am I supposed to do with you?*",
	]},
]

var choices := [
	{"text": "Walk away.", "walk_away": true},
	{"text": "Look closer.", "walk_away": false},
]

# Only after "Walk away". The script gives this as a stage direction, not as a line,
# so the wording here is a placeholder for the story writer to replace.
var walk_away_part := [
	{"bg": 9, "lines": [
		{"text": "*I took a few steps. He whimpered after me. I came back.*", "sfx": "puppy_cry"},
	]},
	{"bg": 10, "lines": []},
]

# Both answers lead here.
var after_choice := [
	{"lines": [
		{"text": "*Something in my chest started to beat. I did not remember the last time that happened.*",
		 "music": "heartbeat"},
	]},
	{"bg": 11, "lines": [
		"*I picked him up and carried him home in my hand.*",
	]},
	# Scene 6: home
	{"bg": 12, "fade": true, "lines": [
		# The music box is the puppy's tune. It comes back in the good ending.
		{"text": "*I bought him some food on the way home. He ate it all, like it was the best meal in the world.*",
		 "music": "music_box"},
		"*Look at him. So small, so cute. I caught myself smiling and quickly touched my face. No one was there to see it.*",
	]},
	{"bg": 13, "lines": [
		"*I lay in bed and stared at the ceiling. The apartment was quiet, but it did not feel empty anymore.*",
		"*For years I came home to this silence and called it peace. Tonight I could hear him breathing in the next room, and it felt like the first honest sound in this place.*",
		"*I don't know what I'm doing. I don't know what this is. But I think I'm afraid of losing it.*",
	]},
	{"bg": 14, "lines": [
		"*Then he climbed onto the bed and curled up on my stomach. So small. So warm.*",
		"*I did not move. I was afraid that if I breathed too hard, it would all disappear.*",
		"*I have not felt this in years. It scares me a little, and I don't want it to stop. He is already so dear to me.*",
		{"text": "*The neighbor knocked on my door today. He said the strange sounds from my apartment bother him.*",
		 "sfx": "knock", "music": ""},
		"*I told him it was nothing. But what if he finds out?*",
		"*I will not let anyone take him away.*",
	]},
	# Scene 7: the open door
	{"bg": 15, "fade": true, "lines": [
		{"text": "*Two days later the food ran out, and I had to go to the store.*", "music": "city"},
		"*For the first time in years I was thinking about someone else, and I forgot to be careful. I did not close the door properly. I didn't even notice.*",
	]},
	{"bg": 16, "lines": [
		"*The door stayed open. The hallway was quiet. For a moment, nothing happened.*",
		"*But he was curious. He had never seen anything beyond these walls.*",
	]},
	{"bg": 17, "lines": [
		{"name": "Neighbor", "text": "Hm. Small. Loud. Useless.", "music": "dread"},
		{"name": "Neighbor", "text": "I don't have to hate you. You're just in my way."},
	]},
	# Scene 8: the stairs
	{"bg": 18, "fade": true, "lines": [
		"*When I came back, my door was wide open. And he was standing there, holding my puppy by the scruff like a piece of trash.*",
		{"name": "You", "text": "Put him down. Now."},
		{"name": "Neighbor", "text": "Or what? It's just a dog. I'm doing everyone a favor."},
	]},
	{"bg": FIGHT, "lines": [
		"*I don't remember deciding to move. I just grabbed his arm. We struggled on the landing.*",
		{"name": "You", "text": "Let him go!"},
	]},
	{"bg": 19, "top": true, "lines": [
		{"text": "*He let go of the puppy. Then he lost his balance and fell down the stairs.*",
		 "sfx": "fall", "music": ""},
		{"name": "You", "text": "Hey... Hey, get up. Please."},
		"*He did not move. His eyes were open, but there was nothing behind them.*",
		{"name": "You", "text": "No, no, no. I didn't mean to. I only wanted him to let go!"},
		{"text": "*My hands were shaking. Fear, guilt, horror. Everything I had hidden for years hit me at once.*",
		 "music": "heartbeat"},
		"*Then I felt something warm press against my leg. The puppy. Safe. Alive.*",
		"*If they find out, they will take him from me. And me, too. So I made a choice.*",
		"*I did not see anything. I do not know anything. That is what I will say.*",
	]},
	{"bg": 20, "lines": [
		{"name": "Officer", "text": "A neighbor reported shouting on the stairs. Now there is a dead man down there. Do you know anything about it?",
		 "music": "city"},
		{"name": "You", "text": "A dead man? I... I just came back from the store. I had no idea."},
		{"name": "Officer", "text": "You live right next to him. You heard nothing? Saw nothing?"},
		{"name": "You", "text": "No. I was out. I only found the door open."},
		"*I kept my face calm. I kept my voice steady. I had learned how to do that long ago.*",
		{"name": "Officer", "text": "Hm. Strange. Your hands are shaking, and there is dog hair on the dead man's sleeve."},
		{"name": "Officer", "text": "Maybe it means nothing. But I need you to come to the station with me. We will sort this out there."},
		{"name": "You", "text": "...All right."},
		"*I looked at the puppy one last time. I did not know if I would see him again.*",
	]},
]


func _setup() -> void:
	FaceData.camera_announced = false  # a new playthrough: the camera hasn't been mentioned yet
	Sound.play_music("city")  # the cold, quiet city under the first part of the opening
	get_viewport().size_changed.connect(_place_text_box)
	set_queue(to_lines(before_choice))


## Turns beats into the flat list of lines the base script plays. The first line of a
## beat carries the picture change; every line remembers where its text box goes.
func to_lines(beats: Array) -> Array:
	var lines: Array = []
	var pending_bg := ""    # a picture change waiting for the next line
	var pending_fade := false
	for beat in beats:
		if beat.has("bg"):
			# A number picks one of the numbered pictures; text is already a full path.
			if beat["bg"] is String:
				pending_bg = beat["bg"]
			else:
				pending_bg = PICTURE % int(beat["bg"])
			pending_fade = bool(beat.get("fade", false))
		for entry in beat["lines"]:
			var line := {}
			if entry is Dictionary:
				line = entry.duplicate()
			else:
				line = {"text": str(entry)}
			line["top"] = bool(beat.get("top", false))
			if pending_bg != "":
				line["bg"] = pending_bg
				line["fade"] = pending_fade
				pending_bg = ""
			lines.append(line)
	return lines


func _on_line_shown() -> void:
	_place_text_box()
	if not chosen and at_end():
		show_choices(choices, _on_choice)


## Puts the text box bottom-centre (or top-centre) of whatever size the window is.
func _place_text_box() -> void:
	if queue.is_empty():
		return
	var screen := get_viewport_rect().size
	var y := screen.y - BOX_UP_FROM_BOTTOM
	if bool(queue[step].get("top", false)):
		y = BOX_DOWN_FROM_TOP
	place_box(Vector2((screen.x - BOX_WIDTH) / 2.0, y), BOX_WIDTH)


func _on_choice(picked: Dictionary) -> void:
	chosen = true
	var rest: Array = after_choice
	if picked["walk_away"]:
		rest = walk_away_part + after_choice
	set_queue(to_lines(rest))


func _on_queue_finished() -> void:
	if chosen:
		go_to(NEXT_SCENE)
