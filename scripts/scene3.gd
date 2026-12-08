extends "res://scripts/dialogue_scene.gd"

## With more suspicion than this, the detective has caught the player out. That costs a
## point at the station (CAUGHT_COST in scene5.gd), so this interrogation counts toward the
## ending. (The story script says the limit "stays 4". The game has always used 2, and the
## writer left the number to us.)
const SUSPICION_LIMIT := 2
## Every player goes on to scene 4, caught or not. (Until December, players who were
## not caught went back to scene 1: a placeholder until the story was finished.)
const NEXT_SCENE := "res://scenes/scene4.tscn"

## The face-reading moment comes after this many questions. Two is the latest
## point where nobody can have been caught yet, so every player reaches it.
const MOOD_BEAT_AFTER := 2

# Face rules, from the webcam work. The face counts only if it was tracked for at least
# FACE_MIN_SECONDS, and it counts as "not calm" when that showed for FACE_SHARE of the time.
const FACE_SHARE := 0.5
const FACE_COST := 1
const FACE_MIN_SECONDS := 1.0

## The detective's one line that depends on the player's face.
## The "" entry is used when the game has no face reading it may react to.
const MOOD_LINES := {
	"": "You've gone quiet. Let's return to the question.",
	"calm": "You're keeping remarkably calm. Is that because you have nothing to hide?",
	"nervous": "Those clenched features. Something about that question seems to have unsettled you.",
	"afraid": "Your eyes went wide just then. What about that question frightens you?",
	"angry": "A scowl. At an officer? Careful. That could be read as hostility.",
	"sad": "The corners of your mouth went down. Grief? For whom?",
	"smiling": "A smile. In this building? Careful. People might misunderstand.",
	# Not used yet: the camera script cannot detect this one. Kept for when it can.
	"looked_away": "Look at me when I'm asking you a question. What are you avoiding?",
}

var suspicion := 0
var q_index := 0
var phase := "question"  # question, reaction, lead_in, mood, caught, released
var mood_point := 0      # what the face reading cost, kept so it can be given back

# The six questions, from the story script "interrogation_dialogue.pdf" (Scene 8, December).
# Each has one calm answer (cost 0) and two that raise suspicion (cost 1).
# Two changes from the script, to match the opening: in question 1 the hero already told the
# officer he was at the store, so that is now the calm answer and "home" the risky one; and in
# question 5 the mark is on the sleeve, because in the opening he grabbed the neighbor's arm.
var questions := [
	{
		"lines": [
			"Let's keep this simple.",
			"Your neighbor is dead. He fell down the stairs in your building. Where were you at the time?"
		],
		"options": [
			{"text": "At the store. I came back and found my door open.", "cost": 0,
			 "reply": ["The store. Fine.", "I'll write that down."]},
			{"text": "Home. I didn't hear anything.", "cost": 1,
			 "reply": ["Home.", "You told the officer you were at the store."]},
			{"text": "What happened to him?", "cost": 1,
			 "reply": ["You want details. Why?", "Calm people don't ask."]},
		]
	},
	{
		"lines": [
			"He called us himself, earlier that day.",
			"He said there were strange sounds coming from your apartment. Do you know what he meant?"
		],
		"options": [
			{"text": "I don't know. The walls are thin.", "cost": 0,
			 "reply": ["Thin walls.", "Convenient."]},
			{"text": "He complained about everything.", "cost": 1,
			 "reply": ["Everything.", "So you knew him well enough to know that."]},
			{"text": "There was nothing. Maybe a TV.", "cost": 1,
			 "reply": ["A TV.", "At night, with no one to watch it?"]},
		]
	},
	{
		"lines": [
			"A neighbor heard something small and loud in your apartment.",
			"Something alive. Are you keeping anything in there?"
		],
		"options": [
			{"text": "No. There's nothing like that.", "cost": 0,
			 "reply": ["Nothing.", "We will check."]},
			{"text": "Who told you that?", "cost": 1,
			 "reply": ["You want a name.", "Innocent people don't audit the witnesses."]},
			{"text": "That's not allowed. I wouldn't.", "cost": 1,
			 "reply": ["I didn't say it was not allowed.", "You said it for me."]},
		]
	},
	{
		"lines": [
			"Your door was open when he fell.",
			"He was seen on your floor. Did he come to your apartment?"
		],
		"options": [
			{"text": "I didn't see him.", "cost": 0,
			 "reply": ["You didn't see him.", "On a staircase that thin, that's hard."]},
			{"text": "The door must have slipped open.", "cost": 1,
			 "reply": ["Slipped.", "Doors don't slip. People leave them."]},
			{"text": "He never came to my door.", "cost": 1,
			 "reply": ["Never.", "A strong word for a neighbor."]},
		]
	},
	{
		"lines": [
			"There were marks on his sleeve. Like someone held his arm, hard.",
			"And there was a mark on the wall. Do you know how he fell?"
		],
		"options": [
			{"text": "He must have slipped. The stairs are old.", "cost": 0,
			 "reply": ["Old stairs.", "That's possible."]},
			{"text": "Someone pushed him?", "cost": 1,
			 "reply": ["I didn't say pushed.", "That is a very specific thought."]},
			{"text": "It was an accident. I'm sure of it.", "cost": 1,
			 "reply": ["Sure.", "How can you be sure, if you saw nothing?"]},
		]
	},
	{
		"lines": [
			"Your hands are shaking.",
			"And you look like someone who has not slept. Why?"
		],
		"options": [
			{"text": "I'm tired. It's been a long week.", "cost": 0,
			 "reply": ["Tired.", "We are all tired."]},
			{"text": "A man died in my building. That's upsetting.", "cost": 1,
			 "reply": ["Upsetting.", "There's no room for that word here."]},
			{"text": "I'm fine. Stop looking at me.", "cost": 1,
			 "reply": ["Defensive.", "You're not calm. Not at all."]},
		]
	},
]


func _setup() -> void:
	caught_earlier = false  # a new interrogation: nobody is caught yet
	Sound.play_music("room")  # the interrogation room: the lamp's buzz
	# The detective sits centre-left; the box sits to his right, below the monitor
	# at its tallest (condition C), so the layout is the same in all three conditions.
	place_box(Vector2(700, 168))
	set_monitor(suspicion, true)
	FaceData.changed.connect(_on_face_changed)
	start_question()


func start_question() -> void:
	phase = "question"
	set_progress(q_index, questions.size())
	# The face is watched from the question before the face-reading moment until that moment.
	if q_index == MOOD_BEAT_AFTER - 1:
		FaceData.start_window()
	set_queue(lines_for("Detective", questions[q_index]["lines"]))


func _on_line_shown() -> void:
	if phase == "question" and at_end():
		var opts: Array = questions[q_index]["options"].duplicate()
		opts.shuffle()
		show_choices(opts, _on_choice)


func _on_choice(o: Dictionary) -> void:
	suspicion += int(o["cost"])
	set_monitor(suspicion, true)
	set_progress(q_index + 1, questions.size())
	phase = "reaction"
	set_queue(lines_for("You", [o["text"]]) + lines_for("Detective", o["reply"]))


func _on_queue_finished() -> void:
	match phase:
		"reaction":
			if suspicion > SUSPICION_LIMIT:
				start_caught()
			else:
				q_index += 1
				if q_index == MOOD_BEAT_AFTER:
					start_lead_in()
				else:
					next_question()
		"lead_in":
			start_mood_line()
		"mood":
			if suspicion > SUSPICION_LIMIT:
				start_caught()
			else:
				next_question()
		"caught", "released":
			go_to(NEXT_SCENE)


## Asks the next question, or lets the player go when none are left.
func next_question() -> void:
	if q_index >= questions.size():
		start_released()
	else:
		start_question()


## Two lines that set up the face-reading moment. The face is still being watched.
func start_lead_in() -> void:
	phase = "lead_in"
	set_queue(lines_for("Detective", [
		"People in this city learn to control their faces.",
		"But under pressure, people show more than they intend.",
	]))


## The face-reading moment: one line, picked by what the player's face showed since the
## last question was asked. Anything other than calm costs FACE_COST suspicion.
func start_mood_line() -> void:
	phase = "mood"
	var seen := face_verdict(FaceData.end_window())
	if seen != "" and seen != "calm":
		mood_point = FACE_COST
		suspicion += mood_point
		set_monitor(suspicion, true)
	set_queue(lines_for("Detective", [MOOD_LINES.get(seen, MOOD_LINES[""])]))


## Turns FaceData's summary of the measuring window into one label, or "" when the face
## must not be used (buttons only, switched off, rejected) or was not seen for long enough.
func face_verdict(window: Dictionary) -> String:
	if not FaceData.may_react():
		return ""
	if window["seconds"] < FACE_MIN_SECONDS:
		return ""
	if window["stressed_share"] < FACE_SHARE:
		return "calm"
	return window["stressed_label"]


## Runs whenever FaceData announces a change. If the player rejects the reading or switches
## it off while the detective is still reacting to it, the point is given back.
func _on_face_changed() -> void:
	if phase == "mood" and mood_point > 0 and not FaceData.may_react():
		suspicion -= mood_point
		mood_point = 0
		set_monitor(suspicion, true)


## Caught: the detective has seen enough, and the questioning gets serious.
## (The script's "You will come with me to the station" is left out: the opening already
## brought the hero to the station.)
func start_caught() -> void:
	phase = "caught"
	caught_earlier = true  # remembered for the station
	set_queue(lines_for("Detective", [
		"Mm. Interesting.",
		"We watch your face. It's all there.",
		"We are not finished. Not even close."
	]))


## Not caught: the detective seems to let the hero go, then stops him at the door.
func start_released() -> void:
	phase = "released"
	set_queue(lines_for("Detective", [
		"That will be all.",
		"Thank you for your cooperation.",
	]) + lines_for("You", [
		"*I stood up. My legs were shaking. The door was three steps away.*",
	]) + lines_for("Detective", [
		"Sit down. I did not say you could leave.",
	]))
