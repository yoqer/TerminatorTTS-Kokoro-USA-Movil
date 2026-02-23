import { MoodProfile } from '../utils/MoodProfiles';

export interface VoiceCustomization {
  pitchShift: number;
  speed: number;
  breathiness: number;
  warmth: number;
  resonance: number;
  presence: number;
  volume: number;
}

export const DEFAULT_CUSTOMIZATION: VoiceCustomization = {
  pitchShift: 0, speed: 1.0, breathiness: 0,
  warmth: 0, resonance: 0, presence: 0, volume: 0,
};

export function processAudio(
  samples: Float32Array, sampleRate: number,
  customization: VoiceCustomization, moodProfile?: MoodProfile,
): Float32Array {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  let audio: any = new Float32Array(samples);

  const totalPitchShift = customization.pitchShift + (moodProfile?.pitchShift ?? 0);
  if (Math.abs(totalPitchShift) > 0.1) {
    audio = pitchShift(audio, totalPitchShift);
  }

  const totalBreathiness = customization.breathiness + (moodProfile?.breathiness ?? 0);
  if (totalBreathiness > 0.01) {
    audio = addBreathiness(audio, Math.min(totalBreathiness, 0.5));
  }

  const totalWarmth = customization.warmth * 3 + (moodProfile?.warmthEQ ?? 0);
  if (Math.abs(totalWarmth) > 0.1) {
    audio = applyEQ(audio, sampleRate, 300, totalWarmth, 1.5);
  }

  const totalPresence = customization.presence * 3 + (moodProfile?.presenceEQ ?? 0);
  if (Math.abs(totalPresence) > 0.1) {
    audio = applyEQ(audio, sampleRate, 3500, totalPresence, 1.5);
  }

  if (Math.abs(customization.resonance) > 0.1) {
    const freq = customization.resonance > 0 ? 150 : 500;
    const gain = Math.abs(customization.resonance) * 2;
    audio = applyEQ(audio, sampleRate, freq, gain, 2.0);
  }

  const totalVolumeDb = customization.volume + (moodProfile?.volumeShift ?? 0);
  if (Math.abs(totalVolumeDb) > 0.1) {
    audio = applyGain(audio, totalVolumeDb);
  }

  audio = normalize(audio, 0.95);
  return audio;
}

export function computeEffectiveSpeed(
  userSpeed: number, moodProfile?: MoodProfile,
): number {
  const moodMul = moodProfile?.speedMul ?? 1.0;
  return Math.max(0.5, Math.min(2.0, userSpeed * moodMul));
}

function pitchShift(samples: Float32Array, semitones: number): Float32Array {
  const ratio = Math.pow(2, semitones / 12);
  const newLength = Math.floor(samples.length / ratio);
  const output = new Float32Array(newLength);
  for (let i = 0; i < newLength; i++) {
    const srcIdx = i * ratio;
    const idx = Math.floor(srcIdx);
    const frac = srcIdx - idx;
    if (idx + 1 < samples.length) {
      output[i] = samples[idx] * (1 - frac) + samples[idx + 1] * frac;
    } else if (idx < samples.length) {
      output[i] = samples[idx];
    }
  }
  return output;
}

function addBreathiness(samples: Float32Array, amount: number): Float32Array {
  const output = new Float32Array(samples.length);
  let noiseState = 0;
  for (let i = 0; i < samples.length; i++) {
    const white = (Math.random() * 2 - 1) * amount;
    noiseState = noiseState * 0.98 + white * 0.02;
    const noise = noiseState * 8;
    const envelope = Math.abs(samples[i]);
    output[i] = samples[i] + noise * Math.min(envelope * 3, 1);
  }
  return output;
}

function applyEQ(
  samples: Float32Array, sampleRate: number,
  freq: number, gainDb: number, q: number,
): Float32Array {
  const output = new Float32Array(samples.length);
  const A = Math.pow(10, gainDb / 40);
  const w0 = (2 * Math.PI * freq) / sampleRate;
  const alpha = Math.sin(w0) / (2 * q);
  const b0 = 1 + alpha * A;
  const b1 = -2 * Math.cos(w0);
  const b2 = 1 - alpha * A;
  const a0 = 1 + alpha / A;
  const a1 = -2 * Math.cos(w0);
  const a2 = 1 - alpha / A;
  const nb0 = b0/a0, nb1 = b1/a0, nb2 = b2/a0;
  const na1 = a1/a0, na2 = a2/a0;
  let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
  for (let i = 0; i < samples.length; i++) {
    const x0 = samples[i];
    output[i] = nb0*x0 + nb1*x1 + nb2*x2 - na1*y1 - na2*y2;
    x2 = x1; x1 = x0; y2 = y1; y1 = output[i];
  }
  return output;
}

function applyGain(samples: Float32Array, gainDb: number): Float32Array {
  const multiplier = Math.pow(10, gainDb / 20);
  const output = new Float32Array(samples.length);
  for (let i = 0; i < samples.length; i++) output[i] = samples[i] * multiplier;
  return output;
}

function normalize(samples: Float32Array, targetPeak: number): Float32Array {
  let maxAbs = 0;
  for (let i = 0; i < samples.length; i++) {
    const abs = Math.abs(samples[i]);
    if (abs > maxAbs) maxAbs = abs;
  }
  if (maxAbs === 0 || maxAbs <= targetPeak) return samples;
  const scale = targetPeak / maxAbs;
  const output = new Float32Array(samples.length);
  for (let i = 0; i < samples.length; i++) output[i] = samples[i] * scale;
  return output;
}
