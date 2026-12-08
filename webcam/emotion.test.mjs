// Tests for emotion.js. Run from the project folder with:  node --test webcam/
// Each test feeds the reader a made-up face: three seconds of a relaxed face (calibration),
// then five seconds of one expression, and checks which label comes out.
// The numbers are Face Landmarker blendshape scores from 0 to 1.

import { test } from "node:test";
import assert from "node:assert/strict";
import { createEmotionReader } from "./emotion.js";

const FRAME_MS = 33; // about 30 frames per second, like a webcam

// Turns {name: score} into the list of {categoryName, score} that Face Landmarker gives.
function categories(scores) {
  return Object.entries(scores).map(([categoryName, score]) => ({ categoryName, score }));
}

// Calibrates on `relaxed`, shows `expression` on top of it for five seconds,
// and returns the last reading.
function readFace(expression, relaxed = {}) {
  const reader = createEmotionReader();
  let time = 0;
  for (; time <= 3100; time += FRAME_MS) reader.update(categories(relaxed), time);
  let reading;
  for (let i = 0; i < 150; i += 1, time += FRAME_MS) {
    reading = reader.update(categories({ ...relaxed, ...expression }), time);
  }
  return reading;
}

// Both sides of the face at once: both("eyeWide", 0.2) -> {eyeWideLeft: 0.2, eyeWideRight: 0.2}
function both(name, score) {
  return { [`${name}Left`]: score, [`${name}Right`]: score };
}

test("a relaxed face is calm", () => {
  assert.equal(readFace({}).label, "calm");
});

test("small movements stay calm", () => {
  assert.equal(readFace({ ...both("eyeWide", 0.08), ...both("mouthSmile", 0.08) }).label, "calm");
});

test("eyes opened wide, nothing else, reads as afraid", () => {
  // The bug from testing: wide eyes alone were averaged with the still brows and mouth.
  assert.equal(readFace(both("eyeWide", 0.2)).label, "afraid");
});

test("wide eyes count from the player's own relaxed face", () => {
  // Someone whose eyes are naturally open: calibrated at 0.2, so 0.25 is not a change.
  assert.equal(readFace(both("eyeWide", 0.25), both("eyeWide", 0.2)).label, "calm");
});

test("raised inner brows and a stretched mouth read as afraid", () => {
  assert.equal(readFace({ browInnerUp: 0.3, ...both("mouthStretch", 0.3) }).label, "afraid");
});

test("pressed lips read as nervous", () => {
  assert.equal(readFace(both("mouthPress", 0.3)).label, "nervous");
});

test("lowered brows read as angry", () => {
  assert.equal(readFace(both("browDown", 0.25)).label, "angry");
});

test("a smile reads as smiling", () => {
  assert.equal(readFace(both("mouthSmile", 0.5)).label, "smiling");
});

test("a big smile that squints the eyes is still smiling, not angry", () => {
  const smile = { ...both("mouthSmile", 0.8), ...both("eyeSquint", 0.4), ...both("cheekSquint", 0.4) };
  assert.equal(readFace(smile).label, "smiling");
});

test("mouth corners pulled down read as sad", () => {
  assert.equal(readFace(both("mouthFrown", 0.25)).label, "sad");
});

test("a sad face with worried brows is sad, not afraid", () => {
  assert.equal(readFace({ ...both("mouthFrown", 0.3), browInnerUp: 0.2 }).label, "sad");
});
