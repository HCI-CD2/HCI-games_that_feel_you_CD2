# Sounds

Every sound in the game was generated with ElevenLabs sound effects. `tools/elevenlabs_sounds.py`
holds the prompt for each one and makes the files; `scripts/sound.gd` plays them, and its
`VOLUME_DB` table sets how loud each one is.

- `sounds/elevenlabs/<name>.mp3` is the file exactly as ElevenLabs produced it.
- `sounds/<name>.wav` is the same sound in the game's format, made by the script.

A sound whose file is missing is skipped: the game runs, and that moment is silent.

## Background sounds (they repeat)

| Name | What it is | Where it plays |
|---|---|---|
| `city` | cold drone and distant wind | the opening: the city, the office, the store; later the errand and the officer at the door |
| `music_box` | the puppy's tune | the opening at home with the puppy; the good ending |
| `dread` | rising, uneasy strings | the neighbor and the stairs; scene 4 from the moment the detective looks at the player |
| `heartbeat` | a slow, heavy heartbeat | finding the puppy; after the fall; after looking into the box |
| `room` | the lamp's buzz | the interrogation room and the station (scenes 1 to 5) |
| `bus` | engine rumble, rattling metal | the prison bus in the bad ending |

## Effects (played once)

| Name | What it is | Where it plays |
|---|---|---|
| `tick` | a typewriter key | every new line of text |
| `click` | a tape recorder button | every answer the player picks |
| `puppy_cry` | a puppy whimpering | the alley; "Walk away"; the last picture of the bad ending |
| `knock` | three knocks on a door | the neighbor at the door |
| `fall` | a body falling down stairs | the neighbor's fall |
| `door` | a steel door opening and closing | the detective comes in (scene 2) |
| `camera_on` | a beep and a lens motor | the "camera on" light appears (scene 4) |
| `bag` | a plastic bag rustling | the shirt (scene 5) |
| `box_open` | cardboard flaps opening | "Look." (scene 5) |
| `scare` | a sudden loud hit | the jump scare |
| `cell_door` | a prison door slamming | "Take him." in the bad ending |
| `puppy_happy` | happy yips and panting | the puppy in the good ending |

No sound plays when suspicion goes up. The suspicion score is hidden from the player, and in
the hidden-sensing version a sound would give away that the face was read.

## Credit

Sound effects generated with ElevenLabs (elevenlabs.io), on the free plan. That plan allows
non-commercial use only and asks for this credit.
