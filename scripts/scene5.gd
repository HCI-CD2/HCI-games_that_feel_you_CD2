extends "res://scripts/dialogue_scene.gd"
## The station: scenes 10 to 15 of the story script "ending script.pdf" (December).
##   10  What we found: the player picks the bag or the box to look at first
##   11A The bag: the bloody shirt, one question
##   11B The box: two questions about the puppy (the box stays closed)
##   12  Looking inside: the face is read for a few seconds
##   13  The scare: the detective's face fills the screen
##   14  The truth: the same in both endings
##   15  Good ending (home) or bad ending (the prison bus), then "Play again"
## Lines changed from the script to match the opening are marked "(changed)" below.

const PIC := "res://backgrounds/station/%s.webp"
const START_SCENE := "res://scenes/intro.tscn"

## Where the speech box goes on each picture (top-left corner in the 1280x720 layout),
## chosen so it covers nothing important in that picture. At the top centre it starts below
## the "camera on" light.
const BOX := {
	"evidence": Vector2(780, 190), "shirt": Vector2(60, 40), "box": Vector2(400, 48),
	"after_scare": Vector2(780, 190), "home_door": Vector2(40, 220),
	"home_puppy": Vector2(40, 220), "bus": Vector2(40, 160), "stairs_alone": Vector2(40, 220),
	"the_end": Vector2(400, 540),
}

## The ending rule. Suspicion here starts at CAUGHT_COST if the player was caught out in the
## first interrogation (scene 3), otherwise at 0. To that are added the three answers' costs,
## and FACE_STRESS_COST if the face looked stressed while looking into the box. Up to
## GOOD_ENDING_MAX gives the good ending, more gives the bad one, so the limit is 2 in both
## interrogations.
## (The story script counted the station alone: 0 to 2 good, 3 or 4 bad. The writer left the
## rule to us. Without CAUGHT_COST the first interrogation changed nothing in the ending.)
const GOOD_ENDING_MAX := 2
const FACE_STRESS_COST := 1
const CAUGHT_COST := 1

## The face counts as stressed with the same rule as scene 3: tracked for at least
## FACE_MIN_SECONDS, and something other than calm for at least FACE_SHARE of that time.
const FACE_SHARE := 0.5
const FACE_MIN_SECONDS := 1.0

const LOOK_SECONDS := 4.5   # the player must look into the box this long before going on
const SCARE_SECONDS := 0.8  # the scare picture stays under one second, as the script asks

var suspicion := 0
var seen_bag := false
var seen_box := false
var face_stressed := false

# What the current step does when it ends (see say, choose and ask below).
var _phase := ""
var _then: Callable
var _options: Array = []
var _on_pick: Callable


func _setup() -> void:
	Sound.play_music("room")  # back to the lamp's buzz after scene 4
	suspicion = CAUGHT_COST if caught_earlier else 0
	set_monitor(suspicion, true)
	choose(on_picture("evidence", lines_for("Detective", [
		"We searched your apartment. We found several interesting things.",
		"Two of them I want you to look at. A bag. And a box.",
	])), [
		{"text": "Look at the bag.", "item": "bag"},
		{"text": "Look at the box.", "item": "box"},
	], func(picked: Dictionary) -> void:
		if picked["item"] == "bag":
			show_bag()
		else:
			ask_about_box())


# ---- the three building blocks --------------------------------------------------------

## Shows the lines, then calls `then`.
func say(lines: Array, then: Callable) -> void:
	_phase = "say"
	_then = then
	set_queue(lines)


## Shows the lines, then offers the options. on_pick gets the chosen option.
func choose(lines: Array, options: Array, on_pick: Callable) -> void:
	_phase = "choose"
	_options = options
	_on_pick = on_pick
	set_queue(lines)


## A question: like choose(), with the answers in random order. The answer's "cost" is added
## to suspicion, the hero says the answer, the detective replies, and then `then` is called.
func ask(lines: Array, options: Array, then: Callable) -> void:
	var shuffled := options.duplicate()
	shuffled.shuffle()
	choose(lines, shuffled, func(answer: Dictionary) -> void:
		suspicion += int(answer["cost"])
		set_monitor(suspicion, true)
		say(lines_for("You", [answer["text"]]) + lines_for("Detective", answer["reply"]), then))


## Puts lines on a picture: the first line changes the background and moves the speech box.
## With from_black the screen cuts to black first, for a new place.
func on_picture(picture: String, lines: Array, from_black: bool = false) -> Array:
	var out := lines.duplicate(true)  # true: copy the lines too, not only the list
	out[0]["bg"] = PIC % picture
	out[0]["fade"] = from_black
	out[0]["box"] = BOX[picture]
	return out


## Narration: lines with no speaker.
func narrate(texts: Array) -> Array:
	return lines_for("", texts)


func _on_line_shown() -> void:
	var line: Dictionary = queue[step]
	if line.has("box"):
		place_box(line["box"])
	if line.has("hold"):
		_hold(float(line["hold"]))
	if _phase == "choose" and at_end():
		show_choices(_options, _on_pick)


func _on_queue_finished() -> void:
	if _phase == "say":
		_then.call()


## Keeps a line on screen for `seconds`: the player can't skip it. Then moves on by itself.
func _hold(seconds: float) -> void:
	locked = true
	hint.visible = false
	await get_tree().create_timer(seconds).timeout
	locked = false
	advance()


# ---- scenes 10 and 11: the bag and the box ----------------------------------------------

## 11A: the shirt in the bag. The script offers four answers and asks for three of them:
## the first (calm), third and fourth.
func show_bag() -> void:
	seen_bag = true
	ask(on_picture("shirt", [
		{"who": "Detective", "text": "Your shirt. The blood is on the collar and on the right sleeve. Whose is it?",
		 "sfx": "bag"},
	]), [
		# (changed) The script's reply also said "and you did say you were tired", which is
		# only true for players who gave that answer in scene 3.
		{"text": "I had a nosebleed. I haven't slept well.", "cost": 0,
		 "reply": ["A nosebleed. Convenient.", "Hard to check."]},
		{"text": "I don't know. I don't remember that shirt.", "cost": 1,
		 "reply": ["We found it in your wardrobe.", "Your size."]},
		{"text": "Why are you showing me this?", "cost": 1,
		 "reply": ["Because you did not ask whose blood it was.", "Only why we show it."]},
	], next_item)


## 11B: two questions about the puppy. The box stays closed until scene 12.
func ask_about_box() -> void:
	seen_box = true
	ask(on_picture("evidence", lines_for("Detective", [
		"Why would a man like you take a puppy? No family. No friends. A man who does not feel.",
		"A puppy needs warmth. Needs care. Needs someone who feels something.",
	])), [
		{"text": "I wanted company.", "cost": 0,
		 "reply": ["Company.", "Then why did you hide him?"]},
		{"text": "He was alone. I couldn't leave him.", "cost": 1,
		 "reply": ["Couldn't.", "A strong word for a man who feels nothing."]},
		{"text": "It just came in. It wasn't mine.", "cost": 1,
		 "reply": ["By itself.", "And you kept it for how long?"]},
	], ask_about_blanket)


func ask_about_blanket() -> void:
	ask(lines_for("Detective", [
		"We found a bowl. Warm milk. A small blanket.",
		"A man who feels nothing does not warm milk.",
	]), [
		{"text": "It was for me.", "cost": 0,
		 "reply": ["A blanket the size of a hand.", "For you."]},
		{"text": "The neighbor must have left it.", "cost": 1,
		 "reply": ["The one who complained about the noise.", "Of course."]},
		{"text": "I don't want to talk about it.", "cost": 1,
		 "reply": ["I know.", "That is why we are talking about it."]},
	], next_item)


## After one item, the detective always shows the other. Looking inside the box comes last.
func next_item() -> void:
	if not seen_box:
		say(lines_for("Detective", ["Now. The box."]), ask_about_box)
	elif not seen_bag:
		say(lines_for("Detective", ["The box can wait. First, the bag."]), show_bag)
	else:
		look_inside()


# ---- scenes 12 and 13: looking inside, and the scare ---------------------------------

## 12: the face is measured from "Look." until the hero raises his eyes. "Look." stays on
## screen for LOOK_SECONDS, so every player is measured for at least that long.
func look_inside() -> void:
	FaceData.start_window()
	say(narrate(["Silence. Only the lamp hums."])
		+ on_picture("box", [
			{"who": "Detective", "text": "Look.", "hold": LOOK_SECONDS, "music": "", "sfx": "box_open"},
		])
		+ narrate(["Inside is the head of the puppy. You know the colour of its fur."])
		+ [{"who": "You", "text": "*No. Not him. He was warm this morning.*", "music": "heartbeat"}]
		+ lines_for("You", ["*Don't move your face. Don't move it.*"])
		+ narrate([
			"Your lips tremble. Your eyes burn. You press your jaw shut, but it only makes it worse. You do it badly, and you know he can see it.",
			"You raise your eyes.",
		]), scare)


## 13: the detective's face, a loud sound and a shake, for under a second. No text.
func scare() -> void:
	face_stressed = _face_was_stressed(FaceData.end_window())
	if face_stressed:
		suspicion += FACE_STRESS_COST
		set_monitor(suspicion, true)
	Sound.cut_music()
	locked = true
	hint.visible = false
	bubble.visible = false
	background.texture = load(PIC % "scare")  # at once: no fade, that's the point
	Sound.play_sfx("scare")
	_shake()
	await get_tree().create_timer(SCARE_SECONDS).timeout
	bubble.visible = true
	locked = false
	Sound.play_music("room")
	say(on_picture("after_scare", lines_for("Detective", [
		"How do you like our surprise?",
	]), true), tell_the_truth)


## True when the face showed something other than calm for long enough, with the same rule
## as scene 3. False when the face may not be used (condition A, switched off, "That's wrong").
func _face_was_stressed(window: Dictionary) -> bool:
	if not FaceData.may_react():
		return false
	if window["seconds"] < FACE_MIN_SECONDS:
		return false
	return window["stressed_share"] >= FACE_SHARE


## Jolts the picture a few pixels in random directions for a third of a second.
func _shake() -> void:
	var world: CanvasLayer = $World
	var t := create_tween()
	for i in 8:
		t.tween_property(world, "offset", Vector2(randf_range(-14, 14), randf_range(-10, 10)), 0.04)
	t.tween_property(world, "offset", Vector2.ZERO, 0.05)


# ---- scene 14: the truth, and scene 15: the endings -------------------------------------

func tell_the_truth() -> void:
	say(lines_for("Detective", [
		"The head is wax and fur. A prop. We needed to see your face.",
		"Your puppy is alive. For now.",
		"Let me tell you what happened on the stairs.",
		# (changed) The next four lines follow the opening: the neighbor took the puppy from
		# the open door, and the hero grabbed his arm. The script had the neighbor come to
		# complain and the hero grab his collar.
		"You went out for food and left your door open. The puppy got out. Your neighbor found him.",
		"You came back and saw him holding your puppy like a piece of trash. You grabbed his arm. You struggled. He fell.",
		"You did not mean to kill him. But he is dead, and you are the one who held him.",
		"Then you told the officer you were at the store. That you saw nothing.",
		"A man who feels nothing would have walked past. He would have said so, calmly, and slept.",
		"You hid it because you felt fear. You kept the puppy because you felt love. You are in this room because you woke up.",
		"Those feelings gave you away. Not the shirt. Not the stairs. Your face.",
	]), func() -> void:
		if suspicion <= GOOD_ENDING_MAX:
			good_ending()
		else:
			bad_ending())


## 15A: released, watched, and home to the puppy.
func good_ending() -> void:
	say(lines_for("Detective", [
		"I know what you did. You know that I know.",
		"But you said nothing I can use. Without a confession, a file is only a file.",
		"And today you showed us what we wanted to see. A man who is afraid of being seen. A man who can still be controlled.",
		"Go home. We will be watching. Every muscle.",
	])
		+ narrate(["He lets you go. It is not mercy. It is a leash."])
		+ on_picture("home_door", [
			{"text": "The stairs are exactly as you left them. Your door is open a little.", "music": ""},
		] + narrate([
			"The puppy waits in the doorway, careful and unsure.",
			"He does not move. He looks at you the way you looked into the box. As if he is not sure it is really you.",
		]), true)
		+ on_picture("home_puppy", [
			{"text": "Then his tail starts. The hero kneels. For the first time in a long time he does not hold his face.",
			 "music": "music_box", "sfx": "puppy_happy"},  # the puppy's tune from the opening
			{"who": "You", "text": "I'm back. I'm here."},
		])
		+ narrate(["Somewhere in the corner of the room a small red light still blinks. You do not look at it."]),
		the_end)


## 15B: prison, and the puppy waiting on the stairs.
func bad_ending() -> void:
	say(lines_for("Detective", [
		"You gave me everything I needed. The answers. The shirt. The face.",
		"Concealment of a death. Unauthorized emotion. Keeping a living creature without permission.",
	]) + [
		{"who": "Detective", "text": "Take him.", "sfx": "cell_door", "music": ""},
	]
		+ on_picture("bus", [
			{"text": "A prison bus. You sit by the window. Your number is on your back: 7319.", "music": "bus"},
		], true)
		+ lines_for("You", [
			"*They say I killed him.*",
			# (changed) The script's "He shouted at something that could not shout back" became
			# what the neighbor does in the opening.
			"*I did not push him on purpose. But I am not sure I am sorry. He held something that could not fight back like it was trash.*",
			"*I do not think what I did was bad. I think it was the first thing I did that was mine.*",
		])
		# (changed) The script says the puppy is in a shelter, then shows him waiting on the stairs.
		# The guard's line now matches the picture.
		+ narrate(["Before the bus left, a guard said one thing: the puppy is alive. He is still on the stairs of your building. Nobody has taken him."])
		+ lines_for("You", ["*Alive.*"])
		+ narrate(["His face stays still. Behind the glass, no one sees the one muscle that moves."])
		+ on_picture("stairs_alone", [
			{"text": "Someone is still sitting in the doorway. His head is low. Every sound on the stairs makes his ears move.",
			 "music": "", "sfx": "puppy_cry"},
		], true)
		+ lines_for("You", ["I'm sorry I didn't come back, friend..."]),
		the_end)


## The last picture, and a way to start again for the next version of the study.
func the_end() -> void:
	choose(on_picture("the_end", [
		{"text": "Thank you for playing.", "music": ""},
	], true), [{"text": "Play again"}], func(_picked: Dictionary) -> void:
		go_to(START_SCENE))
