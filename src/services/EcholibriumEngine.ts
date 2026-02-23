import { analyzeMood, Mood, MoodResult } from './MoodAnalyzer';
import { applyPersonality, PersonalityConfig, PERSONALITY_PRESETS, PersonalityType } from './PersonalityEngine';
import { processAudio, computeEffectiveSpeed, VoiceCustomization, DEFAULT_CUSTOMIZATION } from './AudioDSP';
import { blendMoodProfile, MOOD_PROFILES, MoodProfile } from '../utils/MoodProfiles';

export interface VoiceProfile {
  id: string;
  name: string;
  kokoroVoiceId: string;
  blendWeights?: { voiceId: string; weight: number }[];
  customization: VoiceCustomization;
  personality: PersonalityConfig;
  moodEnabled: boolean;
}

export interface SynthesisRequest {
  text: string;
  sourceApp?: string;
  senderName?: string;
  voiceProfile: VoiceProfile;
}

export interface SynthesisResult {
  originalText: string;
  processedText: string;
  mood: MoodResult;
  moodProfile: MoodProfile;
  effectiveSpeed: number;
  voiceId: string;
}

export function prepareForSynthesis(request: SynthesisRequest): SynthesisResult {
  const { text, sourceApp, senderName, voiceProfile } = request;

  const mood = analyzeMood(text, sourceApp, senderName);

  let moodProfile: MoodProfile;
  if (voiceProfile.moodEnabled && mood.mood !== 'neutral') {
    moodProfile = blendMoodProfile(mood.mood, mood.intensity);
  } else {
    moodProfile = MOOD_PROFILES.neutral;
  }

  const processedText = applyPersonality(text, voiceProfile.personality);

  const effectiveSpeed = computeEffectiveSpeed(
    voiceProfile.customization.speed, moodProfile,
  );

  return {
    originalText: text,
    processedText,
    mood,
    moodProfile,
    effectiveSpeed,
    voiceId: voiceProfile.kokoroVoiceId,
  };
}

export function postProcessAudio(
  rawSamples: Float32Array, sampleRate: number,
  customization: VoiceCustomization, moodProfile: MoodProfile,
): Float32Array {
  return processAudio(rawSamples, sampleRate, customization, moodProfile);
}

export const PRESET_VOICES: VoiceProfile[] = [
  {
    id: 'friendly-bella', name: 'Bella — Friendly',
    kokoroVoiceId: 'af_bella',
    customization: { ...DEFAULT_CUSTOMIZATION, warmth: 0.3 },
    personality: PERSONALITY_PRESETS.casual,
    moodEnabled: true,
  },
  {
    id: 'pro-michael', name: 'Michael — Professional',
    kokoroVoiceId: 'am_michael',
    customization: { ...DEFAULT_CUSTOMIZATION, presence: 0.2 },
    personality: PERSONALITY_PRESETS.professional,
    moodEnabled: true,
  },
  {
    id: 'playful-nova', name: 'Nova — Playful',
    kokoroVoiceId: 'af_nova',
    customization: { ...DEFAULT_CUSTOMIZATION, pitchShift: 0.5, breathiness: 0.1 },
    personality: PERSONALITY_PRESETS.playful,
    moodEnabled: true,
  },
  {
    id: 'calm-river', name: 'River — Calm',
    kokoroVoiceId: 'af_river',
    customization: { ...DEFAULT_CUSTOMIZATION, speed: 0.9, warmth: 0.4, breathiness: 0.15 },
    personality: PERSONALITY_PRESETS.warm,
    moodEnabled: true,
  },
  {
    id: 'deep-fenrir', name: 'Fenrir — Deep',
    kokoroVoiceId: 'am_fenrir',
    customization: { ...DEFAULT_CUSTOMIZATION, resonance: 0.4, pitchShift: -1 },
    personality: PERSONALITY_PRESETS.formal,
    moodEnabled: true,
  },
  {
    id: 'sarcastic-puck', name: 'Puck — Sarcastic',
    kokoroVoiceId: 'am_puck',
    customization: DEFAULT_CUSTOMIZATION,
    personality: PERSONALITY_PRESETS.sarcastic,
    moodEnabled: true,
  },
  {
    id: 'british-emma', name: 'Emma — British Warm',
    kokoroVoiceId: 'bf_emma',
    customization: { ...DEFAULT_CUSTOMIZATION, warmth: 0.3 },
    personality: PERSONALITY_PRESETS.warm,
    moodEnabled: true,
  },
  {
    id: 'narrator-george', name: 'George — Narrator',
    kokoroVoiceId: 'bm_george',
    customization: { ...DEFAULT_CUSTOMIZATION, speed: 0.92, presence: 0.3 },
    personality: PERSONALITY_PRESETS.formal,
    moodEnabled: true,
  },
];

export function createCustomVoice(
  name: string, kokoroVoiceId: string,
  personalityType: PersonalityType,
  customization: Partial<VoiceCustomization> = {},
): VoiceProfile {
  return {
    id: `custom-${Date.now()}`, name, kokoroVoiceId,
    customization: { ...DEFAULT_CUSTOMIZATION, ...customization },
    personality: PERSONALITY_PRESETS[personalityType],
    moodEnabled: true,
  };
}
