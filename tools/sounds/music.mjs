// The game's music, written as data and played by small instruments made of maths.
// Run it with: node tools/sounds/music.mjs
//
// Every track loops. Notes and echoes that ring past the end are carried over to the
// start, so the jump back can't be heard.
//
// All tracks share the hero's five notes, the "key motif": A E D B C. The boss gets stuck
// on the first four and starts over. Breaking the loop lets the fifth note, C, sound.
import { mkdirSync, writeFileSync } from "node:fs";
import { RATE, random, saveWav, measure } from "./audio.mjs";

const FOLDER = new URL("../../sound_concepts/music/", import.meta.url);
const BEAT = 0.5; // seconds, which is 120 beats a minute
const BEATS_PER_BAR = 4;

const samplesIn = (beats) => Math.round(beats * BEAT * RATE);
const smooth = (x) => Math.sin(Math.min(x, 1) * Math.PI / 2) ** 2; // 0 to 1 without corners

// ---------------------------------------------------------------- Building blocks

// "A4" to 440. Each step on the piano multiplies the frequency by the 12th root of 2.
const STEPS_FROM_C = { C: 0, "C#": 1, D: 2, "D#": 3, E: 4, F: 5, "F#": 6, G: 7, "G#": 8, A: 9, "A#": 10, B: 11 };
function pianoKey(note) {
  return STEPS_FROM_C[note.slice(0, -1)] + 12 * (Number(note.at(-1)) + 1);
}
const frequency = (note) => 440 * 2 ** ((pianoKey(note) - 69) / 12);

// A saw wave jumps once per cycle. This rounds the jump off, which avoids harsh false tones.
function saw(phase, step) {
  let value = 2 * phase - 1;
  if (phase < step) value += (1 - phase / step) ** 2;
  else if (phase > 1 - step) value -= (1 - (1 - phase) / step) ** 2;
  return value;
}

// A resonant filter. Its cutoff can move while it runs. Returns the lows, middle and highs.
function createFilter(resonance = 0) {
  const damping = 2 - 2 * resonance;
  let a = 0, b = 0, g = 0, scale = 0;
  return {
    low: 0, band: 0, high: 0,
    tune(hz) {
      g = Math.tan(Math.PI * Math.min(hz, RATE * 0.45) / RATE);
      scale = 1 / (1 + g * (g + damping));
    },
    run(input) {
      const rest = input - b;
      this.band = scale * (a + g * rest);
      this.low = b + g * this.band;
      this.high = input - damping * this.band - this.low;
      a = 2 * this.band - a;
      b = 2 * this.low - b;
    },
  };
}

// ---------------------------------------------------------------- Instruments
// Each one adds a single note to a track. Writing past the end continues at the start.
// Bells, strings, pianos and drums fade by themselves, so they ignore the note's length.

function addNote(track, start, seconds, sampleAt) {
  const length = Math.round(seconds * RATE);
  const fadeOut = Math.min(length, 320);
  let at = (start + track.length) % track.length;
  for (let i = 0; i < length; i++) {
    track[at] += sampleAt(i / RATE, i) * Math.min(1, (length - i) / fadeOut);
    at = at + 1 === track.length ? 0 : at + 1;
  }
}

// Detuned saws through a filter that closes after each note starts, like an analog synth.
function synth(track, start, seconds, note, level, sound) {
  const hz = frequency(note);
  const saws = sound.detune.map((cents, i) => ({
    step: (hz * 2 ** (cents / 1200)) / RATE,
    phase: (i * 0.618 + hz * 0.37) % 1,
  }));
  const filter = createFilter(sound.resonance);
  const { attack, decay, sustain, release, cutoff, sweep = 0, sweepTime = 1, swell = 0, sub = 0, drive = 1 } = sound;

  addNote(track, start, seconds + release * 7, (time, i) => {
    if (i % 16 === 0) {
      const breath = swell * Math.sin(Math.PI * Math.min(time / (seconds + release), 1)) ** 2;
      filter.tune(cutoff + sweep * level * Math.exp(-time / sweepTime) + breath);
    }
    let sum = 0;
    for (const one of saws) {
      sum += saw(one.phase, one.step);
      one.phase = (one.phase + one.step) % 1;
    }
    filter.run(sum / saws.length);
    let volume = smooth(time / attack) * (sustain + (1 - sustain) * Math.exp(-Math.max(time - attack, 0) / decay));
    if (time > seconds) volume *= Math.exp(-(time - seconds) / release);
    const mixed = sub ? filter.low + sub * Math.sin(2 * Math.PI * hz * time) : filter.low;
    return level * volume * Math.tanh(drive * mixed) / drive;
  });
}

// One sine wave bending another gives glassy tones. The bending fades first, as in a real
// bell, where the bright part dies away before the hum.
function bell(track, start, seconds, note, level, sound) {
  const hz = frequency(note);
  const { ratio, bend, bendTime, ring, attack = 0.003 } = sound;
  const safeBend = Math.min(bend, (14000 / hz - 1) / ratio - 1); // keep every overtone below the limit
  addNote(track, start, ring * 6, (time) => {
    const angle = 2 * Math.PI * hz * time;
    const bending = safeBend * level * Math.exp(-time / bendTime) * Math.sin(angle * ratio);
    const tone = Math.sin(angle + bending) + 0.35 * Math.sin(angle * 1.003 + 1);
    return 0.7 * level * smooth(time / attack) * Math.exp(-time / ring) * tone;
  });
}

// A burst of noise going round a short loop, losing its brightness each time: a plucked string.
function string(track, start, seconds, note, level, sound) {
  const period = RATE / frequency(note) - 0.5; // the averaging below adds half a sample
  const whole = Math.floor(period), part = period - whole;
  const loop = new Float64Array(whole + 2);
  const noise = random(pianoKey(note) * 7919);
  let dark = 0;
  for (let i = 0; i < loop.length; i++) loop[i] = dark += sound.pick * (noise() * 2 - 1 - dark);
  const average = loop.reduce((sum, x) => sum + x, 0) / loop.length;
  const loudest = Math.max(...loop.map((x) => Math.abs(x - average)));
  for (let i = 0; i < loop.length; i++) loop[i] = (loop[i] - average) / loudest;

  const keep = Math.exp(-period / RATE / sound.ring);
  const read = (i) => loop[(i + loop.length) % loop.length];
  let last = 0;
  addNote(track, start, sound.ring * 6, (time, i) => {
    const value = read(i - whole) * (1 - part) + read(i - whole - 1) * part;
    loop[i % loop.length] = keep * (value + last) / 2;
    last = value;
    return level * smooth(time / 0.002) * value;
  });
}

// A soft piano: a stack of pure tones where the higher ones are quieter and shorter.
function felt(track, start, seconds, note, level, sound) {
  const hz = frequency(note);
  const tones = [1, 2, 3, 4, 5, 6].map((n) => ({
    speed: 2 * Math.PI * hz * n * Math.sqrt(1 + 0.0004 * n * n), // real strings are slightly sharp up high
    level: Math.exp(-(n - 1) * sound.dark) / n,
    ring: sound.ring / (0.6 + 0.4 * n),
  }));
  addNote(track, start, sound.ring * 6, (time) => {
    let sum = 0;
    for (const tone of tones) sum += tone.level * Math.sin(tone.speed * time) * Math.exp(-time / tone.ring);
    return level * smooth(time / 0.006) * sum;
  });
}

// Drums, switches and relays: a few short tones for the body, and filtered noise for the contact.
function strike(track, start, seconds, note, level, sound, chance) {
  const pitch = 1 + (chance() - 0.5) * 0.06; // no two key presses are quite the same
  const filter = createFilter(sound.noise.focus ?? 0.3);
  filter.tune(sound.noise.hz * pitch);
  const longest = Math.max(sound.noise.decay, ...sound.tones.map((tone) => tone.decay));
  const phases = sound.tones.map(() => 0);
  addNote(track, start, longest * 7, (time) => {
    filter.run(chance() * 2 - 1);
    let sum = sound.noise.level * filter.band * Math.exp(-time / sound.noise.decay);
    sound.tones.forEach((tone, n) => {
      const hz = tone.hz * pitch + (tone.drop ?? 0) * Math.exp(-time / 0.025);
      phases[n] += (2 * Math.PI * hz) / RATE;
      sum += tone.level * Math.sin(phases[n]) * Math.exp(-time / tone.decay);
    });
    return level * smooth(time / 0.0015) * sum;
  });
}

// Noise that slides from one pitch to another while it grows.
function whoosh(track, start, seconds, note, level, sound, chance) {
  const filter = createFilter(0.6);
  addNote(track, start, seconds + 0.12, (time, i) => {
    const progress = Math.min(time / seconds, 1);
    if (i % 16 === 0) filter.tune(sound.from * (sound.to / sound.from) ** progress);
    filter.run(chance() * 2 - 1);
    return level * filter.band * progress ** 2 * (time > seconds ? Math.exp(-(time - seconds) / 0.02) : 1);
  });
}

// ---------------------------------------------------------------- Sounds (settings for the instruments)

const PAD = { detune: [-9, -3, 4, 10], resonance: 0.1, attack: 0.7, decay: 1, sustain: 1, release: 0.55, cutoff: 620, swell: 600 };
const TENSE_PAD = { ...PAD, attack: 0.08, release: 0.15, cutoff: 600, swell: 700, resonance: 0.3 };
const BASS = { detune: [-4, 4], resonance: 0.25, attack: 0.012, decay: 0.5, sustain: 0.55, release: 0.07, cutoff: 170, sweep: 520, sweepTime: 0.16, sub: 0.55, drive: 1.6 };
const DRIVEN_BASS = { ...BASS, decay: 0.16, sustain: 0.35, release: 0.04, cutoff: 260, sweep: 900, sweepTime: 0.08, resonance: 0.4, drive: 2.4 };
const PLUCK = { detune: [-6, 5], resonance: 0.35, attack: 0.004, decay: 0.16, sustain: 0, release: 0.12, cutoff: 260, sweep: 1900, sweepTime: 0.07 };
const PULSE = { ...PLUCK, decay: 0.09, release: 0.05, cutoff: 200, sweep: 900, sweepTime: 0.05 };
const TRAP = { detune: [-11, 0, 9], resonance: 0.45, attack: 0.004, decay: 0.14, sustain: 0.12, release: 0.05, cutoff: 650, sweep: 1700, sweepTime: 0.08, drive: 1.5 };
const SINGING = { detune: [-5, 5], resonance: 0.1, attack: 0.06, decay: 0.8, sustain: 0.6, release: 0.25, cutoff: 900, sweep: 500, sweepTime: 0.3 };

const GLASS = { ratio: 3.5, bend: 0.9, bendTime: 0.12, ring: 0.65 };
const WARM_BELL = { ratio: 2, bend: 1.1, bendTime: 0.25, ring: 0.7 };
const TICKING_GLASS = { ratio: 3, bend: 0.8, bendTime: 0.04, ring: 0.13 };
const CLANG = { ratio: 1.414, bend: 3.2, bendTime: 0.16, ring: 0.28 };

const MUTED_STRING = { pick: 0.16, ring: 0.16 };
const OPEN_STRING = { pick: 0.14, ring: 0.7 };
const FELT = { dark: 0.55, ring: 1.3 };
const THUMB = { dark: 1.3, ring: 0.45 };

const KICK = { tones: [{ hz: 50, drop: 110, decay: 0.13, level: 1 }], noise: { hz: 900, decay: 0.006, level: 0.25 } };
const BOOM = { tones: [{ hz: 41, drop: 90, decay: 0.32, level: 1 }], noise: { hz: 420, decay: 0.09, level: 0.7 } };
const SPACEBAR = { tones: [{ hz: 185, decay: 0.045, level: 0.7 }, { hz: 410, decay: 0.022, level: 0.35 }], noise: { hz: 1100, decay: 0.028, level: 0.8 } };
const KEY_DOWN = { tones: [{ hz: 620, decay: 0.009, level: 0.5 }, { hz: 1480, decay: 0.006, level: 0.3 }], noise: { hz: 1900, decay: 0.008, level: 0.8 } };
const KEY_UP = { tones: [{ hz: 980, decay: 0.006, level: 0.35 }], noise: { hz: 2500, decay: 0.005, level: 0.6 } };
const RELAY = { tones: [{ hz: 830, decay: 0.03, level: 0.4 }, { hz: 1370, decay: 0.022, level: 0.3 }], noise: { hz: 1500, decay: 0.01, level: 0.8, focus: 0.6 } };
const CLOCK = { tones: [{ hz: 1720, decay: 0.012, level: 0.5 }], noise: { hz: 2600, decay: 0.004, level: 0.5 } };

const TOM = { tones: [{ hz: 98, drop: 60, decay: 0.09, level: 1 }], noise: { hz: 480, decay: 0.03, level: 0.5 } };

const DASH = { from: 250, to: 2000 };
const RISER = { from: 300, to: 1900 };

// ---------------------------------------------------------------- Effects

// Runs an effect over a loop with its memory already full of the end of that loop,
// so its echoes carry over from the end to the start.
function aroundLoop(input, effect) {
  const output = new Float64Array(input.length);
  const warmUp = Math.min(input.length, RATE * 10);
  for (let i = input.length - warmUp; i < input.length; i++) effect(input[i]);
  for (let i = 0; i < input.length; i++) output[i] = effect(input[i]);
  return output;
}

function lowCut(hz) {
  const filter = createFilter();
  filter.tune(hz);
  return (input) => {
    filter.run(input);
    return filter.high;
  };
}

// Echoes three sixteenths apart, each one quieter and darker.
function delay() {
  const line = new Float64Array(samplesIn(0.75));
  let at = 0, dark = 0;
  return (input) => {
    const echo = line[at];
    dark += 0.3 * (echo - dark);
    line[at] = input + 0.42 * dark;
    at = (at + 1) % line.length;
    return echo;
  };
}

// A room: eight echoes of different lengths that all feed each other until they blur.
function reverb(seconds = 2.4) {
  const lines = [977, 1153, 1361, 1523, 1787, 2011, 2293, 2609].map((length) => ({
    memory: new Float64Array(length), at: 0, dark: 0, value: 0,
    keep: 10 ** ((-3 * length) / RATE / seconds),
  }));
  const blur = [241, 367, 557].map((length) => ({ memory: new Float64Array(length), at: 0 }));
  const clean = lowCut(220);
  return (input) => {
    let sound = clean(input);
    for (const one of blur) {
      const old = one.memory[one.at];
      const fed = sound + 0.6 * old;
      one.memory[one.at] = fed;
      one.at = (one.at + 1) % one.memory.length;
      sound = old - 0.6 * fed;
    }
    let sum = 0;
    for (const line of lines) {
      line.dark += 0.38 * (line.memory[line.at] - line.dark);
      line.value = line.dark * line.keep;
      sum += line.value;
    }
    let output = 0;
    lines.forEach((line, n) => {
      line.memory[line.at] = sound + line.value - sum / 4;
      line.at = (line.at + 1) % line.memory.length;
      output += n % 2 ? line.value : -line.value;
    });
    return output * 0.4;
  };
}

// Makes room for the kick: everything else dips when it hits, then recovers.
function duck(samples, kicks, depth) {
  const dip = new Float64Array(samples.length);
  const length = samplesIn(0.75);
  for (const kick of kicks) {
    for (let i = 0; i < length; i++) {
      const at = (samplesIn(kick.beat) + i) % samples.length;
      const amount = kick.level * smooth(i / 160) * (1 - smooth(i / length));
      dip[at] = Math.max(dip[at], amount);
    }
  }
  return samples.map((sample, i) => sample * (1 - depth * dip[i]));
}

// ---------------------------------------------------------------- Reading the scores

// A melody, written in equal steps: a note name starts a note, - holds it, . is silence,
// and | separates bars. A note can end in ! (loud) or ? (soft).
function melody(step, text) {
  const notes = [];
  text.trim().split("|").forEach((bar, n) => {
    const steps = bar.trim().split(/\s+/);
    if (steps.length * step !== BEATS_PER_BAR) throw new Error(`Bar ${n + 1} has ${steps.length} steps: ${bar}`);
    steps.forEach((what, i) => {
      if (what === "-") notes.at(-1).beats += step;
      else if (what !== ".") {
        const level = what.endsWith("!") ? 1 : what.endsWith("?") ? 0.45 : 0.75;
        notes.push({ beat: n * BEATS_PER_BAR + i * step, beats: step, note: what.replace(/[!?]/, ""), level });
      }
    });
  });
  return notes;
}

// A drum pattern in sixteenths: x is loud, o is soft, and - is barely there.
function drums(text) {
  const levels = { x: 1, o: 0.55, "-": 0.25 };
  return [...text.replace(/[\s|]/g, "")]
    .map((what, i) => ({ beat: i / 4, beats: 0.25, level: levels[what] }))
    .filter((hit) => hit.level);
}

// The notes held above the bass in each chord. Neighbouring chords share notes or move by a
// step, so the pad glides instead of jumping.
const CHORDS = {
  Am7: "G3 C4 E4 A4",
  Fmaj9: "A3 C4 E4 G4",
  Dm11: "A3 C4 F4 G4",
  Em7: "B3 D4 E4 G4",
  Cmaj9: "B3 D4 E4 G4",
  G6: "B3 D4 E4 A4",
  D9: "C4 E4 F#4 A4",
  Esus: "B3 D4 E4 A4",
  Am: "A3 C4 E4 A4",
  F: "A3 C4 F4 A4",
  Dm: "A3 D4 F4 A4",
  Bb: "A#3 D4 F4 G4",
  E7: "G#3 B3 D4 E4",
  GoverA: "A3 D4 G4 B4",
  WideAm: "A3 E4 C5 G5",
  WideF: "A3 F4 C5 G5",
  WideC: "G3 E4 C5 G5",
  WideG: "G3 D4 B4 G5",
  WideDm: "A3 F4 C5 A5",
  WideE: "G#3 E4 B4 G#5",
};

const barsOf = (text) => text.replaceAll("|", " ").trim().split(/\s+/);

// Holds each chord until the next different one.
function pads(chords) {
  const held = [];
  barsOf(chords).forEach((name, bar) => {
    if (held.at(-1)?.name === name) held.at(-1).beats += BEATS_PER_BAR;
    else held.push({ name, beat: bar * BEATS_PER_BAR, beats: BEATS_PER_BAR });
  });
  return held.flatMap(({ name, beat, beats }) =>
    CHORDS[name].split(" ").map((note) => ({ beat, beats, note, level: 0.75 })));
}

const octaves = (note, up) => note.slice(0, -1) + (Number(note.at(-1)) + up);

// Plays a chord one note at a time. Each bar has 16 steps: 0 to 3 pick a note of the
// chord, 4 to 7 pick the same notes an octave higher, and . is silence.
function arpeggio(chords, patterns, up = 1) {
  return barsOf(chords).flatMap((name, bar) => [...patterns[bar]].flatMap((pick, i) => {
    if (pick === ".") return [];
    const note = octaves(CHORDS[name].split(" ")[pick % 4], up + Math.floor(pick / 4));
    return { beat: bar * BEATS_PER_BAR + i / 4, beats: 0.25, note, level: i % 4 === 0 ? 0.8 : 0.55 };
  }));
}

// ---------------------------------------------------------------- Score: menu

const MENU_CHORDS = "Am7 Am7 Fmaj9 Fmaj9 | Cmaj9 Cmaj9 G6 G6 | Am7 Am7 Dm11 Dm11 | Fmaj9 Fmaj9 Esus Esus";

const MENU_BASS = melody(0.5, `
  A1 - - - - - - - | - - - - . . G1 - | F1 - - - - - - - | - - - - . . C2 -
  | C2 - - - - - - - | - - - - . . B1 - | G1 - - - - - - - | - - - - . . G1 -
  | A1 - - - - - - - | - - - - . . E1 - | D2 - - - - - - - | - - - - . . A1 -
  | F1 - - - - - - - | - - - - . . F1 - | E1 - - - - - - - | - - - - . . G1 -`);

// The key motif, then answers to it. The last bar hangs on B, so the loop wants to go round.
const MENU_MELODY = melody(0.25, `
  A4 - - E5! - - D5 - B4 - C5! - - - - - | - - - - . . . . . . . . . . . .
  | . . . . E5? - - - - - C5? - - - - - | A4 - - - - - - - . . . . . . . .
  | G4 - - D5! - - C5 - A4 - B4! - - - - - | - - - - . . . . . . . . G5? - - -
  | D5 - - - - - - - . . . . B4? - - - | A4 - - - - - - - . . . . . . . .
  | A4 - - E5! - - D5 - B4 - C5! - - - - - | - - - - . . G5 - - - E5 - - - - -
  | D5 - - A5! - - G5 - E5 - F5! - - - - - | - - - - . . . . . . . . E5? - - -
  | C5 - - - - - G5 - - - E5 - - - - - | A5 - - - - - - - . . . . E5? - - -
  | D5 - - - - - A4 - - - - - . . . . | B4 - - - - - - - - - - - . . . .`);

const MENU_ARPEGGIO = arpeggio(MENU_CHORDS, [
  "0...1...2...1...", "0...1...3...2...", "0...1...2...1...", "0...1...3...2...",
  "0...1...2...3...", "2...1...2...3...", "0...1...2...3...", "0...2...1.......",
  "0...1.2.3...2...", "0...1.2.3...1...", "1...2.1.3...2...", "1...2.1.3...2...",
  "0...1.2.3...2...", "0...1.2.3...1...", "0...1...2...3...", "0...1...2.......",
], 0);

// ---------------------------------------------------------------- Score: the stage

// Four parts of eight bars: A, a variation of it, a brighter middle that falls through
// new chords, and a return where the bass steps down A, F#, F, E.
const STAGE_CHORDS = `
  Am7 Am7 Fmaj9 Fmaj9 | Dm11 Dm11 Em7 Em7
  | Am7 Am7 Fmaj9 Fmaj9 | Cmaj9 Cmaj9 G6 Em7
  | Dm11 Dm11 G6 G6 | Cmaj9 Cmaj9 Fmaj9 Esus
  | Am7 Am7 D9 D9 | Fmaj9 Fmaj9 Esus Em7`;

const STAGE_BASS = melody(0.5, `
  A1 - - - - - E2 - | A1 - - - . . G1 - | F1 - - - - - C2 - | F1 - - - . . E2? -
  | D2 - - - - - A1 - | D2 - - - . . F1 - | E1 - - - - - B1 - | E1 - - - G1 - B1? -
  | A1 - - A1 - - E2 - | A1 - - A1 . . G1 - | F1 - - F1 - - C2 - | F1 - - F1 . . B1? -
  | C2 - - C2 - - G1 - | C2 - - C2 . . B1 - | G1 - - G1 - - D2 - | E1 - - E1 . B1 D2 -
  | D2 - A1 - D2 - F2 - | D2 - - - A1 - F1 - | G1 - D2 - G1 - B1 - | G1 - - - D2 - B1 -
  | C2 - G1 - C2 - E2 - | C2 - - - G1 - E1 - | F1 - C2 - F1 - A1 - | E1 - B1 - E1 - G1 -
  | A1 - - - - - - - | A1 . . A1 - - G1 - | F#1 - - - - - - - | F#1 . . F#1 - - A1 -
  | F1 - - - - - - - | F1 . . F1 - - C2 - | E1 - - E1 - - B1 - | E1 - - E1 - B1 G1 -`);

// The low voice of the conversation: it asks with the key motif, and the lead answers.
const STAGE_PLUCKS = melody(0.25, `
  A3! . . E4! . . D4 . B3 . C4! . . . . . | . . . . . . . . . . . . G4 . E4? .
  | . . . . . . . . C4 . . E4 . . . . | A4 . . . . . G4 . . . E4? . . . . .
  | D4! . . A4! . . G4 . E4 . F4! . . . . . | . . . . . . . . . . . . A4 . F4? .
  | . . . . . . . . B3 . . D4 . . . . | G4 . . . . . E4 . . . D4 . B3? . . .
  | . . . . E4 . . . . . . B4 . . . . | . . G4 . . . . . E4? . . . . . . .
  | . . . . C4 . . . . . . A4 . . . . | . . G4 . . . . . E4 . . . C4? . . .
  | G3! . . D4! . . C4 . A3 . B3! . . . . . | . . . . . . . . . . . . E4 . G4? .
  | . . . . D4 . . . . . . B4 . . . . | . . G4 . . . . . E4 . . . D4 . B3? .
  | D4! . . F4 . . A4 . . . E4 . . . . . | . . . . C5 . . . A4 . . . F4? . . .
  | B3! . . D4 . . G4 . . . E4 . . . . . | . . . . B4 . . . A4 . . . G4? . . .
  | C4! . . E4 . . G4 . . . D4 . . . . . | . . . . B4 . . . G4 . . . E4? . . .
  | A3! . . C4 . . E4 . . . G4 . . . . . | A4 . . . . . E4 . . . B3? . . . . .
  | A3! . . E4! . . D4 . B3 . C4! . . . . . | . . . . . . . . E4 . . . G4 . E4? .
  | D4! . . A4! . . G4 . E4 . F#4! . . . . . | . . . . . . . . A4 . . . F#4 . E4? .
  | . . . . C4 . . E4 . . G4 . . . . . | A4 . . . . . . . . . E4 . . . C4? .
  | . . . . B3 . . E4 . . A4 . . . . . | G4 . . . . . E4 . . . D4 . B3? . . .`);

// Far-off bells, one or two in a phrase.
const STAGE_BELLS = melody(1, `
  . . . . | . . . B5? | . . . . | . . E5 .
  | . . . . | . . . A5? | . . . . | . . B5? .
  | . . . . | . . E5 G5? | . . . . | . . . C6?
  | . . . . | . . . D6? | . . . . | . B5 . .
  | . . . . | . . . . | . . . . | . . . .
  | . . . . | . . . . | . . . . | . D6? . B5
  | . . . . | . . . . | . . . . | . . . .
  | . . . . | . . E5 C6? | . . . . | . B5? . .`);

// A long falling line that only appears in the middle part.
const STAGE_COUNTER = melody(2, `
  . . | . . | . . | . . | . . | . . | . . | . . | . . | . . | . . | . . | . . | . . | . . | . .
  | F5 - | E5 - | D5 - | B4 - | D5 - | E5 - | C5 - | B4 -
  | . . | . . | . . | . . | E5? - | C5? - | B4? - | . .`);

const STAGE_KICK = drums(`
  x.........o..... x.......x....... x.........o..... x.......x..o....
  x.........o..... x.......x....... x.........o..... x.....x.......o.
  x.........o..... x.......x....... x..o......o..... x.......x..o....
  x.........o..... x.......x..o.... x.........o..... x.....x...o.....`);
const STAGE_SPACEBAR = drums(`
  ....x.......x... ....x.......x... ....x.......x... ....x.......x..-
  ....x.......x... ....x..-....x... ....x.......x... ....x.......x.oo
  ....x.......x... ....x.......x... ....x.......x... ....x..-....x..-
  ....x.......x... ....x.......x... ....x.......x... ....x...o.oox.x.`);
const STAGE_KEYS = drums(`
  o.-.--o.o.-.--.. o.-.--o.-.o.--o. o.-.--o.o.-.--.. o.-.--o.-.oo-.o-
  o.-.--o.o.-.--.. o.-.--o.-.o.--o. o.-.--o.o.-.--.. o.-.-oo.x-oo....
  o--.--o.o--.--.. o--.--o.-.o.--o. o--.--o.o--.--.. o--.--o.-.oo-.o-
  o--.--o.o--.--.. o--.--o.-.o.--o. ....--o.o--.--.. o--.-oo.........`);
const STAGE_CLOCK = drums("..o...o...o...o.".repeat(7) + "..o...o........." + "..o...o...o...o.".repeat(7) + "..o...o.o.o.....");
const STAGE_RELAY = drums(`
  ................ ..............oo ................ ..........o.....
  ................ ..............oo ................ ................
  ................ ..............oo ................ .o........o.....
  ................ ..............oo ................ ..........o..o..`);

// A is never a half step away from a note of the stage's chords, so this pulse fits them all.
const STAGE_PULSE = melody(0.5, `
  A3 . A3? A3? A3 . A3? . | A3 . A3? A3? . A3 A3? . | A3 . A3? A3? A3 . A3? . | A3 . A3? A3? . A3 A4? .
  | A3 . A3? A3? A3 . A3? . | A3 . A3? A3? . A3 A3? . | A3 . A3? A3? A3 . A3? . | A3 . A3? . A4? . A3? .
  | A3 A3? A3? A3 A3? A3? A3 . | A3 A3? A3? A3 A3? A3? A4? . | A3 A3? A3? A3 A3? A3? A3 . | A3 A3? . A3 A3? A3? A4? .
  | A3 A3? A3? A3 A3? A3? A3 . | A3 A3? A3? A3 A3? A3? A4? . | A3 A3? A3? A3 A3? A3? A3 . | A3 . A3? . . . . .`);

const STAGE_MELODY = melody(0.25, `
  . . . . . . . . . . . . . . . . | . . . . . . . . . . . . . . . .
  | E5! - - C5 - - A4 - - - - - . . . . | . . . . . . . . . . . . . . . .
  | . . . . . . . . . . . . . . . . | . . . . . . . . . . . . . . . .
  | G5! - - E5 - - D5 - B4 - - - - - . . | . . . . . . . . . . . . . . . .
  | A4! - - E5! - - D5 - B4 - C5! - - - - - | - - - - - - - - . . . . . . . .
  | A4 - - E5! - - D5 - C5 - G5! - - - - - | - - - - - - - - . . . . . . . .
  | . . . . . . . . . . . . . . . . | G5 - - - E5 - - - D5 - - - . . . .
  | B4 - - D5 - - G5! - - - A5 - - - - - | G5 - - - - - E5 - - - - - . . . .
  | A4 - - - - - - - D5 - - - - - - - | A5! - - - - - - - G5 - - - - - - -
  | G5 - - - - - D5 - - - E5 - - - - - | B5! - - - - - - - A5 - - - - - - -
  | G5 - - - - - - - E5 - - - - - - - | B5! - - - - - - - G5 - - - - - - -
  | A5 - - - - - E5 - - - C5 - - - - - | D5 - - - - - B4 - - - - - . . . .
  | . . . . . . . . . . . . . . . . | A4? - - E5 - - D5 - B4 - C5 - - - - -
  | . . . . . . . . . . . . . . . . | D5? - - A5 - - G5 - E5 - F#5 - - - - -
  | C6! - - - - - A5 - G5 - - - E5 - - - | - - - - . . . . . . . . . . . .
  | D5 - - E5 - - A5 - - - B5! - - - - - | - - - - G5 - - - - - - - . . . .`);

const REST = "................";
const STAGE_ARPEGGIO = arpeggio(STAGE_CHORDS, [
  "0...1...2...1...", "0...1...3...1...", REST, "0...1...2...1.2.",
  "0...1...2...3...", "0...1...3...2...", REST, "0...2...3...2.1.",
  "0..1..2..3..2...", "0..1..2..3..1...", "0..1..2..3..2...", "0..1..2..3..2.1.",
  "0..1..2..3..4...", "0..1..2..3..2...", "0..1..2..3..2...", "0..1..2..1......",
  REST, "........0.1.2.3.", REST, "........0.1.2.3.",
  REST, "........0.1.2.3.", REST, "0.1.2.3.4.3.2.1.",
  "0.120.120.120.12", "0.130.130.130.13", "0.120.120.120.12", "0.130.130.130.13",
  "0.120.120.120.12", "3.213.213.213.21", "0..1..2..3..2...", "0...1...2.......",
]);

// ---------------------------------------------------------------- Score: the boss

// One entry for each thing the boss does, at the beat where it does it. `trap` is the key
// motif without its last note. It restarts at every step and is pushed higher each time.
// E7 at the end promises A, but the loop lands on F instead.
const BOSS_STEPS = [
  { beat: 0, beats: 3, bass: "F1", chord: "A3 C4 E4", trap: "A4 E5 D5 B4", every: 0.5 },
  { beat: 3, beats: 3, bass: "F#1", chord: "A3 C4 E4", trap: "A4 E5 D5 B4", every: 0.5, action: "shots" },
  { beat: 6, beats: 3, bass: "G1", chord: "B3 D4 G4", trap: "A4 E5 D5 B4", every: 0.5, exit: "D5 G5 B5 D6" },
  { beat: 9, beats: 5, bass: "G#1", chord: "B3 D4 F4", trap: "B4 F5 E5 D5", every: 0.5, action: "dash", exit: "B4 D5 G#5 B5" },
  { beat: 14, beats: 5, bass: "A1", chord: "A3 D4 F4", trap: "D5 A5 G5 E5", every: 0.25, action: "shots", exit: "D5 F5 A5 D6" },
  { beat: 19, beats: 3, bass: "B1", chord: "A3 D4 F4", trap: "D5 B5 A5 F5", every: 0.25, action: "dash", exit: "D5 F5 B5 D6" },
  { beat: 22, beats: 1, bass: "E2", chord: "G#3 B3 D4 F4", trap: "E5 D6 B5 G#5", every: 0.25 },
  { beat: 23, beats: 1, bass: "E1", chord: "G#3 B3 D4 E4", trap: "", every: 0.25 },
];
const BOSS_ACTIONS = BOSS_STEPS.filter((step) => step.action);

// Goes round and round a step's four notes until the next step cuts it off.
const BOSS_TRAP = BOSS_STEPS.filter((step) => step.trap).flatMap((step) => {
  const notes = step.trap.split(" ");
  return Array.from({ length: step.beats / step.every }, (_, i) => ({
    beat: step.beat + i * step.every, beats: step.every, note: notes[i % notes.length],
    level: (i % 4 === 0 ? 0.8 : 0.55) + step.beat * 0.012,
  }));
});

const BOSS_BASS = BOSS_STEPS.flatMap((step) => {
  if (!step.trap) return [{ beat: step.beat, beats: 0.5, note: step.bass, level: 0.9 }];
  return Array.from({ length: step.beats * 2 }, (_, i) => ({
    beat: step.beat + i / 2, beats: 0.35, note: i % 4 === 3 ? octaves(step.bass, 1) : step.bass,
    level: i === 0 ? 1 : i % 2 ? 0.6 : 0.75,
  }));
});

const BOSS_PADS = BOSS_STEPS.flatMap((step) => step.chord.split(" ").map((note) =>
  ({ beat: step.beat, beats: step.trap ? step.beats : 0.6, note, level: 0.6 + step.beat * 0.015 })));

// The way out. It's the only warm sound here, and it climbs while the exit is open.
const BOSS_EXIT = BOSS_STEPS.filter((step) => step.exit).flatMap((step) => {
  const rhythm = step.beat === 6 ? [0, 0.5, 1, 1.5] : [1, 1.5, 2, 2.5];
  return step.exit.split(" ").map((note, i) =>
    ({ beat: step.beat + rhythm[i], beats: 0.5, note, level: step.beat === 6 ? 0.95 : 0.65 }));
});

// The last note leans on G#, one step below home, and then everything is wound back.
const BOSS_LEANING = [{ beat: 23, beats: 0.5, note: "G#5", level: 1 }, { beat: 23, beats: 0.5, note: "B4", level: 0.7 }];
const BOSS_REWIND = "E6 D6 B5 G#5 F5 D5 B4 G#4".split(" ").map((note, i) =>
  ({ beat: 23.5 + i / 16, beats: 1 / 16, note, level: 0.9 - i * 0.06 }));

const BOSS_KICK = drums(`
  x..o..o.....x... o..o..o.x..o..o. o...x..o..o..o.. o..o..o.x..o..o.
  x..o..o..o..x..o x.o.o.o.x.o.....`);
const BOSS_KEYS = drums(`
  o.-.o.-.o.-.o.-. o.-.o.-.o.-.o.-. o.-.oo-.o.-.oo-. o.-.oo-.o-oo--oo
  o-o-o-o-o-o-oo-o oooooooo........`);
const BOSS_SPACEBAR = drums(`
  ........o....... ....o.......o... ........o....... ....o.......o...
  ....o...o.....o. ....x...x..o....`);
const BOSS_RELAY = drums(`
  ..............o. ..............oo ..........o..... ..............o.
  ..........o...o. ..o...o.........`);

// ---------------------------------------------------------------- Score: the loop is broken

// The whole motif at last, ending on C over C major. Then it climbs, one chord per bar:
// C, D, F, G. A last G# in the bass turns back towards the boss.
const BROKEN_CHORDS = [
  { beat: 0, beats: 4, chord: "C4 E4 G4 D5" },
  { beat: 4, beats: 4, chord: "D4 F#4 A4 E5" },
  { beat: 8, beats: 4, chord: "C4 F4 A4 D5" },
  { beat: 12, beats: 3, chord: "D4 G4 B4 E5" },
  { beat: 15, beats: 1, chord: "D4 G#4 B4 E5" },
];

const BROKEN_MELODY = melody(0.5, `
  A4 E5! D5 B4 C5! - - - | D5 A5! G5 E5 F#5! - - -
  | F5 C6! B5 G5 A5! - - - | G5 D6! C6 A5 B5! - - -`);
const BROKEN_BASS = melody(0.5, `
  C2! - C2? C3? C2 - G1 - | D2! - D2? D3? D2 - F#2 -
  | F2! - F2? F3? F2 - C2 - | G1! - G1? G2? G1 - G#1! -`);
const BROKEN_PADS = BROKEN_CHORDS.flatMap(({ beat, beats, chord }) => chord.split(" ").map((note) =>
  ({ beat, beats, note, level: 0.8 })));
const BROKEN_ARPEGGIO = BROKEN_CHORDS.flatMap(({ beat, beats, chord }) => [..."0123123021320123"].slice(0, beats * 4).map((pick, i) =>
  ({ beat: beat + i / 4, beats: 0.25, note: octaves(chord.split(" ")[pick], pick === "3" ? 0 : 1), level: i % 4 ? 0.5 : 0.8 })));
const BROKEN_BELLS = melody(1, ". . G5 E6 | . . A5 F#6 | . . C6 A6 | . . D6 .");
const BROKEN_REWIND = BOSS_REWIND.map((note) => ({ ...note, beat: note.beat - 8 }));
const BROKEN_KICK = drums("x.....o.x....... x.....o.x....... x.....o.x....... x.....o.x.......");
const BROKEN_SPACEBAR = drums("....x.......x... ....x.......x..o ....x.......x... ....x.......x...");
const BROKEN_KEYS = drums("o.o-o.o-o.o-o.o- o.o-o.o-o.o-ooo- o.o-o.o-o.o-o.o- o.o-o.o-o.o-....");

// ---------------------------------------------------------------- Score: the worst case

// The second boss gets stronger with the size of its crowd, n, so its music comes in three
// layers that the game fades in as n grows. The B flat chord is a color no other track has.
const WORST_CHORDS = "Am Am Am Am | F F Dm Dm | Am Am Bb Bb | Dm Dm E7 E7";

// Small n: a heartbeat with room around it.
const WORST_HEARTBEAT = melody(0.25, `
  A1! . . A1? . . . . . . . . . . . . | A1! . . A1? . . . . . . . . E2? . . . | A1! . . A1? . . . . . . . . . . . . | A1! . . A1? . . . . G1? . . . A1? . . .
  | F1! . . F1? . . . . . . . . . . . . | F1! . . F1? . . . . . . . . C2? . . . | D2! . . D2? . . . . . . . . . . . . | D2! . . D2? . . . . A1? . . . D2? . . .
  | A1! . . A1? . . . . . . . . . . . . | A1! . . A1? . . . . . . . . E2? . . . | A#1! . . A#1? . . . . . . . . . . . . | A#1! . . A#1? . . . . F1? . . . A#1? . . .
  | D2! . . D2? . . . . . . . . . . . . | D2! . . D2? . . . . . . . . A1? . . . | E1! . . E1? . . . . . . . . . . . . | E1! . . E1? . . . . B1? . . . E1? . . .`);

// The hero's motif struggles: two notes, then three, then a wrong fourth, and at last all five.
const WORST_MOTIF = melody(0.25, `
  . . . . A4 - - E5! - - - - . . . . | . . . . . . . . . . . . . . . . | . . . . A4 - - E5! - - D5 - - - . . | . . . . . . . . . . . . . . . .
  | . . . . A4 - - E5! - - D5 - C5 - - - | - - . . . . . . . . . . . . . . | . . . . D5 - - A5! - - G5 - E5 - - - | F5 - - - - - . . . . . . . . . .
  | . . . . A4 - - E5! - - D5 - B4 - C5! - | - - - - - - - - . . . . . . . . | . . . . . . . . D5 - - F5 - - - - | A5 - - - - - F5 - - - - - . . . .
  | . . . . D5 - - A5! - - G5 - E5 - F5! - | - - - - - - - - . . . . . . . . | . . . . E5 - - B5! - - - - . . . . | G#5 - - - - - - - . . . . . . . .`);
const WORST_PLUCKS = arpeggio(WORST_CHORDS, [
  "..............0.", "2.....1.....0...", "..............1.", "2.....0.....1...",
  "..............0.", "..2...1.....0...", "..............1.", "......2.....0...",
  "..............0.", "....2.1.....0...", "2...1...........", "............0...",
  "..............0.", "....2.1.....0...", "..............1.", "......2.1...0...",
], 0);
const WORST_CLOCK = drums("....o.......o... ....o.......o.-. ".repeat(8));

// More: the work piles up. Every copy plays the same small pattern, but each one starts
// later than the last. A new copy joins in the second and third four bars.
const WORST_PATTERN = "0..2.1..0..2.3..";
const lateCopy = (steps, up, silentBars) => arpeggio(WORST_CHORDS, Array.from({ length: 16 }, (_, bar) =>
  bar < silentBars ? REST : WORST_PATTERN.slice(-steps) + WORST_PATTERN.slice(0, -steps)), up);

// One press, then two, then three, then four: an inner loop that runs longer each time.
const WORST_KEYS = drums("x...xo..xoo.xooo ".repeat(16));
const WORST_KICK = drums(`
  x.........o..... x.........o..o.. x.........o..... x.....o...o..o..`.repeat(4));
const WORST_SPACEBAR = drums("........x....... ........x......o ........x....... ........x..o.o.o ".repeat(4));
const WORST_RELAY = drums("......o......... ..............o. ......o......... ...o..........oo ".repeat(4));

// Large n: the bars of each phrase hold 1, 4, 9 and 16 notes. That's n times n, the way the
// work of a slow algorithm grows: doubling n means four times as much to do.
const WORST_SQUARES = barsOf(WORST_CHORDS).flatMap((name, bar) => {
  const n = bar % 4 + 1;
  return Array.from({ length: n * n }, (_, i) => ({
    beat: bar * BEATS_PER_BAR + Math.floor((i * 16) / (n * n)) / 4, beats: 0.25,
    note: CHORDS[name].split(" ")[i % 4], level: (i === 0 ? 0.8 : 0.5 + 0.25 * i / (n * n)) + bar * 0.015,
  }));
});

// The crowd fills more of each bar as the loop goes on.
const WORST_CROWD = arpeggio(WORST_CHORDS, [
  "0...2...1...3...", "0...2...1...3...", "0...2...1...3.2.", "0...2.1.3...2.1.",
  "0.2.1.3.0.2.1.3.", "0.2.1.3.0.2.1.3.", "0.2.1.3.0.2.1.32", "0.2.1.3.0.213.21",
  "0.210.210.210.21", "0.210.210.210.21", "0.210.210.210.21", "0.210.2103210321",
  "0123012301230123", "0123012301230123", "0123012301230123", "0123012301230123",
]);
const WORST_GRIND = WORST_HEARTBEAT.filter((note) => note.beat % 4 === 0).flatMap(({ beat, note }) =>
  [..."x.oxo.oxx.oxo.oo"].flatMap((hit, i) => (hit === "." ? [] :
    { beat: beat + i / 4, beats: 0.2, note: octaves(note, 1), level: hit === "x" ? 0.9 : 0.6 })));
const WORST_PRESSING = barsOf(WORST_CHORDS).flatMap((name, bar) => CHORDS[name].split(" ").map((note) =>
  ({ beat: bar * 4, beats: 3.6, note, level: 0.6 + bar * 0.02 })));
const WORST_CLIMB = melody(4, "A4 | - | C5 | - | C5 | - | D5 | - | E5 | - | F5 | - | A5 | - | G#5 | -");
const WORST_BOOM = drums("x............... ................ ".repeat(8));

// ---------------------------------------------------------------- Score: the singular matrix

// The third boss is a matrix that tries to squash the plane onto a line. Its layers fade in
// as the player pulls its two arrows apart, so here more music means the player is winning.

// One dimension: a single line that mostly steps to the next note and back. Everything that
// plays it does so in octaves at exactly the same time, so there is never a chord.
const SINGULAR_LINE = melody(0.5, `
  A1! A1 A1 A1! A1 A1 B1! A1 | A1! A1 A1 A1! A1 A1 G1! A1
  | F1! F1 F1 F1! F1 F1 G1! F1 | F1! F1 F1 F1! F1 F1 E1! F1
  | C2! C2 C2 C2! C2 C2 D2! C2 | C2! C2 C2 C2! C2 C2 B1! C2
  | G1! G1 G1 G1! G1 G1 A1! G1 | G1! G1 G1 G1! G1 G1 F1! G1
  | A1! A1 A1 A1! A1 A1 B1! A1 | A1! A1 A1 A1! A1 A1 G1! A1
  | D2! D2 D2 D2! D2 D2 E2! D2 | D2! D2 D2 D2! D2 D2 C2! D2
  | F1! F1 F1 F1! F1 F1 G1! F1 | F1! F1 F1 F1! F1 F1 E1! F1
  | E1! E1 E1 E1! E1 E1 F1! E1 | E1! E1 E1 E1! E1 F1 G#1! B1`);
const inOctave = (notes, up) => notes.map((one) => ({ ...one, note: octaves(one.note, up) }));

// Two dimensions: a second voice with its own shape and rhythm. Two different notes at
// once make harmony, so this is where the first chords are heard.
const SINGULAR_VOICE = melody(0.5, `
  C4! - E4 - - - D4 - | E4 - G4 - - - D5 - | A4! - - - C5 - D5 - | C5 - A4 - F4 - G4 -
  | E4! - - - G4 - A4 - | G4 - E4 - C5 - D5 - | B4! - - - D5 - E5 - | D5 - B4 - G4 - A4 -
  | C5! - - - A4 - D5 - | E5 - C5 - - - D5 - | A4! - - - F4 - G4 - | A4 - D5 - - - E5 -
  | C5! - A4 - - - D5 - | A4 - C5 - A4 - G4 - | G#4! - - - B4 - D5 - | E5 - B4 - D5 - B4 -`);

// The whole plane: chords spread over two octaves, and the hero's motif high above them.
const SINGULAR_CHORDS = "WideAm WideAm WideF WideF | WideC WideC WideG WideG | WideAm WideAm WideDm WideDm | WideF WideF WideE WideE";
const SINGULAR_MOTIF = melody(0.25, `
  A5 - - E6! - - D6 - B5 - C6! - - - - - | - - - - . . . . G5 - - - A5 - - -
  | A5 - - - - - C6! - - - - - G5 - - - | A5 - - - - - - - . . . . . . . .
  | E5 - - B5! - - A5 - F5 - G5! - - - - - | - - - - . . . . C6 - - - D6 - - -
  | B5 - - D6! - - C6 - A5 - B5! - - - - - | - - - - . . . . D6 - - - B5 - - -
  | A5 - - E6! - - D6 - B5 - C6! - - - - - | - - - - E6! - - - - - D6 - C6 - - -
  | D5 - - A5! - - G5 - E5 - F5! - - - - - | - - - - . . . . A5 - - - D6 - - -
  | C6! - - - - - A5 - - - G5 - - - - - | A5 - - C6 - - E6! - - - - - - - . .
  | D6! - - - B5 - - - G#5 - - - - - . . | . . . . B5 - - - D6! - - - B5 - - -`);
const SINGULAR_ARPEGGIO = arpeggio(SINGULAR_CHORDS, Array.from({ length: 16 }, (_, bar) =>
  (bar % 2 ? "1.231.231.231.32" : "0.123.123.123.12")), 0);
const SINGULAR_KICK = drums(`
  x.....x.x..o.... x.....x.x.....o. x.....x.x..o.... x.....x.x..o..o.
  x.....x.x..o.... x.....x.x.....o. x.....x.x..o.... x.....x.x.o.....`.repeat(2));
const SINGULAR_SPACEBAR = drums(`
  ....x.......x... ....x.......x..o ....x.......x... ....x..o....x...
  ....x.......x... ....x.......x..o ....x.......x... ....x.......x.oo`.repeat(2));
const SINGULAR_KEYS = drums("o.xoo.xoo.xoo.xo ".repeat(7) + "o.xoo.xoo.xo.... " + "o.xoo.xoo.xoo.xo ".repeat(7) + "o.xoo.xoo.......");

// ---------------------------------------------------------------- Score: divergence

// The fourth boss is a sum that won't settle until the player catches all of its terms. Only
// the first layer ever plays A, the home note. The other two climb and circle without it, so
// when they fade out the music comes home.
const DIVERGENCE_CHORDS = "Am Am F F | Dm Dm Am Am | F F Am7 Am7 | Dm GoverA Am Am";

// Converged: the bass never leaves A, and the hero's motif gets two extra notes, B and A,
// that bring it to rest.
const DIVERGENCE_BASS = melody(0.5, Array(8).fill("A1! - - A1? - - A1 - | A1! - - A1 - - A1? -").join("|"));
const DIVERGENCE_MOTIF = melody(0.25, `
  A4 - - E5! - - D5 - B4 - C5! - - - - - | - - - - B4 - - - A4! - - - - - - -
  | . . . . . . . . C5 - - - D5 - - - | C5 - - - - - - - A4 - - - - - - -
  | D5 - - A5! - - G5 - E5 - F5! - - - - - | - - - - D5 - - - - - - - - - - -
  | C5 - - - - - B4 - - - A4! - - - - - | - - - - - - - - . . . . . . . .
  | C5 - - - F5! - - - - - D5 - C5 - - - | D5 - - - C5 - - - A4! - - - - - - -
  | E5! - - - - - G5 - - - E5 - - - - - | D5 - - - C5 - - - A4! - - - - - - -
  | D5 - - - F5! - - - - - G5 - D5 - - - | B4 - - - D5 - - - B4 - - - - - - -
  | C5! - - - B4 - - - A4! - - - - - - - | - - - - - - - - . . . . . . . .`);
const DIVERGENCE_PIANO = arpeggio(DIVERGENCE_CHORDS, Array(16).fill("0...1...2...1..."), 0);
const DIVERGENCE_KICK = drums("x.......x....... ".repeat(16));
const DIVERGENCE_CLOCK = drums("....o.......o... ....o.......o.-. ".repeat(8));

// Diverging: partial sums. One term, then two, then three, then four, starting over each
// time and climbing further, but never landing on A.
const PARTIAL_SUMS = "0.01.012.0123...";
const DIVERGENCE_CLIMBS = [
  "C5 D5 E5 G5", "C5 D5 F5 G5", "D5 F5 G5 C6", "D5 E5 G5 C6",
  "F5 G5 C6 D6", "E5 G5 C6 D6", "D5 G5 D6 G6", "G5 C6 D6 E6",
];
const partialSums = (climbs, step) => climbs.flatMap((climb, n) => [...PARTIAL_SUMS].flatMap((pick, i) => {
  if (pick === ".") return [];
  const silence = PARTIAL_SUMS.slice(i + 1).match(/^\.*/)[0].length; // the last term of a sum rings on
  return { beat: (n * PARTIAL_SUMS.length + i) * step, beats: (1 + silence) * step, note: climb.split(" ")[pick], level: 0.65 + 0.1 * pick };
}));
const DIVERGENCE_SUMS = partialSums(DIVERGENCE_CLIMBS, 0.5);
const DIVERGENCE_FAST_SUMS = inOctave(partialSums(DIVERGENCE_CLIMBS.flatMap((climb) => [climb, climb]), 0.25), -1);

// Running away: a staircase that seems to rise forever. Every step sounds in several octaves
// at once, loudest in the middle. As one octave fades out at the top, another fades in below.
const STAIRS = { Am: "C4 D4 E4 G4", Am7: "C4 D4 E4 G4", F: "C4 D4 F4 G4", Dm: "C4 D4 F4 G4", GoverA: "B3 D4 E4 G4" };
const endlessClimb = (every) => barsOf(DIVERGENCE_CHORDS).flatMap((name, bar) =>
  Array.from({ length: BEATS_PER_BAR / every }, (_, i) => [-1, 0, 1, 2].map((up) => {
    const note = octaves(STAIRS[name].split(" ")[i % 4], up);
    const fromMiddle = (pianoKey(note) - 68) / 14;
    return { beat: bar * BEATS_PER_BAR + i * every, beats: every, note, level: Math.exp(-2 * fromMiddle ** 2) };
  })).flat()).filter((one) => one.level > 0.02);
const DIVERGENCE_DRIVE = barsOf(DIVERGENCE_CHORDS).flatMap((name, bar) => STAIRS[name].split(" ").flatMap((note, beat) =>
  [0, 0.5, 0.75].map((later) => ({ beat: bar * BEATS_PER_BAR + beat + later, beats: 0.25, note: octaves(note, -1), level: later ? 0.65 : 0.9 }))));
const DIVERGENCE_WILD_KICK = drums("x...x...x...x... x...x...x...x.o. x...x...x...x... x...x...x..ox.o. ".repeat(4));
const DIVERGENCE_SPACEBAR = drums("....x.......x... ....x.......x..o ....x.......x... ....x..o....x.oo ".repeat(4));
const DIVERGENCE_KEYS = drums("-oox-oox-oox-oox ".repeat(16));

// ---------------------------------------------------------------- Score: the other directions

// Menu: a soft piano in a large, empty room.
const MENU_ALT_CHORDS = "Fmaj9 Fmaj9 Am7 Am7 | Cmaj9 Cmaj9 G6 G6 | Dm11 Dm11 Am7 Am7 | Fmaj9 Fmaj9 Esus Em7";
const MENU_ALT_BASS = melody(1, `
  F2 - - - | - - - - | A2 - - - | - - G2 - | C2 - - - | - - - - | G2 - - - | - - F2 -
  | D2 - - - | - - - - | A2 - - - | - - G2 - | F2 - - - | - - - - | E2 - - - | - - - -`);
const MENU_ALT_MELODY = melody(0.5, `
  . . . . . . . . | C5 - - E5 - - - - | A4 - E5! - D5 - B4 - | C5! - - - - - - -
  | . . . . . . . . | G4 - - B4 - - - - | G4 - D5! - C5 - A4 - | B4! - - - - - - -
  | . . . . A4 - C5 - | F5! - - - E5 - - - | . . . . E5 - D5 - | B4 - C5! - - - - -
  | . . . . . . . . | E5 - - G5! - - - - | A5 - - - E5 - - - | D5 - B4 - - - - -`);
const MENU_ALT_CHORD_NOTES = arpeggio(MENU_ALT_CHORDS, [
  "0.1.2.3.........", REST, "0.1.2.3.........", "........1...2...", "0.1.2.3.........", REST, "0.1.2.3.........", "........1...2...",
  "0.1.2.3.........", REST, "0.1.2.3.........", "........2...1...", "0.1.2.3.........", "............2...", "0.1.2.3.........", "0...1...........",
], 0);
const MENU_ALT_THUMB = melody(0.5, `
  . . . . . E5? . . | . . . . . . G5? . | . . . . . . . . | . . . . . B5? . G5?
  | . . . . . D5? . . | . . . . . . E5? . | . . . . . . . . | . . . . . D5? . E5?
  | . . . . . . . . | . . . . . . A5? . | . . . . . . . . | . . . . . G5? . E5?
  | . . . . . E5? . . | . . . . . . . C6? | . . . . . . . . | . . . . . . G5? .`);

// Stage: a clockwork. Three gears turn at different speeds and are lined up again every four bars.
// This is what the % operator does in code: a gear sounds when step % every is 0.
const CLOCKWORK_CHORDS = "Am7 Am7 Am7 Am7 | Fmaj9 Fmaj9 Dm11 Dm11 | Cmaj9 Cmaj9 G6 G6 | D9 D9 Fmaj9 Em7";
function gear(every, picks, up) {
  const stepsPerTurn = 64;
  return barsOf(CLOCKWORK_CHORDS).flatMap((name, bar) => Array.from({ length: 16 }, (_, i) => {
    const step = (bar * 16 + i) % stepsPerTurn;
    if (step % every !== 0) return [];
    const pick = picks[(step / every) % picks.length];
    const note = octaves(CHORDS[name].split(" ")[pick], up);
    return { beat: bar * 4 + i / 4, beats: 0.25, note, level: step === 0 ? 1 : i % 4 === 0 ? 0.8 : 0.6 };
  }).flat());
}
const CLOCKWORK_BASS = melody(0.25, `
  A1! . . A1? . . A1 . . . . . E2? . . . | A1! . . A1? . . A1 . . . . . G1? . . . | A1! . . A1? . . A1 . . . . . E2? . . . | A1! . . A1? . . A1 . . . G1 . . . E1 .
  | F1! . . F1? . . F1 . . . . . C2? . . . | F1! . . F1? . . F1 . . . . . E2? . . . | D2! . . D2? . . D2 . . . . . A1? . . . | D2! . . D2? . . D2 . . . A1 . . . B1? .
  | C2! . . C2? . . C2 . . . . . G1? . . . | C2! . . C2? . . C2 . . . . . B1? . . . | G1! . . G1? . . G1 . . . . . D2? . . . | G1! . . G1? . . G1 . . . D2 . . . G1? .
  | F#1! . . F#1? . . F#1 . . . . . A1? . . . | F#1! . . F#1? . . F#1 . . . . . A1? . . . | F1! . . F1? . . F1 . . . . . C2? . . . | E1! . . E1? . . E1 . . . B1 . . . G1? .`);
const CLOCKWORK_MELODY = melody(0.25, `
  . . . . . . . . . . . . . . . . | . . . . . . . . . . . . . . . . | A4 . . E5! . . D5 . B4 . C5! . . . . . | . . . . . . . . . . . . . . . .
  | . . . . . . . . . . . . . . . . | . . . . . . . . . . . . . . . . | D5 . . A5! . . G5 . E5 . F5! . . . . . | . . . . . . . . . . . . . . . .
  | . . . . . . . . . . . . . . . . | . . . . . . . . G5 . . E5 . . . . | . . . . . . . . . . . . . . . . | . . . . . . . . E5 . . D5 . . . .
  | D5 . . A5! . . G5 . E5 . F#5! . . . . . | . . . . . . . . . . . . . . . . | C5 . . . . . E5 . . . G5! . . . . . | B4 . . . . . . . . . . . . . . .`);
const CLOCKWORK_KICK = drums("x.....x.....o... x.....x......... ".repeat(8));
const CLOCKWORK_RELAY = drums("....x..o....x... ....x..o....x.oo ".repeat(7) + "....x..o....x... ....x..o.o.oxoo.");
const CLOCKWORK_KEYS = drums("o-.o-.o-.o-.o-.- ".repeat(15) + "o-.o-.o-........");
const CLOCKWORK_TICKS = drums("o...o...o...o... ".repeat(16));

// ---------------------------------------------------------------- The tracks
// Each part: which instrument plays which notes, how loud, how much of it goes to the
// echoes and the room, and how far it dips on each kick.

const TRACKS = {
  menu: {
    beats: 64,
    parts: [
      { name: "pad", play: synth, sound: PAD, notes: pads(MENU_CHORDS), level: 0.095, room: 0.5, cutBelow: 260 },
      { name: "bass", play: synth, sound: { ...BASS, attack: 0.05, release: 0.25 }, notes: MENU_BASS, level: 0.24 },
      { name: "melody", play: bell, sound: GLASS, notes: MENU_MELODY, level: 0.13, room: 0.5, echo: 0.35 },
      { name: "plucks", play: synth, sound: PLUCK, notes: MENU_ARPEGGIO, level: 0.15, room: 0.35, echo: 0.25 },
      { name: "keys", play: strike, sound: KEY_DOWN, notes: drums("........o.....-. ............-.o. ".repeat(8)), level: 0.14, room: 0.3 },
      { name: "clock", play: strike, sound: CLOCK, notes: drums("....o.......o... ".repeat(16)), level: 0.07, room: 0.4 },
    ],
  },
  stage_base: {
    beats: 128,
    parts: [
      { name: "pad", play: synth, sound: PAD, notes: pads(STAGE_CHORDS), level: 0.095, room: 0.4, cutBelow: 260 },
      { name: "bass", play: synth, sound: BASS, notes: STAGE_BASS, level: 0.25 },
      { name: "plucks", play: synth, sound: PLUCK, notes: STAGE_PLUCKS, level: 0.27, room: 0.3, echo: 0.35 },
      { name: "bells", play: bell, sound: GLASS, notes: STAGE_BELLS, level: 0.1, room: 0.7, echo: 0.4 },
      { name: "counter", play: synth, sound: { ...SINGING, attack: 0.5, release: 0.5 }, notes: STAGE_COUNTER, level: 0.12, room: 0.6 },
    ],
  },
  stage_beat: {
    beats: 64,
    kicks: STAGE_KICK,
    parts: [
      { name: "kick", play: strike, sound: KICK, notes: STAGE_KICK, level: 0.27 },
      { name: "spacebar", play: strike, sound: SPACEBAR, notes: STAGE_SPACEBAR, level: 0.24, room: 0.25 },
      { name: "keys", play: strike, sound: KEY_DOWN, notes: STAGE_KEYS, level: 0.26, room: 0.12 },
      { name: "clock", play: strike, sound: CLOCK, notes: STAGE_CLOCK, level: 0.11, room: 0.15 },
      { name: "relay", play: strike, sound: RELAY, notes: STAGE_RELAY, level: 0.18, room: 0.3, echo: 0.3 },
      { name: "pulse", play: synth, sound: PULSE, notes: STAGE_PULSE, level: 0.22, echo: 0.15, dip: 0.5 },
    ],
  },
  stage_lead: {
    beats: 128,
    kicks: [...STAGE_KICK, ...STAGE_KICK.map((kick) => ({ ...kick, beat: kick.beat + 64 }))],
    parts: [
      { name: "melody", play: bell, sound: WARM_BELL, notes: STAGE_MELODY, level: 0.1, room: 0.4, echo: 0.3 },
      { name: "body", play: synth, sound: SINGING, notes: STAGE_MELODY, level: 0.07, room: 0.4, echo: 0.2 },
      { name: "arpeggio", play: bell, sound: TICKING_GLASS, notes: STAGE_ARPEGGIO, level: 0.07, room: 0.3, echo: 0.3, dip: 0.4 },
    ],
  },
  boss: {
    beats: 24,
    kicks: BOSS_KICK,
    parts: [
      { name: "bass", play: synth, sound: DRIVEN_BASS, notes: BOSS_BASS, level: 0.26, dip: 0.4 },
      { name: "pad", play: synth, sound: TENSE_PAD, notes: BOSS_PADS, level: 0.15, room: 0.3, dip: 0.5, cutBelow: 200 },
      { name: "trap", play: synth, sound: TRAP, notes: BOSS_TRAP, level: 0.27, room: 0.2, echo: 0.12, dip: 0.25 },
      { name: "exit", play: bell, sound: WARM_BELL, notes: BOSS_EXIT, level: 0.11, room: 0.5, echo: 0.3 },
      { name: "leaning", play: bell, sound: WARM_BELL, notes: BOSS_LEANING, level: 0.12, room: 0.4 },
      { name: "rewind", play: synth, sound: PLUCK, notes: BOSS_REWIND, level: 0.26, room: 0.3 },
      { name: "kick", play: strike, sound: KICK, notes: BOSS_KICK, level: 0.23 },
      { name: "boom", play: strike, sound: BOOM, notes: BOSS_ACTIONS.map(({ beat }) => ({ beat, beats: 1, level: 1 })), level: 0.24, room: 0.2 },
      { name: "clang", play: bell, sound: CLANG, notes: BOSS_ACTIONS.map((step) => ({ beat: step.beat, beats: 1, note: octaves(step.bass, 2), level: 1 })), level: 0.15, room: 0.4 },
      { name: "dash", play: whoosh, sound: DASH, notes: BOSS_ACTIONS.filter((step) => step.action === "dash").map(({ beat }) => ({ beat, beats: 1.2, level: 1 })), level: 0.17, room: 0.2 },
      { name: "riser", play: whoosh, sound: RISER, notes: [{ beat: 19, beats: 4, level: 1 }], level: 0.13, room: 0.3 },
      { name: "keys", play: strike, sound: KEY_DOWN, notes: BOSS_KEYS, level: 0.26, room: 0.1 },
      { name: "spacebar", play: strike, sound: SPACEBAR, notes: BOSS_SPACEBAR, level: 0.26, room: 0.2 },
      { name: "relay", play: strike, sound: RELAY, notes: BOSS_RELAY, level: 0.2, room: 0.3 },
    ],
  },
  boss_broken: {
    beats: 16,
    kicks: BROKEN_KICK,
    parts: [
      { name: "bass", play: synth, sound: BASS, notes: BROKEN_BASS, level: 0.3, dip: 0.35 },
      { name: "pad", play: synth, sound: { ...PAD, attack: 0.15, cutoff: 700, swell: 900 }, notes: BROKEN_PADS, level: 0.17, room: 0.5, dip: 0.35, cutBelow: 200 },
      { name: "melody", play: bell, sound: WARM_BELL, notes: BROKEN_MELODY, level: 0.14, room: 0.4, echo: 0.25 },
      { name: "body", play: synth, sound: SINGING, notes: BROKEN_MELODY, level: 0.12, room: 0.3, echo: 0.2 },
      { name: "arpeggio", play: synth, sound: PLUCK, notes: BROKEN_ARPEGGIO, level: 0.14, room: 0.3, echo: 0.15, dip: 0.3 },
      { name: "bells", play: bell, sound: GLASS, notes: BROKEN_BELLS, level: 0.06, room: 0.6, echo: 0.3 },
      { name: "rewind", play: synth, sound: PLUCK, notes: BROKEN_REWIND, level: 0.26, room: 0.3 },
      { name: "boom", play: strike, sound: BOOM, notes: [{ beat: 0, beats: 1, level: 1 }], level: 0.24, room: 0.3 },
      { name: "kick", play: strike, sound: KICK, notes: BROKEN_KICK, level: 0.25 },
      { name: "spacebar", play: strike, sound: SPACEBAR, notes: BROKEN_SPACEBAR, level: 0.2, room: 0.3 },
      { name: "keys", play: strike, sound: KEY_DOWN, notes: BROKEN_KEYS, level: 0.22, room: 0.1 },
    ],
  },
  worst_case_base: {
    beats: 64,
    parts: [
      { name: "heartbeat", play: synth, sound: { ...BASS, decay: 0.3, sustain: 0.3 }, notes: WORST_HEARTBEAT, level: 0.28, room: 0.1 },
      { name: "motif", play: bell, sound: WARM_BELL, notes: WORST_MOTIF, level: 0.125, room: 0.5, echo: 0.35 },
      { name: "body", play: synth, sound: SINGING, notes: WORST_MOTIF, level: 0.07, room: 0.4, echo: 0.2 },
      { name: "plucks", play: synth, sound: PLUCK, notes: WORST_PLUCKS, level: 0.24, room: 0.4, echo: 0.35 },
      { name: "pad", play: synth, sound: PAD, notes: pads(WORST_CHORDS), level: 0.05, room: 0.6, cutBelow: 260 },
      { name: "clock", play: strike, sound: CLOCK, notes: WORST_CLOCK, level: 0.12, room: 0.4 },
    ],
  },
  worst_case_more: {
    beats: 64,
    kicks: WORST_KICK,
    parts: [
      { name: "first copy", play: synth, sound: PLUCK, notes: lateCopy(0, 0, 0), level: 0.24, room: 0.15, dip: 0.3 },
      { name: "second copy", play: string, sound: MUTED_STRING, notes: lateCopy(3, 1, 0), level: 0.22, room: 0.2, dip: 0.3 },
      { name: "third copy", play: synth, sound: PLUCK, notes: lateCopy(6, 1, 4), level: 0.19, room: 0.2, dip: 0.3 },
      { name: "fourth copy", play: string, sound: MUTED_STRING, notes: lateCopy(9, 0, 8), level: 0.2, room: 0.2, dip: 0.3 },
      { name: "kick", play: strike, sound: KICK, notes: WORST_KICK, level: 0.15 },
      { name: "spacebar", play: strike, sound: SPACEBAR, notes: WORST_SPACEBAR, level: 0.2, room: 0.25 },
      { name: "keys", play: strike, sound: KEY_DOWN, notes: WORST_KEYS, level: 0.18, room: 0.12 },
      { name: "relay", play: strike, sound: RELAY, notes: WORST_RELAY, level: 0.18, room: 0.3 },
    ],
  },
  worst_case_most: {
    beats: 64,
    kicks: WORST_KICK,
    parts: [
      { name: "grind", play: synth, sound: DRIVEN_BASS, notes: WORST_GRIND, level: 0.33, dip: 0.4 },
      { name: "squares", play: synth, sound: TRAP, notes: WORST_SQUARES, level: 0.25, room: 0.2, dip: 0.2 },
      { name: "toms", play: strike, sound: TOM, notes: WORST_SQUARES, level: 0.11, room: 0.15 },
      { name: "crowd", play: synth, sound: PULSE, notes: WORST_CROWD, level: 0.36, room: 0.2, dip: 0.3 },
      { name: "pressing", play: synth, sound: { ...TENSE_PAD, attack: 0.25 }, notes: WORST_PRESSING, level: 0.15, room: 0.25, dip: 0.5, cutBelow: 220 },
      { name: "climb", play: synth, sound: { ...SINGING, attack: 0.4, release: 0.4 }, notes: WORST_CLIMB, level: 0.12, room: 0.5, dip: 0.3 },
      { name: "boom", play: strike, sound: BOOM, notes: WORST_BOOM, level: 0.13, room: 0.2 },
    ],
  },
  singular_line: {
    beats: 64,
    parts: [
      { name: "low", play: synth, sound: { ...DRIVEN_BASS, sweep: 700 }, notes: SINGULAR_LINE, level: 0.54, exact: true },
      { name: "middle", play: string, sound: { ...MUTED_STRING, pick: 0.07 }, notes: inOctave(SINGULAR_LINE, 1), level: 0.26, exact: true },
      { name: "high", play: synth, sound: PULSE, notes: inOctave(SINGULAR_LINE, 2), level: 0.24, exact: true },
      { name: "contact", play: strike, sound: KEY_DOWN, notes: SINGULAR_LINE, level: 0.07, exact: true },
    ],
  },
  singular_plane: {
    beats: 64,
    parts: [
      { name: "voice", play: synth, sound: { ...SINGING, attack: 0.02, cutoff: 1100, sweep: 900 }, notes: SINGULAR_VOICE, level: 0.22, room: 0.45, echo: 0.25 },
      { name: "string", play: string, sound: OPEN_STRING, notes: SINGULAR_VOICE, level: 0.17, room: 0.4, echo: 0.3 },
      { name: "shine", play: bell, sound: GLASS, notes: inOctave(SINGULAR_VOICE, 1), level: 0.05, room: 0.6, echo: 0.3 },
    ],
  },
  singular_open: {
    beats: 64,
    kicks: SINGULAR_KICK,
    parts: [
      { name: "motif", play: bell, sound: WARM_BELL, notes: SINGULAR_MOTIF, level: 0.115, room: 0.45, echo: 0.3 },
      { name: "body", play: synth, sound: SINGING, notes: SINGULAR_MOTIF, level: 0.1, room: 0.4, echo: 0.2 },
      { name: "chords", play: synth, sound: { ...PAD, attack: 0.1, cutoff: 900, swell: 900 }, notes: pads(SINGULAR_CHORDS), level: 0.12, room: 0.5, dip: 0.45, cutBelow: 260 },
      { name: "arpeggio", play: synth, sound: PLUCK, notes: SINGULAR_ARPEGGIO, level: 0.12, room: 0.25, echo: 0.2, dip: 0.3 },
      { name: "kick", play: strike, sound: KICK, notes: SINGULAR_KICK, level: 0.19 },
      { name: "spacebar", play: strike, sound: SPACEBAR, notes: SINGULAR_SPACEBAR, level: 0.2, room: 0.25 },
      { name: "keys", play: strike, sound: KEY_DOWN, notes: SINGULAR_KEYS, level: 0.13, room: 0.1 },
    ],
  },
  divergence_rest: {
    beats: 64,
    parts: [
      { name: "bass", play: synth, sound: { ...BASS, attack: 0.03, release: 0.2 }, notes: DIVERGENCE_BASS, level: 0.3 },
      { name: "motif", play: felt, sound: FELT, notes: DIVERGENCE_MOTIF, level: 0.085, room: 0.5, echo: 0.1 },
      { name: "piano", play: felt, sound: { ...FELT, ring: 0.7 }, notes: DIVERGENCE_PIANO, level: 0.065, room: 0.5 },
      { name: "pad", play: synth, sound: PAD, notes: pads(DIVERGENCE_CHORDS), level: 0.07, room: 0.6, cutBelow: 260 },
      { name: "kick", play: strike, sound: KICK, notes: DIVERGENCE_KICK, level: 0.16 },
      { name: "clock", play: strike, sound: CLOCK, notes: DIVERGENCE_CLOCK, level: 0.12, room: 0.4 },
    ],
  },
  divergence_grow: {
    beats: 64,
    parts: [
      { name: "sums", play: synth, sound: { ...SINGING, attack: 0.01, cutoff: 1100, sweep: 900 }, notes: DIVERGENCE_SUMS, level: 0.2, room: 0.35, echo: 0.3 },
      { name: "glass", play: bell, sound: GLASS, notes: DIVERGENCE_SUMS, level: 0.09, room: 0.4, echo: 0.3 },
      { name: "fast sums", play: synth, sound: PLUCK, notes: DIVERGENCE_FAST_SUMS, level: 0.27, room: 0.2, echo: 0.1 },
      { name: "keys", play: strike, sound: KEY_DOWN, notes: DIVERGENCE_FAST_SUMS, level: 0.2, room: 0.15 },
    ],
  },
  divergence_wild: {
    beats: 64,
    kicks: DIVERGENCE_WILD_KICK,
    parts: [
      { name: "slow climb", play: synth, sound: { ...SINGING, attack: 0.15, release: 0.3, cutoff: 1300 }, notes: endlessClimb(1), level: 0.21, room: 0.4, dip: 0.4 },
      { name: "fast climb", play: synth, sound: PLUCK, notes: endlessClimb(0.25), level: 0.2, room: 0.2, echo: 0.15, dip: 0.3 },
      { name: "drive", play: synth, sound: DRIVEN_BASS, notes: DIVERGENCE_DRIVE, level: 0.28, dip: 0.4 },
      { name: "kick", play: strike, sound: KICK, notes: DIVERGENCE_WILD_KICK, level: 0.19 },
      { name: "spacebar", play: strike, sound: SPACEBAR, notes: DIVERGENCE_SPACEBAR, level: 0.25, room: 0.25 },
      { name: "keys", play: strike, sound: KEY_DOWN, notes: DIVERGENCE_KEYS, level: 0.2, room: 0.1 },
      { name: "rush", play: whoosh, sound: RISER, notes: Array.from({ length: 8 }, (_, i) => ({ beat: i * 8, beats: 8, level: 1 })), level: 0.08, room: 0.3 },
    ],
  },
  stage_alt: {
    beats: 64,
    kicks: CLOCKWORK_KICK,
    parts: [
      { name: "gear of 3", play: string, sound: MUTED_STRING, notes: gear(3, [0, 2, 1, 3], 0), level: 0.31, room: 0.15 },
      { name: "gear of 5", play: string, sound: MUTED_STRING, notes: gear(5, [3, 1, 2], 1), level: 0.25, room: 0.2 },
      { name: "gear of 7", play: string, sound: OPEN_STRING, notes: gear(7, [1, 3, 0], 0), level: 0.15, room: 0.3 },
      { name: "melody", play: string, sound: OPEN_STRING, notes: CLOCKWORK_MELODY, level: 0.3, room: 0.35, echo: 0.35 },
      { name: "bass", play: synth, sound: { ...DRIVEN_BASS, sweep: 400 }, notes: CLOCKWORK_BASS, level: 0.24, dip: 0.3 },
      { name: "hum", play: synth, sound: { ...PAD, cutoff: 260, swell: 160 }, notes: pads(CLOCKWORK_CHORDS), level: 0.1, room: 0.3, dip: 0.4, cutBelow: 200 },
      { name: "kick", play: strike, sound: KICK, notes: CLOCKWORK_KICK, level: 0.19 },
      { name: "relay", play: strike, sound: RELAY, notes: CLOCKWORK_RELAY, level: 0.19, room: 0.15 },
      { name: "keys", play: strike, sound: KEY_UP, notes: CLOCKWORK_KEYS, level: 0.16, room: 0.1 },
      { name: "ticks", play: strike, sound: CLOCK, notes: CLOCKWORK_TICKS, level: 0.07, room: 0.1 },
    ],
  },
  menu_alt: {
    beats: 64,
    parts: [
      { name: "piano", play: felt, sound: FELT, notes: MENU_ALT_MELODY, level: 0.15, room: 0.6, echo: 0.1 },
      { name: "chords", play: felt, sound: FELT, notes: MENU_ALT_CHORD_NOTES, level: 0.09, room: 0.5 },
      { name: "low", play: felt, sound: { dark: 0.4, ring: 2.2 }, notes: MENU_ALT_BASS, level: 0.17, room: 0.2 },
      { name: "thumb", play: felt, sound: THUMB, notes: MENU_ALT_THUMB, level: 0.12, room: 0.6, echo: 0.6 },
      { name: "air", play: synth, sound: { ...PAD, attack: 1.4, release: 1.1, cutoff: 350 }, notes: pads(MENU_ALT_CHORDS), level: 0.08, room: 0.8, cutBelow: 200 },
    ],
  },
};

// ---------------------------------------------------------------- Rendering

// Plays one part. Tiny differences in timing and strength keep it from sounding like a machine.
function renderPart(part, beats, seed) {
  const samples = new Float64Array(samplesIn(beats));
  const chance = random(seed);
  const lateness = part.exact ? 0 : part.play === strike ? 0.003 : 0.007;
  for (const { beat, beats: length, note, level } of part.notes) {
    const start = samplesIn(beat) + Math.round((chance() - 0.3) * lateness * RATE);
    part.play(samples, start, length * BEAT, note, level * (0.88 + 0.24 * chance()), part.sound, chance);
  }
  return part.cutBelow ? aroundLoop(samples, lowCut(part.cutBelow)) : samples;
}

function renderTrack({ beats, parts, kicks = [] }) {
  const mixed = new Float64Array(samplesIn(beats));
  const toEcho = new Float64Array(mixed.length);
  const toRoom = new Float64Array(mixed.length);
  parts.forEach((part, n) => {
    let samples = renderPart(part, beats, n * 101 + beats);
    if (part.dip) samples = duck(samples, kicks, part.dip);
    for (let i = 0; i < mixed.length; i++) {
      const sample = samples[i] * part.level;
      mixed[i] += sample;
      toEcho[i] += sample * (part.echo ?? 0);
      toRoom[i] += sample * (part.room ?? 0);
    }
  });
  const echoes = aroundLoop(toEcho, delay());
  const room = aroundLoop(toRoom.map((sample, i) => sample + 0.4 * echoes[i]), reverb());
  return aroundLoop(mixed.map((sample, i) => sample + echoes[i] + room[i]), lowCut(28));
}

const loudness = (samples) => 10 * Math.log10(samples.reduce((sum, x) => sum + x * x, 0) / samples.length);

// Turns tracks up or down together, so that played at once they reach a loudness in decibels.
function setLoudness(tracks, target) {
  const length = Math.max(...tracks.map((track) => track.length));
  const together = Float64Array.from({ length }, (_, i) =>
    tracks.reduce((sum, track) => sum + track[i % track.length], 0));
  const gain = 10 ** ((target - loudness(together)) / 20);
  return tracks.map((track) => track.map((sample) => sample * gain));
}

// Rounds off the rare peaks above 0.6 so that nothing passes 0.88, which is about -1 dB.
function softenPeaks(samples) {
  return samples.map((sample) => {
    const over = Math.abs(sample) - 0.6;
    return over > 0 ? Math.sign(sample) * (0.6 + 0.28 * Math.tanh(over / 0.28)) : sample;
  });
}

// The boss starts over right after boss_broken, so boss_broken ends by blending into the
// boss's own ending. Its first moments are nudged to follow on from there too.
function joinToBoss(broken, boss) {
  const blend = samplesIn(0.25), nudge = 320;
  const step = boss.at(-1) - broken[0];
  return broken.map((sample, i) => {
    const left = broken.length - 1 - i;
    if (left < blend) {
      const amount = smooth(1 - left / blend);
      return sample * (1 - amount) + boss.at(-1 - left) * amount;
    }
    return sample + step * (1 - smooth(i / nudge));
  });
}

const SETS = [
  { names: ["menu"], loudness: -22 },
  { names: ["stage_base", "stage_beat", "stage_lead"], loudness: -20 },
  { names: ["boss"], loudness: -18 },
  { names: ["boss_broken"], loudness: -18 },
  { names: ["worst_case_base", "worst_case_more", "worst_case_most"], loudness: -18 },
  { names: ["singular_line", "singular_plane", "singular_open"], loudness: -18 },
  { names: ["divergence_rest", "divergence_grow", "divergence_wild"], loudness: -18 },
  { names: ["stage_alt"], loudness: -20 },
  { names: ["menu_alt"], loudness: -22 },
];

const ABOUT = {
  menu: "Calm and curious. Glass bells play the hero's five-note motif over slow pads. Listen for the odd key press, as if someone is typing nearby.",
  stage_base: "The first layer of the stage: warm bass, soft pads and sparse plucks. It has four parts, with a brighter middle and a bass line that steps down at the end.",
  stage_beat: "The second layer, added as the stage heats up: a soft kick, space bar thumps, key switches, relays and a low pulse.",
  stage_lead: "The third layer: quick glassy arpeggios and a melody that answers the plucks of the first layer. It rests often, to leave room for thinking.",
  boss: "Obsessive and climbing. The hero's motif is stuck on its first four notes and pushed higher at every attack. Warm bells enter when the exit opens, and just before the end it's wound back to the start.",
  boss_broken: "Release. The motif finally reaches its fifth note, then climbs through new chords for the 8 seconds that the boss is stunned.",
  worst_case_base: "The second boss with a small crowd: a heartbeat, a few plucks and a lot of space. The hero's motif struggles back, from two notes to all five.",
  worst_case_more: "Added as the crowd grows. The work piles up: copies of one small pattern each start later than the last, over key presses that count one, two, three, four.",
  worst_case_most: "Added when the crowd is large. Heavy and crowded: the bars of each phrase hold 1, 4, 9 and then 16 hits, the way the work of a slow algorithm grows.",
  singular_line: "The third boss with its arrows lined up: one dry line in unison and octaves, with no harmony at all. Flat and relentless.",
  singular_plane: "Added when the arrows come apart. A second voice moves on its own path above the line, and the first harmony appears.",
  singular_open: "Added when the arrows are wide apart: spread chords, driving percussion and the hero's motif high in the open. Time to attack.",
  divergence_rest: "The fourth boss once its sum has converged: a soft piano over a bass that never leaves A. The hero's motif finds two more notes and comes to rest.",
  divergence_grow: "Added as terms escape. Phrases climb one note, then two, then three, then four, and never land on the home note.",
  divergence_wild: "Added when the sum runs away: driving drums under a staircase of notes that seems to rise forever and never arrives.",
  stage_alt: "A more mechanical stage: muted strings turn like gears that click every 3, 5 and 7 steps, and line up again every four bars. Drier and more rhythmic than the layered version.",
  menu_alt: "A quieter menu: a soft piano in a large, empty room, playing the same motif slowly with no beat at all.",
};

const finished = {};
for (const { names, loudness: target } of SETS) {
  const tracks = setLoudness(names.map((name) => renderTrack(TRACKS[name])), target);
  names.forEach((name, n) => { finished[name] = softenPeaks(tracks[n]); });
}
finished.boss_broken = joinToBoss(finished.boss_broken, finished.boss);

mkdirSync(FOLDER, { recursive: true });
const list = Object.entries(finished).map(([name, samples]) => {
  saveWav(new URL(`${name}.wav`, FOLDER), samples);
  const { seconds, peakDb } = measure(samples);
  const rmsDb = +loudness(samples).toFixed(1);
  console.log(`${name}: ${seconds} s, loudness ${rmsDb} dB, peak ${peakDb} dB`);
  return { name, about: ABOUT[name], seconds, rmsDb, ...(name.endsWith("_alt") && { alternative: true }) };
});
writeFileSync(new URL("music.json", FOLDER), JSON.stringify(list, null, 2) + "\n");
