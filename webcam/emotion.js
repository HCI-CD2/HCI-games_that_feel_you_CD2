// Turns Face Landmarker's 52 movement scores into one label:
// calm, nervous, afraid, angry, sad or smiling.
// No camera or page code lives here, so the same logic can be reused inside the game.
// Tests: webcam/emotion.test.mjs (run with: node --test webcam/emotion.test.mjs)

// The movements ("cues") that count as evidence for each label, and how much each counts.
// Based on the facial movements psychologists associate with each emotion.
// A cue names one or two blendshapes; with two (left and right) their average is used.
// Calm has no list: it is what's left when nothing else is strong enough.
const SIGNALS = {
  nervous: [
    { names: ["mouthPressLeft", "mouthPressRight"], weight: 1 },   // lips pressed together
    { names: ["mouthRollLower", "mouthRollUpper"], weight: 0.8 },  // lips pulled in
  ],
  afraid: [
    { names: ["eyeWideLeft", "eyeWideRight"], weight: 1 },         // eyes opened wide
    { names: ["browInnerUp"], weight: 0.7 },                       // inner brows pulled up
    { names: ["mouthStretchLeft", "mouthStretchRight"], weight: 0.7 },
  ],
  angry: [
    { names: ["browDownLeft", "browDownRight"], weight: 1 },       // brows pulled down
    { names: ["noseSneerLeft", "noseSneerRight"], weight: 0.8 },   // nose wrinkled
    { names: ["eyeSquintLeft", "eyeSquintRight"], weight: 0.4 },   // eyes narrowed (smiles do this too)
  ],
  sad: [
    { names: ["mouthFrownLeft", "mouthFrownRight"], weight: 1 },   // mouth corners pulled down
    { names: ["browInnerUp"], weight: 0.5 },                       // worried brow
  ],
  smiling: [
    { names: ["mouthSmileLeft", "mouthSmileRight"], weight: 1 },   // mouth corners pulled up
    { names: ["cheekSquintLeft", "cheekSquintRight"], weight: 0.5 }, // cheeks raised
  ],
};

// How much the second-strongest cue adds on top of the strongest one.
// One clear movement is enough for a label; a second one that agrees makes it stronger.
const SUPPORT_SHARE = 0.5;

// Starting values to tune by testing on real faces.
const CALIBRATION_MS = 3000; // how long to record the player's relaxed face
const SMOOTHING_MS = 400;    // roughly how long a change must last to count
const THRESHOLD = 0.15;      // evidence needed before a label beats calm

// Creates a reader that remembers this player's relaxed face and recent readings.
// Each call to createEmotionReader() gets its own separate memory (a "closure").
export function createEmotionReader() {
  let baseline = null;         // average relaxed score for each movement
  let baselineSums = {};
  let baselineFrames = 0;
  let calibrationStart = null;
  let lastTime = null;
  let smoothed = noEvidence();

  // MediaPipe gives a list of {categoryName, score}. A lookup by name is easier to use.
  function toScoreMap(categories) {
    const scores = {};
    for (const { categoryName, score } of categories) {
      scores[categoryName] = score;
    }
    return scores;
  }

  // Adds one frame to the running totals; after CALIBRATION_MS, turns the totals into averages.
  // Returns how far through calibration we are, from 0 to 1.
  function calibrate(scores, timeMs) {
    if (calibrationStart === null) calibrationStart = timeMs;

    for (const [name, score] of Object.entries(scores)) {
      baselineSums[name] = (baselineSums[name] ?? 0) + score;
    }
    baselineFrames += 1;

    const progress = Math.min(1, (timeMs - calibrationStart) / CALIBRATION_MS);
    if (progress === 1) {
      baseline = {};
      for (const [name, sum] of Object.entries(baselineSums)) {
        baseline[name] = sum / baselineFrames;
      }
      lastTime = timeMs;
    }
    return progress;
  }

  // How far one cue has risen above the relaxed face: the average over its blendshapes.
  // Below the relaxed face counts as 0, not negative.
  function cueRise(names, scores) {
    let rise = 0;
    for (const name of names) {
      rise += (scores[name] ?? 0) - (baseline[name] ?? 0);
    }
    return Math.max(0, rise / names.length);
  }

  // Evidence for one label: its strongest cue, plus SUPPORT_SHARE of the second strongest.
  // (An average of all cues was used before. It hid a single strong movement, such as
  // wide eyes alone, behind the parts of the face that did not move.)
  function evidenceFor(cues, scores) {
    const values = cues
      .map(({ names, weight }) => weight * cueRise(names, scores))
      .sort((a, b) => b - a);
    return values[0] + SUPPORT_SHARE * (values[1] ?? 0);
  }

  // Call once per analysed frame. Returns the current reading.
  function update(categories, timeMs) {
    const scores = toScoreMap(categories);

    if (baseline === null) {
      return { calibrating: true, progress: calibrate(scores, timeMs) };
    }

    // How far to move toward the new value. Depends on the time since the last frame,
    // so smoothing behaves the same at 15 or 60 frames per second.
    const blend = 1 - Math.exp(-(timeMs - lastTime) / SMOOTHING_MS);
    lastTime = timeMs;

    for (const [label, cues] of Object.entries(SIGNALS)) {
      smoothed[label] += blend * (evidenceFor(cues, scores) - smoothed[label]);
    }

    return { calibrating: false, ...pickLabel(smoothed), evidence: { ...smoothed } };
  }

  // Forgets the relaxed face so the next 3 seconds are recorded again.
  function recalibrate() {
    baseline = null;
    baselineSums = {};
    baselineFrames = 0;
    calibrationStart = null;
    smoothed = noEvidence();
  }

  return { update, recalibrate };
}

// Evidence of 0 for every label, e.g. { nervous: 0, afraid: 0, ... }.
function noEvidence() {
  return Object.fromEntries(Object.keys(SIGNALS).map((label) => [label, 0]));
}

// Chooses the label with the most evidence, or calm if none passes the threshold.
// Confidence is a 0 to 1 measure of signal strength, not a true probability.
function pickLabel(evidence) {
  let label = "calm";
  let strongest = 0;
  for (const [name, value] of Object.entries(evidence)) {
    if (value > strongest) {
      label = name;
      strongest = value;
    }
  }

  if (strongest < THRESHOLD) {
    return { label: "calm", confidence: 1 - strongest / THRESHOLD };
  }
  return { label, confidence: Math.min(1, strongest / (2 * THRESHOLD)) };
}

export { THRESHOLD };
