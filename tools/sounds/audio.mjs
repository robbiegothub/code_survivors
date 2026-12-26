// Shared by the sound scripts: saving WAV files, and measuring them.
import { writeFileSync } from "node:fs";

export const RATE = 32000;

// Repeatable random numbers, so running a script again gives exactly the same files.
export function random(seed) {
  return () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// Samples (-1 to 1) as a 16-bit mono WAV file.
export function saveWav(path, samples) {
  const file = Buffer.alloc(44 + samples.length * 2);
  file.write("RIFF", 0);
  file.writeUInt32LE(36 + samples.length * 2, 4);
  file.write("WAVEfmt ", 8);
  file.writeUInt32LE(16, 16);
  file.writeUInt16LE(1, 20); // plain samples, no compression
  file.writeUInt16LE(1, 22); // one channel
  file.writeUInt32LE(RATE, 24);
  file.writeUInt32LE(RATE * 2, 28);
  file.writeUInt16LE(2, 32);
  file.writeUInt16LE(16, 34);
  file.write("data", 36);
  file.writeUInt32LE(samples.length * 2, 40);
  for (let i = 0; i < samples.length; i++) {
    file.writeInt16LE(Math.round(Math.max(-1, Math.min(1, samples[i])) * 32767), 44 + i * 2);
  }
  writeFileSync(path, file);
}

const decibels = (level) => +(20 * Math.log10(Math.max(level, 1e-6))).toFixed(1);

// Loudness and brightness, to compare sounds without hearing them.
// `rms` is the loudest 50 ms, which is close to how loud a short sound seems.
export function measure(samples) {
  const size = RATE / 20;
  let peak = 0, loudest = 0, crossings = 0, sum = 0;
  for (let i = 0; i < samples.length; i++) {
    peak = Math.max(peak, Math.abs(samples[i]));
    sum += samples[i];
    if (i && samples[i] >= 0 !== samples[i - 1] >= 0) crossings++;
  }
  for (let from = 0; from < samples.length; from += size / 2) {
    let power = 0;
    for (let i = from; i < Math.min(from + size, samples.length); i++) power += samples[i] ** 2;
    loudest = Math.max(loudest, Math.sqrt(power / size));
  }
  return {
    seconds: +(samples.length / RATE).toFixed(3),
    peakDb: decibels(peak),
    rmsDb: decibels(loudest),
    brightnessHz: Math.round((crossings * RATE) / (2 * samples.length)),
    offset: +(sum / samples.length).toFixed(4),
    endsAt: +Math.abs(samples[samples.length - 1]).toFixed(4),
  };
}
