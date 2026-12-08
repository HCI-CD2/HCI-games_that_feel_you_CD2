#!/usr/bin/env python3
"""Makes the game's sounds with ElevenLabs sound effects (elevenlabs.io).

Every sound the game plays is listed below with the prompt it was made from. The file as
ElevenLabs produced it is kept in sounds/elevenlabs/<name>.mp3, and the game plays
sounds/<name>.wav, which this script makes from it. sounds/README.md says where in the story
each sound plays.

There are two ways to get the ElevenLabs files:

  1. Let this script ask ElevenLabs. Put your API key in the environment first (never in a
     file, never in git):
         PowerShell:   $env:ELEVENLABS_API_KEY = "your key"
         bash:         export ELEVENLABS_API_KEY="your key"
     Then, from the project folder:
         python tools/elevenlabs_sounds.py              every sound that is still missing
         python tools/elevenlabs_sounds.py scare room   make these two again

  2. Make a sound on the website (Sound Effects) with its prompt from below, pick the version
     you like, and save it as sounds/elevenlabs/<name>.mp3. Then run this script without a key.

Either way, the script then turns each MP3 into sounds/<name>.wav in one format (22050 samples
per second, mono, 16-bit): it cuts off silence, makes the background sounds repeat without a
gap, and gives every file the same loudness. How loud each sound is in the game is set in
scripts/sound.gd. Reading MP3 files needs ffmpeg.

ElevenLabs' free plan is for non-commercial use, and the sounds must be credited to
elevenlabs.io: see sounds/README.md. It gives 10000 credits a month, and a sound costs 40
credits per second, so the whole list below costs about 3800.
"""

import array
import json
import math
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
import wave

RATE = 22050  # samples per second in the files the game plays
API_URL = "https://api.elevenlabs.io/v1/sound-generation?output_format=mp3_44100_128"
CREDITS_PER_SECOND = 40
SOUNDS_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds")
SOURCE_DIR = os.path.join(SOUNDS_DIR, "elevenlabs")  # the files exactly as ElevenLabs made them

LOOP_LOUDNESS = -20  # every background sound gets this average loudness, in decibels
EFFECT_PEAK = -3     # every effect's loudest moment is set to this many decibels

# Background sounds: they repeat for as long as a scene needs them.
#   prompt   what we ask ElevenLabs for
#   seconds  how long a sound to ask for (ElevenLabs allows 0.5 to 30)
#   seam     how many seconds of the end are blended into the start, to hide the repeat
#   cut      use only this stretch of the ElevenLabs file: (from, to) in seconds
LOOPS = {
    "city": {
        "prompt": "Dark cinematic drone for a cold, silent city at night. A deep low sustained "
                  "tone that slowly swells and fades, distant wind between concrete buildings, "
                  "uneasy and empty. No melody, no drums, no voices. Ambience loop.",
        "seconds": 14, "seam": 0.5,
    },
    "room": {
        "prompt": "A fluorescent tube light buzzing and humming loudly in a small bare concrete "
                  "room. Constant electrical buzz with a faint flicker and crackle. Close, "
                  "clearly audible, steady from start to end. No voices, no music. Ambience loop.",
        "seconds": 10, "seam": 0.5,
    },
    "dread": {
        "prompt": "Horror tension underscore. A slow, rising, dissonant string cluster over a "
                  "low pulsing sub bass, cold and threatening, like being watched. No melody, "
                  "no drums, no voices. Loop.",
        "seconds": 12, "seam": 0.5,
    },
    "heartbeat": {
        "prompt": "A slow, heavy human heartbeat heard from inside the body. Muffled deep "
                  "double thumps at a steady 50 beats per minute, tense and close. Nothing "
                  "else, no music.",
        # ElevenLabs returned six thumps at uneven gaps. We keep the one clean double thump
        # (from 1.48 s to 2.68 s of its file) and repeat it: 1.2 s per beat is 50 a minute.
        # After making the heartbeat again, look at the new file and change these two numbers.
        "seconds": 6, "seam": 0.02, "cut": (1.48, 2.68),
    },
    "bus": {
        "prompt": "Inside an old prison bus driving on a rough road. Low diesel engine rumble, "
                  "rattling metal seats and chains, muffled road noise. No voices, no music, "
                  "no horn. Steady ambience loop.",
        "seconds": 10, "seam": 0.5,
    },
    "music_box": {
        "prompt": "A lonely music box playing a slow, simple, tender lullaby melody. Gentle and "
                  "a little sad, but warm and hopeful. Slightly worn and fragile, in a quiet "
                  "room. No other instruments. Loop.",
        "seconds": 18, "seam": 0.05,
    },
}

# Effects: short sounds played once.
#   keep       cut the result down to this many seconds (when left out: keep all of it)
#   influence  how closely ElevenLabs must follow the prompt, from 0 to 1 (when left out: its
#              own default, 0.3). Higher gives less surprise and less variety.
EFFECTS = {
    "tick": {
        "prompt": "A single crisp typewriter key strike. Clear, dry, close microphone, very "
                  "short. One-shot.",
        "seconds": 0.5, "keep": 0.08,
    },
    "click": {
        "prompt": "A single firm mechanical button click, like pressing the record button on "
                  "an old tape recorder. Clear, dry, close microphone. One-shot.",
        "seconds": 0.5, "keep": 0.15,
    },
    "scare": {
        # Short on purpose: a jump scare works by starting at full volume and ending fast.
        # Asking for a "bass slam" gave a low rumble that small speakers hardly play.
        "prompt": "Jump scare sound. An abrupt, deafening inhuman screech with a hard distorted "
                  "impact at the same instant. Starts at maximum volume with no fade in, lasts "
                  "less than a second, then cuts off. One-shot.",
        "seconds": 1, "influence": 0.5,
    },
    "puppy_cry": {
        "prompt": "A very small puppy whimpering and crying softly, two or three weak "
                  "high-pitched whines. Lonely, close microphone, quiet background. No "
                  "barking, no music.",
        "seconds": 2.5,
    },
    "puppy_happy": {
        "prompt": "A small puppy giving two short happy yips and excited panting. Playful and "
                  "warm, close microphone, quiet room. No music.",
        "seconds": 2,
    },
    "knock": {
        "prompt": "Three slow, heavy knocks on a wooden apartment door, heard from inside a "
                  "quiet room. A slight echo from the stairwell. Nothing else.",
        "seconds": 2,
    },
    "fall": {
        "prompt": "A man's body tumbling down a concrete stairwell. A fast series of heavy "
                  "thuds and scrapes, then one final dull impact with an echo. No voice, no "
                  "scream, no music.",
        "seconds": 3,
    },
    "door": {
        "prompt": "The heavy steel door of a police interrogation room unlocking, creaking "
                  "open, then closing with a solid metallic clunk. Reverberant concrete room. "
                  "Nothing else.",
        "seconds": 3,
    },
    "camera_on": {
        "prompt": "A small surveillance camera switching on: a short electronic beep, then a "
                  "quiet servo motor whirr as the lens focuses. Close, dry. One-shot.",
        "seconds": 1.5,
    },
    "bag": {
        "prompt": "A plastic evidence bag being picked up and opened, crinkling and rustling. "
                  "Close, dry, quiet room. Nothing else.",
        "seconds": 2,
    },
    "box_open": {
        "prompt": "The cardboard flaps of a box being opened slowly, stiff cardboard creaking "
                  "and scraping. Close, dry, in a silent room. Nothing else.",
        "seconds": 2.5,
    },
    "cell_door": {
        "prompt": "A heavy iron prison cell door slamming shut, then the lock bolt sliding into "
                  "place, with a long cold echo down a concrete corridor. Nothing else.",
        "seconds": 3,
    },
}

SOUNDS = {**LOOPS, **EFFECTS}  # all of them, by name


def source_path(name):
    return os.path.join(SOURCE_DIR, name + ".mp3")


def generate(name, key):
    """Asks ElevenLabs for one sound and saves the MP3 it sends back."""
    sound = SOUNDS[name]
    body = {"text": sound["prompt"], "duration_seconds": sound["seconds"], "loop": name in LOOPS}
    if "influence" in sound:
        body["prompt_influence"] = sound["influence"]
    request = urllib.request.Request(
        API_URL, data=json.dumps(body).encode("utf-8"),
        headers={"xi-api-key": key, "Content-Type": "application/json"})
    audio = None
    for attempt in range(3):  # a dropped connection is tried again, up to three times
        try:
            with urllib.request.urlopen(request, timeout=120) as reply:
                audio = reply.read()
            break
        except urllib.error.HTTPError as error:
            reason = error.read().decode("utf-8", errors="replace")[:300]
            sys.exit(f"ElevenLabs refused '{name}' (error {error.code}): {reason}")
        except (urllib.error.URLError, OSError) as error:
            print(f"{name}: no answer from ElevenLabs ({error}), trying again")
            time.sleep(3)
    if audio is None:
        sys.exit(f"{name}: could not reach ElevenLabs. Check the internet connection and run this again.")
    with open(source_path(name), "wb") as f:
        f.write(audio)
    print(f"{name}: asked ElevenLabs for {sound['seconds']} s")


def decode(path):
    """Reads an audio file as a list of numbers from -1 to 1 (mono, RATE samples per second).
    ffmpeg does the decoding and hands us raw 16-bit samples."""
    command = ["ffmpeg", "-v", "error", "-i", path, "-f", "s16le", "-ac", "1", "-ar", str(RATE), "-"]
    try:
        raw = subprocess.run(command, check=True, capture_output=True).stdout
    except FileNotFoundError:
        sys.exit("ffmpeg is needed to read MP3 files. Install it from https://ffmpeg.org")
    return [s / 32768 for s in array.array("h", raw)]


def trim(samples, start_share, end_share):
    """Cuts the silence off both ends. The sound starts at the first sample louder than
    start_share of the loudest one, and ends at the last sample louder than end_share of it.
    (Shares, not fixed levels, because some sounds come back from ElevenLabs very quiet.)"""
    peak = max((abs(s) for s in samples), default=0)
    first = next((i for i, s in enumerate(samples) if abs(s) > start_share * peak), None)
    if first is None:
        return []
    last = max(i for i, s in enumerate(samples) if abs(s) > end_share * peak)
    return samples[first:last + 1]


def loop_fade(samples, seconds):
    """Blends the end into the start, so a repeating sound has no click or gap at the seam.
    The cos and sin weights keep the loudness even while the two stretches overlap."""
    n = min(int(seconds * RATE), len(samples) // 2)
    head, body = samples[:n], samples[n:]
    for i in range(n):
        k = i / n * math.pi / 2
        body[-n + i] = body[-n + i] * math.cos(k) + head[i] * math.sin(k)
    return body


def fade_out(samples, seconds):
    """Turns the last `seconds` down to nothing, so a sound that was cut short doesn't click."""
    n = min(len(samples), int(seconds * RATE))
    for i in range(n):
        samples[-n + i] *= 1 - (i + 1) / n
    return samples


def scale(samples, wanted_db, measured):
    """Makes the sound louder or quieter so that `measured` (its peak or its average, a number
    from 0 to 1) lands on wanted_db decibels. Nothing may pass -1 decibel: above that it distorts."""
    peak = max(abs(s) for s in samples)
    gain = min(10 ** (wanted_db / 20) / measured, 10 ** (-1 / 20) / peak)
    return [s * gain for s in samples]


def save(name, samples):
    """Writes samples (numbers from -1 to 1) as sounds/<name>.wav."""
    path = os.path.join(SOUNDS_DIR, name + ".wav")
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)  # 2 bytes = 16 bits per sample
        f.setframerate(RATE)
        f.writeframes(array.array("h", (int(s * 32767) for s in samples)).tobytes())
    print(f"{name}: wrote sounds/{name}.wav  {len(samples) / RATE:.2f} s")


def convert(name):
    """Turns sounds/elevenlabs/<name>.mp3 into the sound the game plays."""
    sound = SOUNDS[name]
    samples = decode(source_path(name))
    if "cut" in sound:
        samples = samples[int(sound["cut"][0] * RATE):int(sound["cut"][1] * RATE)]
    if name in LOOPS:
        # Only true silence is cut (MP3 files start and end with a little of it), so a
        # heartbeat keeps the pauses between its beats.
        if "cut" not in sound:
            samples = trim(samples, 0.005, 0.005)
        samples = loop_fade(samples, sound["seam"])
    else:
        # An effect must start the moment it is played, so the quiet lead-in goes too.
        # The end is cut much later (at 0.3% of the peak), so echoes ring out.
        keep = sound.get("keep", sound["seconds"])
        samples = fade_out(trim(samples, 0.03, 0.003)[:int(keep * RATE)], min(0.3, keep / 4))
    if not samples or max(abs(s) for s in samples) == 0:
        sys.exit(f"{name}: sounds/elevenlabs/{name}.mp3 is silent or too short")
    if name in LOOPS:
        average = math.sqrt(sum(s * s for s in samples) / len(samples))
        save(name, scale(samples, LOOP_LOUDNESS, average))
    else:
        save(name, scale(samples, EFFECT_PEAK, max(abs(s) for s in samples)))


def main():
    wanted = sys.argv[1:]  # names given on the command line: make these again
    for name in wanted:
        if name not in SOUNDS:
            sys.exit(f"Unknown sound '{name}'. The sounds are: {', '.join(SOUNDS)}")
    key = os.environ.get("ELEVENLABS_API_KEY", "")
    os.makedirs(SOURCE_DIR, exist_ok=True)

    names = wanted or list(SOUNDS)
    to_ask = [n for n in names if key and (n in wanted or not os.path.exists(source_path(n)))]
    if to_ask:
        seconds = sum(SOUNDS[n]["seconds"] for n in to_ask)
        print(f"Asking ElevenLabs for {len(to_ask)} sounds, {seconds:g} s in all: "
              f"about {seconds * CREDITS_PER_SECOND:g} credits")

    for name in names:
        if name in to_ask:
            generate(name, key)
        if os.path.exists(source_path(name)):
            convert(name)
        else:
            print(f"{name}: no sounds/elevenlabs/{name}.mp3 yet, so the game stays silent there")


if __name__ == "__main__":
    main()
