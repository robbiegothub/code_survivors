// Makes every sound effect of the game: node tools/sounds/effects.mjs
//
// Each sound is a stack of layers, the way real sounds are: a short noise (the touch),
// a body (what was touched) and a tail (the room around it).
// The player's side is key switches, round bells and glass. Threats are detuned, buzzy and crushed.
import { mkdirSync, writeFileSync } from "node:fs";
import { RATE, measure, random, saveWav } from "./audio.mjs";

const FOLDER = new URL("../../sound_concepts/effects/", import.meta.url);
const made = [];
let dice = random(1);

// ---------- Building blocks: numbers that change over time ----------
// Pitches, levels and filter settings can be a number, or a function of the time in seconds.

const at = (value, t) => (typeof value === "function" ? value(t) : value);

// Rises in `attack` seconds, then dies away; after `decay` seconds it is at about a third.
const fall = (decay, attack = 0.002) => (t) =>
  t < attack ? t / attack : Math.exp((attack - t) / decay);

// Climbs slowly, then faster, and reaches full level at `seconds`.
const swell = (seconds, curve = 2) => (t) => Math.min(1, t / seconds) ** curve;

// Stays up for `hold` seconds, with soft edges.
const gate = (hold, edge = 0.005) => (t) =>
  Math.max(0, Math.min(1, t / edge, (hold - t) / edge));

// Moves from one value to another, quickly at first.
const glide = (from, to, speed) => (t) => to * (from / to) ** Math.exp(-t / speed);

// Moves from one value to another at an even pace.
const ramp = (from, to, seconds) => (t) => from * (to / from) ** Math.min(1, t / seconds);

// The pitch in hertz of a note such as "A4".
function note(name) {
  const steps = { C: -9, D: -7, Eb: -6, E: -5, F: -4, G: -2, A: 0, Bb: 1 };
  const [, letter, octave] = name.match(/^([A-G]b?)(\d)$/);
  return 440 * 2 ** (octave - 4 + steps[letter] / 12);
}

// ---------- Building blocks: sources ----------

const draw = (seconds, sampleAt) =>
  Float64Array.from({ length: Math.round(seconds * RATE) }, (_, i) => sampleAt(i / RATE));

// A repeating wave. `shape` turns the position in the wave into a sample.
function osc(seconds, pitch, level, shape = Math.sin) {
  let turn = 0;
  return draw(seconds, (t) => {
    turn += (2 * Math.PI * at(pitch, t)) / RATE;
    return shape(turn) * at(level, t);
  });
}

// A buzzy wave built from 24 sines, so it has no false tones the way a plain sawtooth would.
function buzz(turn) {
  let sum = 0;
  for (let k = 1; k <= 24; k++) sum += Math.sin(k * turn) / k;
  return sum / 2;
}

const noise = (seconds, level) => draw(seconds, (t) => (dice() * 2 - 1) * at(level, t));

// ---------- Building blocks: changing a sound ----------

// Keeps the lows ("low"), the highs ("high") or a band around the cutoff ("band").
// A higher `focus` makes the band narrower.
function filter(samples, type, cutoff, focus = 0.7) {
  let a = 0, b = 0;
  return samples.map((x, i) => {
    const g = Math.tan((Math.PI * Math.min(at(cutoff, i / RATE), RATE * 0.45)) / RATE);
    const narrow = at(focus, i / RATE);
    const band = (g * (x - b) + a) / (1 + g * (g + 1 / narrow));
    const low = b + g * band;
    a = 2 * band - a;
    b = 2 * low - b;
    if (type === "low") return low;
    return type === "band" ? band / narrow : x - band / narrow - low;
  });
}

// Rounds off the loud parts, which adds warmth and lets low sounds be heard on small speakers.
const warm = (samples, amount) => samples.map((x) => Math.tanh(x * amount));

// Damaged digital sound: holds each sample for a while and rounds it to a few levels.
function crush(samples, hold, levels) {
  return samples.map((_, i) => Math.round(samples[i - (i % hold)] * levels) / levels);
}

// Plays a recording at a changing speed, like tape. A negative speed plays it backwards.
function tape(samples, seconds, from, speed) {
  let position = from * RATE;
  return draw(seconds, (t) => {
    const i = Math.floor(position), part = position - i;
    position += at(speed, t);
    return (samples[i] ?? 0) * (1 - part) + (samples[i + 1] ?? 0) * part;
  });
}

// Puts layers together: [sound, level, start in seconds].
// Every layer is first brought to full level, so the levels can be compared.
function mix(...layers) {
  const start = ([, , when = 0]) => Math.round(when * RATE);
  const out = new Float64Array(Math.max(...layers.map((layer) => start(layer) + layer[0].length)));
  for (const layer of layers) {
    const [samples, level] = layer;
    const peak = samples.reduce((top, x) => Math.max(top, Math.abs(x)), 1e-9);
    samples.forEach((x, i) => (out[start(layer) + i] += (x / peak) * level));
  }
  return out;
}

// The space around a sound: echoes that repeat, get darker and die out after `seconds`.
function room(samples, amount, seconds) {
  const length = samples.length + Math.round(seconds * RATE);
  const out = new Float64Array(length);
  for (const delay of [0.0113, 0.0171, 0.0237, 0.0313, 0.0419]) {
    const gap = Math.round(delay * RATE);
    const keep = 10 ** ((-3 * delay) / seconds);
    const line = new Float64Array(length);
    let dark = 0;
    for (let i = gap; i < length; i++) {
      dark += 0.35 * ((samples[i - gap] ?? 0) + line[i - gap] * keep - dark);
      line[i] = dark;
      out[i] += dark * amount * 0.45;
    }
  }
  samples.forEach((x, i) => (out[i] += x));
  return out;
}

// ---------- Building blocks: instruments ----------

// A struck object. Every part is [pitch, level, decay]: small hard things ring high and short.
const struck = (parts, size = 1) =>
  mix(...parts.map(([pitch, level, decay]) =>
    [osc(decay * 6, pitch / size, fall(decay, 0.0007)), level]));

// A short filtered noise: the touch of two things.
const touch = (decay, cutoff, focus = 0.8) =>
  filter(noise(decay * 6, fall(decay, 0.0005)), "band", cutoff, focus);

// A mechanical key: the press, then the lower and louder bottom-out, then the spring.
// A bigger `size` is a lower and heavier key.
function key(size = 1, gap = 0.01) {
  return mix(
    [touch(0.0015, 2300 / size), 0.75],
    [struck([[640, 1, 0.005], [1130, 0.5, 0.004]], size), 0.55],
    [touch(0.004, 1500 / size), 0.7, gap],
    [struck([[205, 1, 0.02], [390, 0.8, 0.013], [810, 0.4, 0.007]], size), 1, gap],
    [struck([[1720, 1, 0.03], [2630, 0.5, 0.022]], size), 0.05, gap],
  );
}

// A round bell: one sine bends another, and the bending fades first, so it starts bright and ends pure.
function bell(pitch, decay, bright = 1, attack = 0.003) {
  const bend = osc(decay * 6, pitch * 2, (t) => bright * Math.exp(-t / (decay * 0.35)));
  const body = (tune) => draw(decay * 6, (t) =>
    Math.sin(2 * Math.PI * pitch * tune * t + bend[Math.round(t * RATE)]) * fall(decay, attack)(t));
  return mix([body(1), 1], [body(1.003), 0.5], [osc(decay * 3, pitch / 2, fall(decay * 0.5, 0.004)), 0.25]);
}

// Glass: parts that don't line up as a chord, the high ones dying first.
const glass = (pitch, decay) =>
  struck([[pitch, 1, decay], [pitch * 1.003, 0.6, decay], [pitch * 2.76, 0.3, decay * 0.4], [pitch * 4.1, 0.12, decay * 0.2]]);

// The voice of threats: three buzzing waves slightly out of tune, crushed and darkened.
function growl(seconds, pitch, level, cutoff = 1400) {
  const voice = (tune) => osc(seconds, (t) => at(pitch, t) * tune, level, buzz);
  const chord = mix([voice(1), 1], [voice(1.013), 0.8], [voice(1.06), 0.45]);
  return filter(crush(warm(chord, 1.5), 4, 12), "low", cutoff, 1);
}

// Electricity jumping: sparks at irregular moments.
function arc(seconds, level, sparks = 140, cutoff = 1900) {
  let spark = 0;
  const crackle = draw(seconds, (t) => {
    spark = dice() < sparks / RATE ? 0.4 + 0.6 * dice() : spark * 0.975;
    return (dice() * 2 - 1) * spark * at(level, t);
  });
  return filter(crackle, "band", cutoff, 0.9);
}

// A small charge running along a copper trace: quick pulses in a band that moves with it.
function charge(seconds, from, to) {
  let turn = 0;
  const pulses = draw(seconds, (t) => {
    turn += ramp(90, 210, seconds)(t) / RATE;
    return (dice() * 2 - 1) * Math.exp(-(turn % 1) * 7) * gate(seconds, 0.012)(t);
  });
  return filter(filter(pulses, "band", ramp(from, to, seconds), 5), "low", 5000);
}

// A deep hit whose pitch drops, like a big drum. The overtones keep it audible on small speakers.
const drum = (turn) => Math.sin(turn) + 0.6 * Math.sin(2 * turn) + 0.4 * Math.sin(3 * turn) + 0.25 * Math.sin(5 * turn);
const boom = (from, to, decay, drop = 0.03) =>
  warm(osc(decay * 6, glide(from, to, drop), fall(decay), drum), 1.8);

// Digital debris: tiny crushed pieces that fall, more and more softly.
function crumble(seconds, pieces, from, to) {
  return mix(...Array.from({ length: pieces }, (_, i) => {
    const way = i / pieces;
    const pitch = ramp(from, to, 1)(way) * (0.8 + 0.4 * dice());
    const piece = crush(osc(0.03, pitch, fall(0.007, 0.001), buzz), 5, 5);
    return [filter(piece, "low", 2600), (1 - way) ** 1.3 * (0.6 + 0.4 * dice()), way * seconds + dice() * 0.008];
  }));
}

// ---------- Finishing and saving ----------

// Cuts to length, removes anything too low to hear, fades the edges and sets the loudness.
function finish(samples, seconds, loudness, longestFade) {
  let out = filter(samples, "high", 30).slice(0, Math.round(seconds * RATE));
  const peak = measure(out).peakDb;
  const quiet = 10 ** ((peak - 60) / 20);
  out = out.slice(0, Math.min(out.length, out.findLastIndex((x) => Math.abs(x) > quiet) + RATE / 100));
  const fade = Math.max(0.012, Math.min(longestFade, out.length / RATE / 5)) * RATE;
  out = out.map((x, i) => {
    const end = Math.min(1, (out.length - 1 - i) / fade);
    return x * Math.min(1, i / 16) * end * end * (3 - 2 * end);
  });
  for (let pass = 0; pass < 12; pass++) {
    const gain = 10 ** ((loudness - measure(out).rmsDb) / 20);
    out = out.map((x) => x * gain);
    if (measure(out).peakDb <= -1.2) break;
    out = out.map((x) => Math.abs(x) < 0.5 ? x : Math.sign(x) * (0.5 + 0.35 * Math.tanh((Math.abs(x) - 0.5) / 0.35)));
  }
  return out;
}

// What is wrong with a finished sound, as a list of plain words.
function problems(samples, seconds, loudness, about) {
  const m = measure(samples);
  const first = samples.findIndex((x) => Math.abs(x) > 0.05 * 10 ** (m.peakDb / 20)) / RATE;
  return [
    m.seconds > seconds && "too long",
    m.peakDb > -1 && "too close to clipping",
    Math.abs(m.rmsDb - loudness) > 1.5 && `loudness ${m.rmsDb} instead of ${loudness}`,
    first > 0.005 && "starts late",
    m.endsAt > 0 && "does not end in silence",
    Math.abs(m.offset) > 0.001 && "not centered",
    about.split(" ").length > 12 && "description too long",
  ].filter(Boolean);
}

// Makes one sound. `seconds` is the most it may last; `loudness` is that of its loudest moment, in dB.
// A short `longestFade` lets a sound stay strong until its very end.
function sound(name, seconds, loudness, about, make, longestFade = 0.25) {
  dice = random([...name].reduce((seed, letter) => seed * 31 + letter.charCodeAt(0), 7) | 0);
  const samples = finish(make(), seconds, loudness, longestFade);
  saveWav(new URL(`${name}.wav`, FOLDER), samples);
  for (const problem of problems(samples, seconds, loudness, about)) console.log(`${name}: ${problem}`);
  const alternative = made.some((other) => name === `${other.name}_b`);
  made.push({ name, about, ...(alternative && { alternative }), ...measure(samples) });
}

mkdirSync(FOLDER, { recursive: true });

// ---------- Actions ----------
// A program plays its actions 70 ms apart, so each one starts sharply and is mostly over after 120 ms.

// The most heard sound: a key press that lets something go.
sound("shoot", 0.18, -26, "Soft key press with a small breath of air", () =>
  room(mix(
    [key(1.15), 0.9],
    [osc(0.14, glide(640, note("A4"), 0.012), fall(0.026, 0.003)), 0.6, 0.008],
    [osc(0.08, glide(1280, note("A5"), 0.012), fall(0.012, 0.003)), 0.16, 0.008],
    [filter(noise(0.1, fall(0.025, 0.008)), "band", ramp(900, 1900, 0.06), 1.2), 0.2, 0.01],
  ), 0.12, 0.07));

// The same moment without a key: a fingertip on a small round bell.
sound("shoot_b", 0.18, -26, "Round, muted bell tap with a felt thump", () =>
  room(mix(
    [bell(note("E5"), 0.026, 0.9, 0.0015), 0.8],
    [struck([[165, 1, 0.022], [330, 0.4, 0.012]]), 0.7],
    [touch(0.003, 900), 0.25],
  ), 0.15, 0.09));

// Shots fanning out: the gaps widen, and the notes move away from the middle both ways.
sound("shoot_many", 0.3, -22, "Quick burst of small keys fanning out in pitch", () =>
  room(mix(...["A4", "C5", "G4", "D5", "E4", "E5", "D4"].flatMap((name, i) => {
    const when = 0.012 * i + 0.0014 * i * i;
    return [
      [key(0.85, 0.005), 0.8 * 0.86 ** i, when],
      [bell(note(name), 0.022, 0.6), 0.7 * 0.86 ** i, when],
    ];
  })), 0.12, 0.1));

// A tone that overshoots its target, corrects, and settles on it.
sound("shoot_homing", 0.35, -22, "Key press, then a glassy tone wavering onto its note", () => {
  const steer = (t) => note("A4") * (1 + 0.4 * Math.exp(-t / 0.055) * Math.cos(2 * Math.PI * 13 * t));
  return room(mix(
    [key(0.95), 0.75],
    [osc(0.3, steer, fall(0.06, 0.004)), 0.8, 0.004],
    [osc(0.2, (t) => steer(t) * 2.005, fall(0.035, 0.004)), 0.28, 0.004],
    [filter(noise(0.2, fall(0.04, 0.006)), "band", (t) => steer(t) * 3, 4), 0.14, 0.004],
  ), 0.14, 0.12);
});

// A two-note motif that calls itself: each time an octave up, shorter and quieter.
sound("shoot_recursion", 0.4, -22, "Two-note motif repeating itself smaller and smaller", () => {
  const motif = (size) => mix(
    [key(size), 0.7],
    [bell(note("A4") / size, 0.035 * size, 1), 0.9],
    [bell(note("E5") / size, 0.04 * size, 1), 0.9, 0.042 * size],
  );
  return room(mix([motif(1), 1], [motif(0.5), 0.55, 0.1], [motif(0.25), 0.26, 0.155]), 0.14, 0.12);
});

// An area explosion: deep and padded, with no harsh highs.
sound("blast", 0.5, -17, "Deep padded explosion with a rolling tail", () =>
  room(mix(
    [touch(0.003, 1500), 0.4],
    [boom(210, 62, 0.07, 0.025), 0.7],
    [warm(filter(noise(0.45, fall(0.075, 0.003)), "band", glide(1500, 230, 0.07), 0.7), 2.5), 1],
  ), 0.2, 0.3));

// Monte Carlo: six small blasts at random times, in random sizes.
sound("blast_scatter", 0.5, -17, "Six small blasts scattered at random moments", () =>
  room(mix(...Array.from({ length: 6 }, (_, i) => {
    const size = 0.7 + 0.8 * dice();
    const small = mix(
      [touch(0.002, 1800 / size), 0.5],
      [boom(330 / size, 105 / size, 0.02 * size, 0.012), 1],
      [filter(noise(0.1, fall(0.014 * size)), "low", 1500 / size), 0.6],
    );
    return [small, 1 - 0.13 * i, i && 0.055 * i + 0.045 * (dice() - 0.5)];
  })), 0.15, 0.12));

// Hops through four links, each a step up.
sound("chain", 0.35, -22, "Four quick contacts climbing link by link", () =>
  room(mix(...["A4", "C5", "E5", "A5"].flatMap((name, i) => [
    [touch(0.002, 2400), 0.35, i * 0.036],
    [struck([[note(name), 1, 0.024], [note(name) * 2.01, 0.4, 0.012], [note(name) / 2, 0.5, 0.014]]), 1 - 0.1 * i, i * 0.036],
  ])), 0.18, 0.14));

// Scattered tones pulled onto one straight line, which then holds perfectly still.
sound("beam", 0.4, -22, "Scattered tones snap into one clean, wide line", () => {
  const points = [-0.42, -0.23, 0.13, 0.34, 0.6];
  const steady = (t) => gate(0.12, 0.003)(t) * (0.55 + 0.45 * fall(0.015)(t)) + 0.2 * fall(0.04, 0.12)(t);
  const line = (pitch, level) => points.map((off, i) =>
    [osc(0.34, (t) => pitch * (1 + 0.0009 * (i - 2) + off * Math.exp(-t / 0.011)), steady), level]);
  return room(mix(
    [touch(0.002, 2000), 0.8],
    ...line(note("A4"), 0.22), ...line(note("E5"), 0.2), ...line(note("A5"), 0.12),
    [filter(noise(0.2, fall(0.06, 0.01)), "band", note("A6"), 14), 0.22],
    [struck([[note("A2"), 1, 0.03]]), 0.4],
  ), 0.14, 0.14);
});

// Three hits that land in exactly the same place.
sound("strike", 0.25, -22, "Three dry, identical, exact knocks", () => {
  const knock = mix(
    [touch(0.0015, 2600), 0.45],
    [struck([[note("E4"), 1, 0.009], [note("E4") * 2.7, 0.6, 0.006], [145, 0.6, 0.012]]), 1],
  );
  return room(mix([knock, 0.85, 0], [knock, 0.85, 0.045], [knock, 1, 0.09]), 0.1, 0.06);
});

// A branch is cut: blades slide, close, and the piece drops.
sound("prune", 0.25, -22, "Sliding blades, a sharp snip, a tiny drop", () =>
  room(mix(
    [struck([[note("G4"), 1, 0.006], [1180, 0.8, 0.005]]), 0.5],
    [touch(0.0015, 2400), 0.5],
    [filter(noise(0.04, swell(0.036, 1.5)), "band", ramp(1100, 2800, 0.036), 2), 0.3],
    [touch(0.003, 2600), 0.6, 0.036],
    [struck([[1180, 1, 0.012], [2070, 0.5, 0.009], [2790, 0.2, 0.006], [420, 1, 0.012]]), 1, 0.036],
    [struck([[note("G3"), 1, 0.014], [520, 0.4, 0.008]]), 0.5, 0.105],
  ), 0.1, 0.07));

// Glass ticks that come slower and lower until nothing moves.
sound("freeze", 0.5, -22, "Icy glass ticks slowing down and sinking", () =>
  room(mix(
    [touch(0.002, 2800), 0.35],
    [filter(noise(0.3, fall(0.05, 0.004)), "band", glide(4200, 1700, 0.08), 3), 0.22],
    ...["E6", "D6", "C6", "A5", "G5", "E5"].map((name, i) =>
      [glass(note(name), 0.022 + 0.01 * i), 0.9 * 0.8 ** i, 0.016 * i + 0.0095 * i * i]),
  ), 0.22, 0.25));

// Memory leaking away: a thick low drip, then smaller ones.
sound("leak", 0.4, -22, "Thick dark drips slowly losing strength", () => {
  const drip = (pitch) => mix(
    [osc(0.13, (t) => pitch * (1 + 0.55 * Math.min(1, t / 0.035)), fall(0.024, 0.002)), 1],
    [osc(0.13, (t) => pitch * 1.52 * (1 + 0.4 * Math.min(1, t / 0.03)), fall(0.014)), 0.45],
    [touch(0.003, 900), 0.4],
  );
  return room(mix(
    [drip(230), 1],
    [filter(noise(0.3, fall(0.07, 0.01)), "low", glide(700, 220, 0.06), 3), 0.35],
    [drip(290), 0.5, 0.125],
    [drip(195), 0.32, 0.235],
  ), 0.2, 0.16);
});

// Air pushed away: strongest at once, then opening out and gone.
sound("push", 0.35, -22, "Thump and a gust of air rushing outward", () =>
  room(mix(
    [touch(0.002, 1500), 0.35],
    [boom(170, note("A2"), 0.018, 0.015), 0.25],
    [filter(noise(0.35, fall(0.06, 0.006)), "band", glide(1150, 300, 0.07), 1.1), 1],
  ), 0.14, 0.12));

// The reverse: air gathers, rises and is shut off by a soft catch.
sound("pull", 0.35, -22, "Air drawn inward, ending in a soft catch", () =>
  room(mix(
    [key(0.8, 0.006), 0.6],
    [filter(noise(0.125, (t) => 0.25 + 0.75 * swell(0.12, 1.6)(t)), "band", ramp(350, 2000, 0.12), 1.3), 0.85],
    [osc(0.125, ramp(note("A2"), note("A3"), 0.12), swell(0.12, 1.5)), 0.4],
    [struck([[note("A3"), 1, 0.014], [470, 0.6, 0.008]]), 0.7, 0.125],
  ), 0.12, 0.09));

// Warm notes that open upward.
sound("heal", 0.5, -22, "Warm soft notes blooming gently upward", () =>
  room(mix(
    [key(1.3), 0.4],
    [bell(note("C4"), 0.09, 0.7), 1],
    [bell(note("G4"), 0.085, 0.5), 0.75, 0.035],
    [bell(note("E5"), 0.08, 0.35), 0.5, 0.07],
    [filter(noise(0.3, fall(0.08, 0.02)), "low", 700), 0.07],
  ), 0.25, 0.3));

// Two halves of a glass dome closing around the player.
sound("shield_up", 0.4, -17, "Latch closes and a clear glass dome rings", () =>
  room(mix(
    [key(1.2), 0.55],
    [glass(note("D5"), 0.07), 0.9],
    [glass(note("A4"), 0.08), 0.8, 0.022],
    [bell(note("A3"), 0.07, 0.5), 0.6, 0.022],
    [filter(noise(0.15, (t) => swell(0.05)(t) * fall(0.03, 0.05)(t)), "band", ramp(1200, 2800, 0.08), 2), 0.18],
  ), 0.2, 0.25));

// The dome shatters for you: all glass and no thud, so it can't be taken for "hurt".
sound("shield_break", 0.4, -18, "Glass cracks and its shards scatter away", () =>
  room(mix(
    [touch(0.004, 2800), 0.8],
    [glass(note("D5"), 0.022), 0.8],
    [struck([[930, 1, 0.012], [1610, 0.9, 0.012], [2750, 0.6, 0.009]]), 0.8],
    ...Array.from({ length: 16 }, (_, i) => {
      const pitch = 1100 + 2600 * dice();
      return [struck([[pitch, 1, 0.012 + 0.018 * dice()], [pitch * 1.47, 0.4, 0.01]]), 0.55 * 0.88 ** i, 0.006 + 0.012 * i + 0.01 * dice()];
    }),
  ), 0.2, 0.2));

// A clock whose ticks come faster and higher.
sound("speed_up", 0.4, -22, "Clock ticks racing faster and higher", () => {
  const notes = ["A4", "A4", "C5", "D5", "E5", "G5", "A5", "C6"];
  let when = 0;
  return room(mix(...notes.map((name, i) => {
    const tick = mix(
      [touch(0.0015, 2500), 0.5],
      [struck([[note(name), 1, 0.014], [note(name) * 2.4, 0.3, 0.007], [note(name) / 2, 0.4, 0.01]]), 1],
    );
    const layer = [tick, 1 - 0.1 * i, when];
    when += 0.052 * 0.8 ** i;
    return layer;
  })), 0.14, 0.12);
});

// One more unit of charge.
sound("power_up", 0.2, -26, "Tiny contact tick with a rising charge", () =>
  room(mix(
    [touch(0.0015, 2200), 0.5],
    [bell(note("D5"), 0.018, 0.7, 0.0015), 0.7],
    [bell(note("G5"), 0.026, 0.6, 0.0015), 0.8, 0.034],
    [charge(0.05, 600, 1700), 0.3],
  ), 0.13, 0.09));

// A little helper switches on: relay, motor spinning up, ready.
sound("bot_out", 0.35, -22, "Relay click, tiny motor spins up, soft ready note", () =>
  room(mix(
    [key(0.75, 0.007), 0.8],
    [filter(osc(0.12, glide(95, note("A3"), 0.05), gate(0.12, 0.012), (turn) => buzz(turn) * (1 + 0.5 * Math.sin(turn / 4))), "low", 1100), 0.6, 0.008],
    [bell(note("E5"), 0.035, 0.8), 0.6, 0.105],
    [bell(note("A5"), 0.03, 0.5), 0.25, 0.105],
  ), 0.14, 0.12));

// Set down, then armed.
sound("mine_set", 0.25, -22, "Heavy clunk, then a small sharp arming latch", () =>
  room(mix(
    [touch(0.004, 800), 0.5],
    [struck([[note("D3"), 1, 0.02], [310, 0.7, 0.012], [560, 0.35, 0.008]]), 1],
    [touch(0.0015, 3000), 0.6, 0.075],
    [struck([[1290, 1, 0.008], [2140, 0.7, 0.006]]), 0.55, 0.075],
    [osc(0.05, note("G5"), gate(0.03, 0.004)), 0.12, 0.085],
  ), 0.12, 0.08));

// ---------- Combat ----------

// Heard all the time, so it is barely there.
sound("hit", 0.1, -30, "Barely there soft tick", () =>
  mix(
    [touch(0.004, 1000, 1), 0.6],
    [struck([[740, 1, 0.009], [1310, 0.3, 0.005], [360, 0.5, 0.009]]), 0.8],
  ));

// Takes the enemy's side: a speck of static.
sound("hit_b", 0.1, -30, "Tiny crunch of digital static", () =>
  filter(crush(mix(
    [noise(0.05, fall(0.009, 0.001)), 0.6],
    [osc(0.05, glide(330, 150, 0.01), fall(0.012, 0.001), buzz), 1],
  ), 9, 5), "low", 1500));

// The shot bounces: hard, dull and with no reward in it.
sound("blocked", 0.2, -26, "Hard dull tink that bounces and dies", () => {
  const tink = struck([[587, 1, 0.012], [1370, 0.8, 0.014], [2210, 0.4, 0.009]]);
  return room(mix(
    [touch(0.0015, 2400), 0.5],
    [tink, 1],
    [tink, 0.38, 0.052],
    [tink, 0.17, 0.084],
  ), 0.12, 0.07);
});

// An enemy falls apart into data.
sound("kill", 0.22, -26, "Small pop crumbling into falling digital bits", () =>
  room(mix(
    [boom(340, 165, 0.014, 0.012), 0.65],
    [touch(0.003, 1200), 0.4],
    [crumble(0.14, 9, 900, 220), 1, 0.005],
  ), 0.1, 0.07));

// Rounder: the enemy is simply let go, like a bubble under a keycap.
sound("kill_b", 0.22, -26, "Round hollow pop with two muted drops", () =>
  room(mix(
    [touch(0.002, 1000), 0.35],
    [osc(0.1, glide(210, 400, 0.018), fall(0.02, 0.0015)), 1],
    [bell(note("E4"), 0.02, 0.6), 0.5, 0.05],
    [bell(note("A3"), 0.026, 0.6), 0.45, 0.092],
  ), 0.16, 0.1));

// A program forks: one buzzing voice tears into two that move apart.
sound("split", 0.35, -22, "One buzzing voice tears into two", () => {
  const branch = (to) => growl(0.22, glide(note("A3"), to, 0.03), fall(0.055, 0.003), 1700);
  return room(mix(
    [growl(0.075, note("A3"), gate(0.075, 0.003), 1100), 0.7],
    [arc(0.05, 1, 500, 2200), 0.5, 0.06],
    [branch(note("Eb4")), 0.75, 0.078],
    [branch(note("D3")), 0.75, 0.098],
  ), 0.12, 0.1);
});

// The player is damaged: much lower than everything else, with a stuttering tear on top.
sound("hurt", 0.35, -16, "Low heavy thud with a stuttering electric tear", () => {
  const stutter = (t) => fall(0.1)(t) * (t % 0.042 < 0.024 ? 1 : 0.06);
  const torn = growl(0.26, ramp(note("Bb3"), note("A3") * 0.9, 0.2), stutter, 2400);
  return room(mix(
    [touch(0.004, 900), 0.4],
    [boom(170, 72, 0.055, 0.02), 0.75],
    [torn, 0.7],
    [filter(torn, "band", 1100, 1.2), 0.7],
    [arc(0.16, fall(0.05), 400, 2300), 0.25],
  ), 0.12, 0.12);
});

// The same damage as a brownout: the power sags under a heavy relay.
sound("hurt_b", 0.35, -17, "Heavy relay clunk as the power sags", () =>
  room(mix(
    [struck([[98, 1, 0.035], [173, 0.9, 0.03], [262, 0.5, 0.02]]), 0.7],
    [touch(0.006, 500), 0.4],
    [filter(osc(0.3, ramp(note("A3"), 82, 0.25), fall(0.13, 0.01), buzz), "low", ramp(2600, 300, 0.25), 1.5), 1],
  ), 0.16, 0.16));

// ---------- Progress ----------

// Proud and bright: three steps up into an open chord.
sound("level_up", 1.2, -17, "Bright bells step up into a proud chord", () =>
  room(mix(
    ...["G4", "C5", "E5"].flatMap((name, i) => [
      [key(0.9), 0.3, i * 0.085],
      [bell(note(name), 0.09, 1.2), 0.75, i * 0.085],
    ]),
    [key(1.3), 0.45, 0.255],
    [bell(note("C4"), 0.24, 0.8), 0.6, 0.255],
    [bell(note("G5"), 0.22, 1), 0.8, 0.255],
    [bell(note("C5"), 0.24, 1), 0.55, 0.262],
    [bell(note("D6"), 0.18, 0.7), 0.42, 0.27],
    [glass(note("G5"), 0.12), 0.15, 0.255],
  ), 0.28, 0.7));

// Heavier: fast typing builds up, then one warm swell of power.
sound("level_up_b", 1.2, -17, "Fast typing bursts into one warm glowing swell", () => {
  const glow = mix(...["A4", "E4", "A3", "A2"].flatMap((name, i) => [0.997, 1.004].map((tune) =>
    [osc(0.85, note(name) * tune, (t) => swell(0.09, 1)(t) * fall(0.24, 0.09)(t), buzz), 0.9 - 0.18 * i])));
  return room(mix(
    ...[0, 1, 2, 3, 4, 5].map((i) => [key(1.3 - 0.12 * i, 0.007), 0.4 + 0.07 * i, 0.3 * (1 - 0.8 ** i) * 1.3]),
    [filter(glow, "low", (t) => 400 + 2600 * swell(0.1, 1)(t) * fall(0.16, 0.1)(t), 1.2), 1, 0.27],
    [boom(150, note("A2"), 0.05), 0.4, 0.27],
  ), 0.22, 0.5);
});

// The chosen card slides into its slot.
sound("card_pick", 0.5, -20, "Card slides into its slot and answers warmly", () =>
  room(mix(
    [touch(0.002, 2000), 0.4],
    [filter(noise(0.05, swell(0.045, 1)), "band", ramp(900, 2200, 0.05), 1.5), 0.3],
    [key(1.35), 1, 0.05],
    [bell(note("E4"), 0.07, 0.9), 0.55, 0.065],
    [bell(note("A4"), 0.09, 0.9), 0.65, 0.135],
    [bell(note("E5"), 0.07, 0.5), 0.25, 0.135],
  ), 0.22, 0.25));

// Something is here that wasn't before: two notes that refuse to fit.
sound("new_enemy", 0.9, -17, "Two sour flickering tones over a low rumble", () => {
  const flicker = (t) => 0.65 + 0.35 * Math.sign(Math.sin(2 * Math.PI * (17 + 9 * t) * t));
  const call = (name, hold) => growl(hold + 0.3, (t) => note(name) * (1 + 0.012 * Math.sin(2 * Math.PI * 6 * t)),
    (t) => flicker(t) * fall(hold, 0.006)(t), glide(2100, 600, 0.2));
  return room(mix(
    [arc(0.07, fall(0.03), 400), 0.4],
    [call("A3", 0.1), 0.8],
    [call("Eb4", 0.2), 0.9, 0.24],
    [call("Bb2", 0.2), 0.6, 0.24],
    [boom(120, note("A1"), 0.12, 0.05), 0.55, 0.24],
  ), 0.24, 0.5);
});

// Three alarm pulses on the beat, each more strained than the last.
sound("boss_warning", 1.8, -14, "Three strained alarm pulses, each one tenser", () =>
  room(mix(...[0, 1, 2].flatMap((i) => {
    const lift = 1 + 0.06 * i;
    return [
      [growl(0.42, (t) => ramp(note("A3"), note("Bb3"), 0.3)(t) * lift, gate(0.34, 0.012), ramp(700, 1700 + 500 * i, 0.3)), 0.75 + 0.1 * i, i * 0.5],
      [growl(0.42, note("Eb3") * lift, gate(0.34, 0.012), 900), 0.6, i * 0.5],
      [boom(110, note("A1"), 0.1, 0.04), 0.7, i * 0.5],
      [arc(0.1, fall(0.05), 260), 0.12 + 0.06 * i, i * 0.5 + 0.3],
    ];
  })), 0.25, 0.7));

// Something huge lands on the board.
sound("boss_arrive", 1.8, -14, "Huge low impact, debris and a long growl", () =>
  room(mix(
    [touch(0.008, 900), 0.4],
    [boom(230, 44, 0.24, 0.06), 0.9],
    [warm(filter(noise(0.9, fall(0.18, 0.003)), "band", glide(1500, 190, 0.14), 0.7), 2.5), 0.75],
    [growl(1.3, ramp(note("A2"), note("A1") * 0.94, 1), fall(0.42, 0.04), glide(2200, 600, 0.3)), 0.9, 0.03],
    [crumble(0.6, 16, 720, 150), 0.45, 0.12],
  ), 0.3, 1));

// The run is won: a short climb in bells and keys that comes to rest.
sound("win", 3, -14, "Bells climb with key strokes and come to rest", () => {
  const melody = [["A4", 0], ["C5", 0.25], ["D5", 0.375], ["E5", 0.5], ["G5", 0.75]];
  return room(mix(
    ...melody.flatMap(([name, when]) => [
      [key(1), 0.3, when],
      [bell(note(name), 0.17, 1.1), 0.7, when],
      [bell(note(name) / 2, 0.15, 0.7), 0.35, when],
    ]),
    [bell(note("A2"), 0.25, 1), 0.5, 0],
    [bell(note("G2"), 0.25, 1), 0.5, 0.5],
    [key(1.5), 0.5, 1],
    [boom(130, note("C2"), 0.16), 0.4, 1],
    ...["C3", "G3", "C4", "E4", "G4", "C5", "E5"].map((name, i) =>
      [bell(note(name), 0.55, 0.9), 0.55 - 0.03 * i, 1 + 0.009 * i]),
    [bell(note("C6"), 0.4, 0.5), 0.22, 1.25],
  ), 0.3, 1.1);
});

// The program stops: its last loop plays on while the power runs out.
sound("lose", 2.2, -14, "Falling melody slows down as the power dies", () => {
  const song = mix(...["E5", "D5", "C5", "A4", "G4", "E4", "D4", "A3"].flatMap((name, i) => [
    [bell(note(name), 0.16, 1.2), 0.75, i * 0.14],
    [key(1.1), 0.25, i * 0.14],
  ]), [filter(osc(1.6, note("A2"), 1, buzz), "low", 700), 0.25]);
  const slowing = tape(song, 1.65, 0, ramp(1.05, 0.22, 1.6));
  return room(mix(
    [filter(slowing, "low", ramp(4500, 350, 1.6)), 1],
    [key(2), 0.7, 1.66],
    [boom(95, 50, 0.07), 0.55, 1.67],
  ), 0.2, 0.5);
});

// ---------- The Infinite Loop boss ----------

// A ring of shots: one jolt, then the shots leave all the way round.
sound("boss_burst", 0.6, -14, "Electric jolt throwing out a ring of shots", () =>
  room(mix(
    [touch(0.004, 1100), 0.4],
    [boom(240, 58, 0.07, 0.03), 0.6],
    ...Array.from({ length: 9 }, (_, i) =>
      [growl(0.07, glide(430 - 22 * i, 150 - 8 * i, 0.02), fall(0.016), 1900), 0.9 * 0.9 ** i, i * 0.034]),
    [arc(0.3, fall(0.09), 300), 0.2],
  ), 0.2, 0.35));

// The boss leans back for 0.6 s and holds its breath, then rushes.
sound("boss_dash", 1.05, -14, "Shaking tension builds, cuts out, then a crashing rush", () => {
  const shake = (t) => 0.6 + 0.4 * Math.sin(2 * Math.PI * (7 + 14 * t) * t);
  const windup = (t) => (0.3 + 0.7 * swell(0.56, 1.5)(t)) * shake(t) * gate(0.575, 0.008)(t);
  return room(mix(
    [touch(0.003, 1100), 0.25],
    [growl(0.6, ramp(note("A1"), note("Eb3"), 0.57), windup, ramp(600, 2300, 0.57)), 0.6],
    [filter(noise(0.6, (t) => swell(0.56, 3)(t) * gate(0.575, 0.008)(t)), "band", ramp(500, 2400, 0.57), 3), 0.18],
    [touch(0.004, 1500), 0.5, 0.6],
    [boom(260, 52, 0.1, 0.05), 0.8, 0.6],
    [warm(filter(noise(0.45, fall(0.13, 0.004)), "band", glide(2300, 260, 0.13), 0.8), 2), 0.9, 0.6],
    [growl(0.4, ramp(note("A3"), note("A1"), 0.35), fall(0.12, 0.003), glide(2000, 400, 0.15)), 0.55, 0.6],
  ), 0.12, 0.2);
});

// The boss's own steps played backwards, faster and faster, until the tape catches.
sound("boss_rewind", 1, -14, "Boss steps swallowed backwards on speeding tape", () => {
  const steps = mix(...["A2", "C3", "Eb3", "D3", "A2", "C3", "Eb3", "D3"].flatMap((name, i) => [
    [growl(0.16, note(name), fall(0.05), 1500), 0.8, i * 0.16],
    [bell(note(name) * 4, 0.045, 1.5), 0.45, i * 0.16],
    [key(1.2), 0.4, i * 0.16],
  ]));
  const wobble = (t) => 1 + 0.07 * Math.sin(2 * Math.PI * 9 * t);
  const back = tape(steps, 0.86, 1.25, (t) => -ramp(0.75, 2.4, 0.86)(t) * wobble(t));
  return room(mix(
    [key(1.4, 0.006), 0.5],
    [back, 1],
    [filter(noise(0.86, (t) => 0.2 + 0.8 * swell(0.86)(t)), "band", (t) => ramp(700, 2600, 0.86)(t) * wobble(t), 4), 0.16],
    [key(1.6, 0.006), 0.9, 0.86],
  ), 0.12, 0.12);
});

// A way out: a clear call that asks to be followed.
sound("exit_open", 0.9, -15, "Latch opens, then three clear hopeful notes call", () =>
  room(mix(
    [key(1.2, 0.008), 0.5],
    ...[["D5", 0.03], ["E5", 0.15], ["A5", 0.27]].flatMap(([name, when], i) => [
      [bell(note(name), 0.08 + 0.05 * i, 0.9), 0.75 + 0.1 * i, when],
      [glass(note(name), 0.06 + 0.03 * i), 0.2, when],
      [bell(note(name) / 2, 0.08 + 0.05 * i, 0.4), 0.4, when],
    ]),
    [bell(note("A5"), 0.08, 0.4), 0.25, 0.51],
  ), 0.32, 0.6));

// The same fragment again and again, tighter and tighter, until it snaps and everything opens.
sound("loop_broken", 1.6, -14, "Stuck fragment stutters, snaps, opens into a chord", () => {
  const stuck = mix(
    [key(1.2, 0.006), 0.5],
    [growl(0.085, note("Eb3"), gate(0.085, 0.003), 1500), 0.8],
    [growl(0.045, note("A3"), gate(0.045, 0.003), 1900), 0.7, 0.04],
  );
  const repeats = [0, 0.1, 0.2, 0.3, 0.385, 0.455, 0.51, 0.55];
  return room(mix(
    ...repeats.map((when, i) => [stuck.slice(0, ((repeats[i + 1] ?? 0.58) - when) * RATE), 0.62 + 0.03 * i, when]),
    [touch(0.005, 2400), 0.6, 0.63],
    [struck([[760, 1, 0.012], [1730, 0.8, 0.014], [2900, 0.4, 0.01]]), 0.5, 0.63],
    [boom(190, note("A1"), 0.09, 0.03), 0.5, 0.63],
    ...["A2", "E3", "A3", "D4", "G4", "C5", "E5", "A5"].map((name, i) =>
      [bell(note(name), 0.36, 1.2), i < 2 ? 0.3 : 0.42, 0.635 + 0.016 * i]),
  ), 0.26, 0.8);
});

// The machine fails: three breaks, the voice sinks, the pieces rain down.
sound("boss_down", 2, -14, "Heavy breaks, a sinking growl and raining debris", () =>
  room(mix(
    ...[[0, 0.75], [0.16, 0.6], [0.29, 0.7], [0.55, 1]].flatMap(([when, level], i) => [
      [boom(220 - 25 * i, 62 - 6 * i, 0.06 + 0.035 * i, 0.03), level * 0.8, when],
      [touch(0.006, 1300 - 150 * i), level * 0.5, when],
    ]),
    [growl(1.4, ramp(note("A3"), 36, 1.3), fall(0.55, 0.01), ramp(2300, 500, 1.3)), 1],
    [warm(filter(noise(0.9, fall(0.2, 0.004)), "band", glide(1300, 180, 0.2), 0.7), 2), 0.6, 0.55],
    [crumble(1, 34, 950, 140), 0.75, 0.58],
  ), 0.28, 0.9));

// ---------- Block editor ----------

// The board lights up under the blocks.
sound("editor_open", 0.3, -22, "Relay closes and a charge spreads upward", () =>
  room(mix(
    [key(1.1, 0.008), 0.9],
    [charge(0.13, 450, 1500), 0.4, 0.015],
    [bell(note("A3"), 0.045, 0.7), 0.5, 0.02],
    [bell(note("D4"), 0.045, 0.6), 0.45, 0.075],
  ), 0.18, 0.14));

// Compiled and running: three lines check out, then it goes.
sound("editor_apply", 0.5, -22, "Three quick checks, then a firm running chord", () =>
  room(mix(
    ...[0, 0.05, 0.1].flatMap((when, i) => [
      [key(0.7, 0.005), 0.45, when],
      [bell(note(["A4", "C5", "D5"][i]), 0.015, 0.5), 0.3, when],
    ]),
    [key(1.35), 0.9, 0.165],
    [bell(note("A3"), 0.09, 1), 0.7, 0.17],
    [bell(note("E4"), 0.09, 0.8), 0.6, 0.17],
    [bell(note("A4"), 0.08, 0.7), 0.5, 0.17],
    [charge(0.2, 500, 1500), 0.16, 0.18],
  ), 0.18, 0.22));

// A block snaps onto the board.
sound("block_place", 0.15, -22, "Solid low snap onto the board", () =>
  room(mix(
    [key(1.3, 0.008), 1],
    [struck([[note("D3"), 0.8, 0.018], [note("D4") * 1.5, 1, 0.012], [1020, 0.4, 0.006]]), 0.7, 0.008],
  ), 0.12, 0.05));

// And comes off again: a light unlatching, the low part first.
sound("block_remove", 0.2, -22, "Light upward unlatch, looser than placing", () =>
  room(mix(
    [touch(0.003, 900), 0.4],
    [struck([[note("G3"), 1, 0.01], [430, 0.5, 0.007]]), 0.6],
    [filter(noise(0.05, swell(0.045, 1)), "band", ramp(700, 1900, 0.05), 2), 0.3],
    [touch(0.0015, 2300), 0.5, 0.048],
    [struck([[note("E4"), 0.8, 0.014], [note("A4") * 1.5, 1, 0.012], [1310, 0.3, 0.007]]), 0.8, 0.048],
  ), 0.12, 0.07));

// Contact: a spark, the charge runs down the trace, and arrives.
sound("wire_on", 0.3, -22, "Contact spark, charge runs along, soft arrival", () =>
  room(mix(
    [touch(0.002, 2200), 0.5],
    [struck([[510, 1, 0.007], [1240, 0.6, 0.005]]), 0.7],
    [charge(0.13, 700, 2400), 0.65, 0.01],
    [bell(note("E5"), 0.035, 0.8), 0.7, 0.135],
    [bell(note("A4"), 0.03, 0.6), 0.45, 0.135],
  ), 0.16, 0.12));

// A big relay instead of a spark, and a hum that says it's live.
sound("wire_on_b", 0.3, -22, "Magnetic relay clunk settling into a warm hum", () =>
  room(mix(
    [key(1.7, 0.016), 1],
    [filter(osc(0.26, note("A2"), (t) => swell(0.05, 1)(t) * fall(0.07, 0.06)(t), buzz), "low", 520, 2), 0.7, 0.02],
    [osc(0.26, note("E4"), (t) => swell(0.06, 1)(t) * fall(0.05, 0.07)(t)), 0.25, 0.02],
  ), 0.12, 0.1));

// Contact lost: the charge falls back.
sound("wire_off", 0.2, -22, "Contact opens and the charge fizzles down", () =>
  room(mix(
    [touch(0.002, 1700), 0.6],
    [struck([[380, 1, 0.009], [870, 0.6, 0.006]]), 0.9],
    [charge(0.1, 1700, 420), 0.5, 0.008],
    [bell(note("A3"), 0.018, 0.5), 0.45, 0.07],
  ), 0.12, 0.08));

// A polite no: two padded knocks on the same low note.
sound("wire_refused", 0.3, -22, "Two padded low knocks, a polite no", () => {
  const knock = mix(
    [touch(0.004, 600), 0.3],
    [bell(note("G3"), 0.026, 1.1, 0.002), 1],
    [bell(note("G3") * 1.06, 0.018, 0.6, 0.002), 0.35],
  );
  return room(mix([knock, 1], [knock, 0.8, 0.105]), 0.12, 0.08);
});

// ---------- Menus ----------

// One small, light key.
sound("click", 0.1, -26, "Small crisp key click", () =>
  room(key(0.62, 0.019), 0.08, 0.04));

// A fingertip on glass.
sound("click_b", 0.1, -26, "Single soft fingertip tap on glass", () =>
  room(mix(
    [touch(0.002, 1200), 0.35],
    [struck([[note("A5"), 1, 0.01], [note("A5") * 2.76, 0.15, 0.005], [240, 0.5, 0.009]]), 1],
  ), 0.1, 0.05));

// The game holds still: two notes down, the second under a blanket.
sound("pause", 0.3, -22, "Two soft falling notes, the second muffled", () =>
  room(mix(
    [key(1.1, 0.008), 0.4],
    [bell(note("E5"), 0.035, 0.7), 0.7],
    [filter(bell(note("A4"), 0.045, 0.4), "low", 700), 0.9, 0.085],
  ), 0.18, 0.14));

// ---------- Stage 2: Algorithms ----------

// A sorted row: every key is higher and stronger than the one before.
sound("sort", 0.3, -22, "Five quick keys, each higher and stronger", () =>
  room(mix(...["A3", "D4", "G4", "C5", "E5"].flatMap((name, i) => [
    [key(1.4 - 0.2 * i, 0.003), 0.3 * 1.33 ** i, i * 0.025],
    [struck([[note(name), 1, 0.011], [note(name) * 2, 0.3, 0.006]]), 0.3 * 1.33 ** i, i * 0.025],
  ])), 0.1, 0.07));

// A real binary search. Each step moves one end to the middle, so the gap halves: 32, 16, 8, 4, 2 semitones.
sound("binary_search", 0.3, -22, "Two tones close in by halves onto one note", () => {
  const semitones = (n) => note("A4") * 2 ** (n / 12);
  const step = 0.02;
  const tone = (n) => mix(
    [osc(0.06, semitones(n), fall(0.014, 0.0015)), 1],
    [osc(0.06, semitones(n) * 2, fall(0.006, 0.0015)), 0.2],
  );
  return room(mix(
    ...[[-11, 21], [-11, 5], [-3, 5], [-3, 1], [-1, 1]].flatMap(([low, high], i) => [
      [touch(0.0015, 2200), 0.4, i * step],
      [tone(low), 0.6, i * step],
      [tone(high), 0.45, i * step],
    ]),
    [key(0.9, 0.003), 0.7, 5 * step],
    [bell(note("A4"), 0.032, 0.8, 0.0015), 0.95, 5 * step],
  ), 0.12, 0.1);
});

// No searching at all: one snap and it's there.
sound("hash_table", 0.14, -22, "One instant dry snap with a short body", () =>
  mix(
    [touch(0.002, 2800), 0.9],
    [struck([[note("A3"), 1, 0.014], [note("E5"), 0.7, 0.012], [1980, 0.35, 0.004]]), 1],
  ));

// Lightning finds its way: uneven hops, where a longer hop sounds lower, then a clean arrival.
sound("shortest_path", 0.4, -22, "Small uneven electric hops, then a clean arrival", () => {
  const hop = (seconds) => mix(
    [touch(0.002, 2400), 0.8],
    [arc(seconds, gate(seconds, 0.002), 1200, 1600), 0.6],
    [filter(osc(seconds, ramp(30 / seconds, 14 / seconds, seconds), gate(seconds, 0.002), buzz), "band", 1100, 1), 0.8],
  );
  const hops = [0.026, 0.012, 0.034, 0.016];
  let when = 0;
  return room(mix(
    ...hops.map((seconds, i) => {
      const layer = [hop(seconds), 0.9 - 0.1 * i, when];
      when += seconds + 0.005;
      return layer;
    }),
    [struck([[620, 1, 0.006], [1400, 0.4, 0.004]]), 0.4, 0.108],
    [bell(note("E5"), 0.034, 0.7, 0.002), 0.65, 0.108],
    [bell(note("A5"), 0.026, 0.4, 0.002), 0.25, 0.108],
  ), 0.14, 0.12);
});

// Two enemies change places: low-high, answered by high-low.
sound("swap", 0.16, -28, "Soft buzzy low-high answered by high-low", () => {
  const blip = (name) => growl(0.05, note(name), fall(0.013, 0.002), 1100);
  return mix(
    [touch(0.002, 1000), 0.25],
    [blip("A3"), 0.9],
    [blip("Eb4"), 0.8, 0.024],
    [blip("Eb4"), 0.8, 0.072],
    [blip("A3"), 0.9, 0.096],
  );
});

// It has chosen where to land: a sour double call that stands above the crowd.
sound("jump_mark", 0.3, -22, "Sharp sour double call, the second one flickering", () => {
  const flicker = (t) => (t % 0.03 < 0.018 ? 1 : 0.15) * fall(0.075)(t);
  return room(mix(
    [touch(0.002, 2200), 0.5],
    [growl(0.06, note("Bb4"), gate(0.045, 0.002), 2600), 0.8],
    [growl(0.2, note("E5"), flicker, 2800), 1, 0.075],
    [osc(0.2, note("E5"), fall(0.06)), 0.4, 0.075],
  ), 0.12, 0.09);
});

// And there it is.
sound("jump", 0.2, -24, "Gritty landing thump that drops a sour step", () =>
  room(mix(
    [touch(0.004, 1300), 0.5],
    [boom(300, 118, 0.02, 0.014), 0.55],
    [growl(0.03, note("E4"), gate(0.03, 0.002), 2200), 0.9],
    [growl(0.14, note("Bb3"), fall(0.026), 1900), 1, 0.03],
  ), 0.12, 0.08));

// "kill" for something heavy: it cracks, holds for a moment, then all of it comes down.
sound("kill_big", 0.45, -18, "Heavy crack, then a big body crumbles down", () =>
  room(mix(
    [touch(0.004, 1100), 0.5],
    [boom(260, 105, 0.025, 0.015), 0.7],
    [touch(0.006, 800), 0.5, 0.07],
    [boom(210, 66, 0.055, 0.025), 0.9, 0.07],
    [growl(0.3, ramp(note("A2"), 55, 0.28), fall(0.08), 1300), 0.5, 0.07],
    [crumble(0.28, 18, 640, 120), 1, 0.06],
  ), 0.14, 0.14));

// Seven enemies join the input: each lands on the pile, lower and heavier, and the pile keeps humming.
sound("boss_input", 0.9, -15, "Seven drops stack up, each lower and heavier", () =>
  room(mix(...["A4", "Eb4", "D4", "A3", "Eb3", "D3", "A2"].flatMap((name, i) => {
    const when = 0.088 * i;
    const heavy = 0.4 + 0.1 * i;
    return [
      [touch(0.003 + 0.0006 * i, 1900 - 170 * i), 0.7 * heavy, when],
      [boom(note(name) * 1.8, Math.max(58, note(name) / 2), 0.02 + 0.006 * i, 0.012), 0.65 * heavy, when],
      [growl(0.85 - when, note(name), (t) => fall(0.03)(t) + 0.3 * fall(0.16)(t), 2400), 0.9 * heavy, when],
    ];
  })), 0.16, 0.25));

// ---------- Stage 3: Linear Algebra ----------

// Everything lands on one line: noise and tones from all sides are squeezed flat until one pure note is left.
sound("projection", 0.35, -22, "Scattered hiss and tones flatten into one pure note", () => {
  const line = note("D5");
  const sides = [-15, -10, -6, -3, 4, 7, 11, 16];
  return room(mix(
    [touch(0.002, 1900), 0.6],
    [filter(noise(0.1, gate(0.095, 0.002)), "band", line, ramp(0.6, 40, 0.08)), 0.45],
    ...sides.map((far, i) =>
      [osc(0.1, (t) => line * 2 ** ((far / 12) * Math.max(0, 1 - t / (0.05 + 0.004 * i))), gate(0.09, 0.002)), 0.17]),
    [struck([[line / 2, 1, 0.012], [line * 2, 0.3, 0.006]]), 0.4, 0.078],
    [osc(0.25, line, fall(0.04, 0.003)), 0.8, 0.078],
  ), 0.12, 0.1);
});

// A row of small switches turns over together and points the other way.
sound("transform", 0.35, -22, "Row of tiny switches flips over as one", () =>
  room(mix(
    ...[0, 1, 2, 3, 4, 5].map((i) => [key(0.62, 0.003), 0.8 - 0.04 * i, 0.0085 * i]),
    [filter(noise(0.06, swell(0.055, 1)), "band", ramp(1700, 700, 0.06), 2.5), 0.25],
    [key(1.25, 0.003), 0.9, 0.06],
    [bell(note("G4"), 0.03, 0.9, 0.0015), 0.55, 0.062],
    [bell(note("D4"), 0.034, 0.7, 0.0015), 0.55, 0.062],
  ), 0.12, 0.1));

// Twice the size is twice the pitch: the same tone answers one octave up, and fuller.
sound("scale", 0.3, -22, "Small tone answered by itself, an octave higher and bigger", () => {
  const tone = (pitch, decay) => struck([[pitch, 1, decay], [pitch * 2, 0.45, decay * 0.6], [pitch * 3, 0.2, decay * 0.4]]);
  return room(mix(
    [key(0.7, 0.003), 0.5],
    [tone(note("A3"), 0.02), 0.65],
    [key(1.4, 0.003), 0.7, 0.062],
    [tone(note("A4"), 0.036), 0.95, 0.062],
    [tone(note("A4") * 1.005, 0.036), 0.5, 0.062],
    [boom(200, note("A2"), 0.02), 0.35, 0.062],
  ), 0.14, 0.12);
});

// The two arrows of the vector puzzle: a is a plucked string, b is bowed glass.
// They are a fifth apart, so they sound good together in any order.
const ARROW_A = note("A4");
const ARROW_B = note("E5");

const pluck = (pitch, decay = 0.075) => mix(
  [touch(0.002, 1800), 0.3],
  [struck([1, 2, 3, 4, 5].map((k) => [pitch * k, 0.75 ** (k - 1) / k ** 0.5, decay / k])), 1],
  [struck([[pitch / 2, 1, decay * 0.5]]), 0.3],
);

function bow(pitch, hold = 0.09) {
  const level = (t) => gate(hold, 0.022)(t) * 0.5 + 0.5 * fall(hold * 0.8, 0.022)(t);
  const part = (k) => osc(hold * 4, (t) => at(pitch, t) * k * (1 + 0.003 * Math.sin(2 * Math.PI * 6 * t)), level);
  return mix(
    [part(1), 1],
    [part(1.004), 0.6],
    [part(2), 0.16],
    [part(2.76), 0.2],
    [filter(noise(hold * 2, level), "band", (t) => at(pitch, t) * 2, 12), 0.13],
    [struck([[at(pitch, 0) * 2, 1, 0.006]]), 0.12],
  );
}

sound("puzzle_a", 0.35, -20, "Calm round plucked note", () => room(pluck(ARROW_A), 0.2, 0.2));

sound("puzzle_b", 0.35, -20, "Calm glassy bowed note, a fifth higher", () => room(bow(ARROW_B), 0.2, 0.2));

// The linear combination: a, then b, then a + b, and the target opens.
sound("puzzle_solve", 1.4, -16, "Both arrow notes, then together, opening into a chord", () =>
  room(mix(
    [pluck(ARROW_A), 0.75],
    [bow(ARROW_B), 0.7, 0.16],
    [pluck(ARROW_A), 0.75, 0.34],
    [bow(ARROW_B), 0.7, 0.34],
    [key(1.3), 0.3, 0.52],
    ...["C4", "G4", "C5", "G5"].map((name, i) => [pluck(note(name), 0.3), 0.55 - 0.05 * i, 0.52 + 0.012 * i]),
    [bow(ARROW_B, 0.32), 0.55, 0.53],
    [bell(note("C6"), 0.18, 0.5), 0.22, 0.6],
  ), 0.28, 0.7));

// Three rows of three lamps light up, and the two arrow notes stay in the air.
sound("puzzle_open", 0.9, -18, "Rows of soft lamps light up and keep glowing", () => {
  const rows = [["A4", "C5", "E5"], ["C5", "E5", "G5"], ["E5", "G5", "A5"]];
  return room(mix(
    ...rows.flatMap((row, i) => row.map((name, j) =>
      [glass(note(name), 0.035), 0.5 + 0.06 * i, 0.12 * i + 0.028 * j])),
    ...rows.map((_, i) => [key(1.1, 0.005), 0.25, 0.12 * i]),
    [bell(ARROW_A, 0.13, 0.5), 0.75, 0.36],
    [bell(ARROW_B, 0.13, 0.5), 0.6, 0.36],
  ), 0.3, 0.5);
});

// Arrow b asks to be fetched: the call stops one step before it would feel finished.
sound("arrow_new", 0.8, -18, "Curious glassy call that ends like a question", () =>
  room(mix(
    [touch(0.002, 1800), 0.25],
    [bow(ARROW_B, 0.07), 0.75],
    [bow(note("D5"), 0.07), 0.65, 0.13],
    [bow(note("G5"), 0.15), 0.85, 0.28],
  ), 0.28, 0.45));

// Picked up: b's note swings like a compass needle and settles.
sound("arrow_take", 0.5, -19, "Key snap, glassy note swings and settles", () => {
  const needle = (t) => ARROW_B * (1 - 0.16 * Math.exp(-t / 0.05) * Math.cos(2 * Math.PI * 9 * t));
  return room(mix(
    [key(1.1), 0.6],
    [bow(needle, 0.13), 0.85, 0.01],
    [pluck(ARROW_A, 0.05), 0.3, 0.15],
  ), 0.22, 0.25);
});

// One buzz, then the same buzz twice at once with weight under it. Nothing moves apart, it only gets heavier.
sound("double_up", 0.3, -25, "One soft buzz comes back doubled and heavier", () => {
  const hum = (name, hold) => growl(hold * 3, note(name), fall(hold), 1700);
  return room(mix(
    [touch(0.003, 900), 0.25],
    [hum("A3", 0.022), 0.5],
    [struck([[140, 1, 0.02], [310, 0.9, 0.014], [620, 0.4, 0.008]]), 0.5, 0.09],
    [hum("A3", 0.055), 0.95, 0.09],
    [hum("A2", 0.055), 0.7, 0.09],
  ), 0.1, 0.08);
});

// It has aimed, and from here it only gets faster: one straight climb with no wobble.
sound("charge", 0.5, -25, "Low engine rush climbing steadily in one line", () => {
  const climb = ramp(note("A2"), note("Bb3"), 0.5);
  let turn = 0;
  const engine = draw(0.5, (t) => {
    turn += ramp(16, 52, 0.5)(t) / RATE;
    return (0.35 + 0.65 * swell(0.42, 1.2)(t)) * (1 - 0.55 * (turn % 1));
  });
  return mix(
    [touch(0.004, 900), 0.3],
    [growl(0.5, climb, (t) => engine[Math.round(t * RATE)], ramp(500, 1700, 0.5)), 1],
    [filter(noise(0.5, swell(0.45, 1.5)), "band", ramp(350, 1500, 0.5), 2), 0.3],
  );
});

// Everything is about to be flattened: a wide cluster closes in on one pitch, with faster and faster knocks.
// It lasts exactly as long as the player has to get off the line.
const FLAT = note("A3");

sound("squash_warn", 1.4, -17, "Wide buzzing cluster squeezed tighter towards one pitch", () => {
  const squeeze = (far) => (t) => FLAT * 2 ** (far * (1 - t / 1.4));
  const press = (t) => 0.4 + 0.6 * swell(1.38, 1.6)(t);
  const cluster = mix(...[-1.9, -1.2, -0.6, 0.45, 0.9, 1.4, 1.9].map((far) => [osc(1.4, squeeze(far), press, drum), 0.5]));
  const knocks = [0, 0.35, 0.65, 0.9, 1.08, 1.2, 1.28, 1.34];
  return mix(
    [filter(crush(warm(cluster, 1), 4, 14), "low", ramp(1300, 2800, 1.4), 1), 0.75],
    [filter(osc(1.4, FLAT, swell(1.38, 3), buzz), "low", 2400), 0.45],
    ...knocks.map((when, i) => [struck([[note("Eb3"), 1, 0.02], [410, 0.7, 0.012], [900, 0.3, 0.006]]), 0.55 + 0.05 * i, when]),
  );
}, 0.012);

// Flattened: one slab of sound on one pitch, with no fall, no spread and hardly any room.
sound("squash", 0.9, -14, "Huge dry slam crushed into one flat note", () => {
  const flat = (k) => osc(0.9, FLAT * k, 1, buzz);
  const tone = crush(warm(mix([flat(0.5), 1], [flat(0.25), 0.7], [flat(1), 0.7]), 2), 5, 7);
  const press = (t) => 0.5 * gate(0.32, 0.04)(t) + 0.5 * fall(0.16)(t);
  const slab = tone.map((x, i) => x * press(i / RATE));
  return room(mix(
    [touch(0.007, 1300), 0.7],
    [boom(130, FLAT / 4, 0.11, 0.01), 0.7],
    [warm(filter(noise(0.4, fall(0.045, 0.002)), "low", 1500, 1), 2.5), 0.6],
    [filter(slab, "low", glide(2600, 700, 0.2), 1), 1],
  ), 0.08, 0.1);
});

// ---------- Stage 4: Calculus ----------

// All the damage so far, added up: tiny grains pour together, closer and closer, into one round burst.
sound("integral", 0.5, -19, "Tiny grains pour together into one round deep burst", () =>
  room(mix(
    [touch(0.002, 1700), 0.3],
    ...Array.from({ length: 24 }, (_, i) => {
      const way = i / 24;
      const pitch = ramp(900, 260, 1)(way) * (0.85 + 0.3 * dice());
      return [struck([[pitch, 1, 0.005], [pitch / 2, 0.5, 0.006]]), 0.3 + 0.3 * way, 0.06 * way ** 0.6];
    }),
    [boom(220, 74, 0.06, 0.03), 0.65, 0.062],
    [bell(note("A2"), 0.08, 1.2, 0.006), 0.5, 0.062],
    [bell(note("E3"), 0.08, 1, 0.006), 0.6, 0.062],
    [bell(note("A3"), 0.075, 0.9, 0.006), 0.7, 0.062],
    [bell(note("E4"), 0.05, 0.6, 0.006), 0.4, 0.062],
    [filter(noise(0.3, fall(0.05, 0.008)), "low", glide(1300, 260, 0.05), 0.8), 0.45, 0.062],
  ), 0.2, 0.3));

// Every term added brings the guess closer: above, below, just above, exact.
sound("taylor_series", 0.35, -22, "Four key hits missing a note less each time", () => {
  const target = note("D5");
  return room(mix(...[9, -5, 2, 0].flatMap((miss, i) => {
    const pitch = target * 2 ** (miss / 12);
    const last = i === 3;
    return [
      [key(0.9, 0.003), 0.5, i * 0.031],
      [struck([[pitch, 1, last ? 0.035 : 0.01], [pitch * 2, 0.25, 0.007], [pitch / 2, 0.3, 0.01]]), 0.85, i * 0.031],
    ];
  })), 0.12, 0.1);
});

// Each tick covers part of what is left, so the ticks crowd against the boundary and never touch it.
sound("limit", 0.5, -22, "Ever smaller ticks creeping up to a thin steady line", () => {
  const boundary = note("A5");
  return room(mix(
    [osc(0.42, boundary, gate(0.42, 0.03)), 0.07],
    ...Array.from({ length: 11 }, (_, i) => {
      const pitch = boundary * 2 ** (-1.6 * 0.68 ** i);
      return [mix(
        [touch(0.0015, 2000), 0.5],
        [struck([[pitch, 1, 0.011], [pitch / 2, 0.45, 0.01], [pitch * 2.4, 0.15, 0.004]]), 1],
      ), 0.73 ** i, i * 0.038];
    }),
  ), 0.12, 0.1);
});

// A quick glance along the player's path: a curved slide goes straight, and a dot appears further ahead.
sound("aim", 0.3, -23, "Soft buzz slides up and points to a tick ahead", () => {
  const curve = (t) => note("A3") * 2 ** (0.55 * Math.min(1, t / 0.13) ** 2);
  return room(mix(
    [touch(0.002, 1500), 0.35],
    [growl(0.15, curve, (t) => gate(0.14, 0.006)(t) * (0.6 + 0.4 * swell(0.12)(t)), ramp(1200, 2200, 0.14)), 0.8],
    [osc(0.15, (t) => curve(t) * 2, gate(0.14, 0.01)), 0.25],
    [touch(0.002, 2000), 0.35, 0.185],
    [growl(0.07, note("Bb4"), fall(0.018), 2200), 0.75, 0.185],
  ), 0.12, 0.09);
});

// One step bigger. Several swell at once, so it stays low, smooth and small.
sound("grow", 0.25, -29, "Small low swell rising by half a step", () =>
  mix(
    [touch(0.004, 600), 0.12],
    [filter(osc(0.25, ramp(note("E3"), note("F3"), 0.09), (t) => 0.12 + 0.88 * swell(0.08, 1.5)(t) * fall(0.05, 0.08)(t), drum), "low", 900), 1],
    [growl(0.25, ramp(note("A3"), note("Bb3"), 0.09), (t) => swell(0.08, 1.5)(t) * fall(0.04, 0.08)(t), 900), 0.5],
  ));

// One of the shots of "boss_burst", on its own and much lighter.
sound("enemy_shoot", 0.2, -24, "One light electric zap leaving", () =>
  room(mix(
    [touch(0.003, 1300), 0.25],
    [boom(300, 130, 0.012, 0.012), 0.15],
    [growl(0.16, glide(720, 235, 0.045), (t) => 0.6 * gate(0.075, 0.003)(t) + 0.4 * fall(0.045)(t), 2700), 0.95],
    [arc(0.1, fall(0.03), 500, 2100), 0.35],
  ), 0.12, 0.09));

// ---------- The Divergence boss ----------

// One term of the boss's sum: a single crushed tone, so that several at once can be told apart.
function term(seconds, pitch, level, cutoff = 2400) {
  const tone = crush(osc(seconds, pitch, 1, drum), 4, 10);
  return filter(tone.map((x, i) => x * at(level, i / RATE)), "low", cutoff);
}

// Six terms leave from one point, and every one drifts further from the others.
sound("terms", 0.8, -16, "Jolt, then buzzing tones fly out and drift apart", () =>
  room(mix(
    [touch(0.004, 1200), 0.4],
    [boom(230, 70, 0.045, 0.025), 0.6],
    ...[0.9, -0.8, 0.55, -0.45, 1.3, 0.2].map((drift, i) =>
      [term(0.6, (t) => note("Bb3") * 2 ** (drift * Math.min(1, t / 0.45) ** 0.8), fall(0.16)), 0.7 - 0.04 * i, 0.04 * i]),
    [filter(noise(0.5, fall(0.12, 0.02)), "band", ramp(700, 2000, 0.4), 1.5), 0.2],
  ), 0.2, 0.3));

// Caught: one A and its octaves. The game plays it up to twice as fast, so it has few highs of its own.
sound("term_catch", 0.35, -18, "Bright clean bell with a crisp key snap", () =>
  room(mix(
    [key(0.95, 0.004), 0.6],
    [bell(note("A5"), 0.055, 0.7, 0.0015), 0.95, 0.004],
    [struck([[note("A4"), 1, 0.04], [note("A6"), 0.25, 0.014]]), 0.4, 0.004],
  ), 0.16, 0.14));

// The missed terms come back: one, then two, then four, each lurch bigger and less steady.
sound("terms_add", 0.8, -16, "Lurching buzz doubles and doubles again, unsteady and heavier", () => {
  const lurches = [["A3"], ["A3", "Eb4"], ["A3", "Eb4", "Bb3", "D3"]];
  return room(mix(...lurches.flatMap((names, i) => {
    const when = [0, 0.17, 0.36][i];
    const lurch = (t) => 1 + 0.1 * Math.exp(-t / 0.03) + 0.02 * (i + 1) * Math.sin(2 * Math.PI * 7 * t);
    return [
      [touch(0.003 + 0.002 * i, 1300 - 200 * i), 0.25 + 0.1 * i, when],
      [boom(200 - 25 * i, 85 - 10 * i, 0.03 + 0.02 * i), 0.3 + 0.1 * i, when],
      ...names.map((name, j) =>
        [term(0.42, (t) => note(name) * lurch(t), fall(0.05 + 0.03 * i)), 0.5 + 0.05 * i, when + 0.022 * j]),
    ];
  })), 0.18, 0.25);
});

// Guesses from both sides close in on A and turn from buzz to bell, until the sum rests on one value.
sound("converge", 1.6, -14, "Scattered tones close in, then a deep restful chord", () => {
  const home = note("A4");
  const misses = [15, -12, 9, -7, 5, -3, 2, -1];
  return room(mix(
    ...misses.flatMap((miss, i) => {
      const pitch = home * 2 ** (miss / 12), when = 0.068 * i, calm = i / 7;
      return [
        [term(0.1, pitch / 2, fall(0.022)), 0.5 * (1 - calm), when],
        [bell(pitch, 0.03 + 0.03 * calm, 1.2 - 0.6 * calm), 0.55, when],
      ];
    }),
    [key(1.3), 0.35, 0.56],
    [bell(home, 0.3, 0.7), 0.6, 0.565],
    [boom(130, note("A1"), 0.1, 0.03), 0.22, 0.7],
    ...["A2", "E3", "A3", "C4", "E4", "A4", "E5"].map((name, i) =>
      [bell(note(name), 0.42, 1, 0.012), 0.5 - 0.02 * i, 0.7 + 0.022 * i]),
  ), 0.28, 0.9);
});

// The rest was not final: the settled note splits, and its parts climb away at different speeds.
sound("diverge", 0.9, -15, "Settled note splits into buzzing voices climbing away", () => {
  const climb = (speed) => (t) => note("A3") * 2 ** (speed * Math.max(0, (t - 0.12) / 0.78) ** 1.5);
  return room(mix(
    [key(1.2, 0.004), 0.35],
    [bell(note("A4"), 0.08, 0.8), 0.6],
    ...[0.15, 0.55, 0.95, 1.4, 1.9].map((speed, i) =>
      [term(0.8, climb(speed), (t) => 0.2 + 0.8 * swell(0.5, 1.2)(t), ramp(900, 3000, 0.7)), 0.45, 0.012 * i]),
    [struck([[note("Eb3"), 1, 0.03], [420, 0.6, 0.015]]), 0.5, 0.12],
    [arc(0.8, swell(0.7), 200, 2000), 0.15],
  ), 0.16, 0.2);
});

writeFileSync(new URL("effects.json", FOLDER), JSON.stringify(made, null, 2) + "\n");
console.log(`${made.length} sounds saved`);
