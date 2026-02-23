import { Mood } from '../services/MoodAnalyzer';

export interface MoodProfile {
  name: string;
  description: string;
  speedMul: number;
  pitchShift: number;
  breathiness: number;
  warmthEQ: number;
  presenceEQ: number;
  volumeShift: number;
  pauseMul: number;
  pitchVariation: number;
}

export const MOOD_PROFILES: Record<Mood, MoodProfile> = {
  joyful: {
    name: 'Joyful',
    description: 'Faster, higher pitch, more melodic, energetic',
    speedMul: 1.15, pitchShift: 1.5, breathiness: -0.05,
    warmthEQ: 1.0, presenceEQ: 2.0, volumeShift: 1.5,
    pauseMul: 0.7, pitchVariation: 1.4,
  },
  urgent: {
    name: 'Urgent',
    description: 'Much faster, sharp, loud, minimal pauses',
    speedMul: 1.25, pitchShift: 2.0, breathiness: -0.1,
    warmthEQ: -1.0, presenceEQ: 3.0, volumeShift: 2.5,
    pauseMul: 0.4, pitchVariation: 0.8,
  },
  warm: {
    name: 'Warm',
    description: 'Slightly slower, soft, breathy, intimate',
    speedMul: 0.92, pitchShift: -0.5, breathiness: 0.15,
    warmthEQ: 2.5, presenceEQ: -0.5, volumeShift: -1.0,
    pauseMul: 1.2, pitchVariation: 1.1,
  },
  sad: {
    name: 'Sad',
    description: 'Slower, lower pitch, flat, quiet, more pauses',
    speedMul: 0.82, pitchShift: -1.5, breathiness: 0.1,
    warmthEQ: 0.5, presenceEQ: -1.5, volumeShift: -2.0,
    pauseMul: 1.5, pitchVariation: 0.6,
  },
  formal: {
    name: 'Formal',
    description: 'Measured pace, even pitch, clear articulation',
    speedMul: 0.95, pitchShift: 0, breathiness: -0.05,
    warmthEQ: 0, presenceEQ: 1.0, volumeShift: 0,
    pauseMul: 1.1, pitchVariation: 0.8,
  },
  casual: {
    name: 'Casual',
    description: 'Relaxed pace, natural variation',
    speedMul: 1.02, pitchShift: 0, breathiness: 0.05,
    warmthEQ: 1.0, presenceEQ: 0, volumeShift: -0.5,
    pauseMul: 0.9, pitchVariation: 1.2,
  },
  sarcastic: {
    name: 'Sarcastic',
    description: 'Flat delivery, deliberate pauses',
    speedMul: 0.93, pitchShift: 0, breathiness: 0,
    warmthEQ: -0.5, presenceEQ: 0.5, volumeShift: 0,
    pauseMul: 1.3, pitchVariation: 0.5,
  },
  neutral: {
    name: 'Neutral',
    description: 'No mood modulation applied',
    speedMul: 1.0, pitchShift: 0, breathiness: 0,
    warmthEQ: 0, presenceEQ: 0, volumeShift: 0,
    pauseMul: 1.0, pitchVariation: 1.0,
  },
};

export function blendMoodProfile(mood: Mood, intensity: number): MoodProfile {
  const profile = MOOD_PROFILES[mood];
  const neutral = MOOD_PROFILES.neutral;
  const t = Math.max(0, Math.min(1, intensity));

  return {
    name: profile.name,
    description: profile.description,
    speedMul: neutral.speedMul + (profile.speedMul - neutral.speedMul) * t,
    pitchShift: neutral.pitchShift + (profile.pitchShift - neutral.pitchShift) * t,
    breathiness: neutral.breathiness + (profile.breathiness - neutral.breathiness) * t,
    warmthEQ: neutral.warmthEQ + (profile.warmthEQ - neutral.warmthEQ) * t,
    presenceEQ: neutral.presenceEQ + (profile.presenceEQ - neutral.presenceEQ) * t,
    volumeShift: neutral.volumeShift + (profile.volumeShift - neutral.volumeShift) * t,
    pauseMul: neutral.pauseMul + (profile.pauseMul - neutral.pauseMul) * t,
    pitchVariation: neutral.pitchVariation + (profile.pitchVariation - neutral.pitchVariation) * t,
  };
}
