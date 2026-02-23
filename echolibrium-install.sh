#!/bin/bash
# ═══════════════════════════════════════════════════════════════
# ECHOLIBRIUM — One-shot integration script
# Paste this entire thing into your Codespaces terminal.
# ═══════════════════════════════════════════════════════════════

set -e
echo "🎙️  ECHOLIBRIUM — Installing..."

# ── Step 1: Create folders ──
echo "📁 Creating directories..."
mkdir -p src/services src/utils src/config

# ── Step 2: MoodAnalyzer.ts ──
echo "📝 Creating MoodAnalyzer..."
cat > src/services/MoodAnalyzer.ts << 'ENDOFFILE'
export type Mood =
  | 'joyful'
  | 'urgent'
  | 'warm'
  | 'sad'
  | 'formal'
  | 'casual'
  | 'sarcastic'
  | 'neutral';

export interface MoodResult {
  mood: Mood;
  confidence: number;
  intensity: number;
  signals: string[];
}

const PATTERNS: Record<Mood, { words: string[]; punctuation?: RegExp; weight: number }> = {
  joyful: {
    words: [
      'congratulations', 'congrats', 'accepted', 'won', 'amazing',
      'awesome', 'great news', 'excited', 'happy', 'love', 'perfect',
      'fantastic', 'excellent', 'celebrate', 'yay', 'woohoo', 'omg',
      'incredible', 'promotion', 'engaged', 'pregnant', 'birthday',
      'graduated', 'passed', 'hired',
    ],
    punctuation: /!{2,}|!!|\b[A-Z]{3,}\b/,
    weight: 1.0,
  },
  urgent: {
    words: [
      'urgent', 'asap', 'immediately', 'emergency', 'now', 'hurry',
      'deadline', 'expires', 'last chance', 'warning', 'alert',
      'critical', 'departing', 'departs', 'minutes left', 'overdue',
      'running late', 'cancelled', 'delayed', 'gate change',
    ],
    punctuation: /!{3,}/,
    weight: 1.2,
  },
  warm: {
    words: [
      'thinking of you', 'miss you', 'love you', 'take care',
      'hope you', 'good morning', 'good night', 'sweet dreams',
      'proud of you', 'thank you', 'grateful', 'appreciate',
      'hugs', 'xoxo', 'sending love', 'get well',
    ],
    weight: 0.9,
  },
  sad: {
    words: [
      'sorry', 'unfortunately', 'cancelled', 'passed away', 'died',
      'lost', 'rejected', 'denied', 'failed', 'bad news',
      'condolences', 'sympathy', 'farewell', 'goodbye', 'regret',
      'disappointed', 'broken',
    ],
    weight: 0.8,
  },
  formal: {
    words: [
      'submitted', 'approved', 'regarding', 'attached', 'scheduled',
      'quarterly', 'report', 'meeting', 'agenda', 'compliance',
      'invoice', 'statement', 'confirmation', 'reservation',
      'appointment', 'reminder',
    ],
    weight: 0.6,
  },
  casual: {
    words: [
      'lol', 'haha', 'omw', 'brb', 'btw', 'tbh', 'ngl', 'imo',
      'gonna', 'wanna', 'gotta', 'yo', 'hey', 'sup', 'dude',
      'bro', 'lmao', 'rofl', 'ikr', 'fr',
    ],
    punctuation: /^[a-z]|\.{3}/,
    weight: 0.7,
  },
  sarcastic: {
    words: [
      'oh great', 'wonderful', 'fantastic', 'just what i needed',
      'how lovely', 'of course', 'naturally', 'surprise surprise',
      'who would have thought', 'shocking',
    ],
    weight: 0.5,
  },
  neutral: {
    words: [],
    weight: 0.3,
  },
};

const APP_MOOD_BIAS: Record<string, Mood> = {
  'com.whatsapp': 'casual',
  'org.telegram.messenger': 'casual',
  'com.facebook.orca': 'casual',
  'com.discord': 'casual',
  'com.snapchat.android': 'casual',
  'com.google.android.gm': 'formal',
  'com.microsoft.office.outlook': 'formal',
  'com.slack': 'formal',
  'com.google.android.calendar': 'formal',
  'com.google.android.apps.magazines': 'neutral',
  'com.ubercab': 'neutral',
  'com.amazon.mShop.android.shopping': 'neutral',
};

export function analyzeMood(
  text: string,
  sourceApp?: string,
  _senderName?: string,
): MoodResult {
  const lower = text.toLowerCase();
  const signals: string[] = [];
  const scores: Record<Mood, number> = {
    joyful: 0, urgent: 0, warm: 0, sad: 0,
    formal: 0, casual: 0, sarcastic: 0, neutral: 0.1,
  };

  for (const [mood, pattern] of Object.entries(PATTERNS) as [Mood, typeof PATTERNS[Mood]][]) {
    for (const word of pattern.words) {
      if (lower.includes(word)) {
        scores[mood] += pattern.weight;
        signals.push(`"${word}" -> ${mood}`);
      }
    }
    if (pattern.punctuation && pattern.punctuation.test(text)) {
      scores[mood] += 0.3;
      signals.push(`punctuation -> ${mood}`);
    }
  }

  if (sourceApp && APP_MOOD_BIAS[sourceApp]) {
    const biased = APP_MOOD_BIAS[sourceApp];
    scores[biased] += 0.4;
    signals.push(`app:${sourceApp} -> ${biased}`);
  }

  if (/[\u2764\uFE0F\u{1F495}\u{1F496}\u{1F60D}\u{1F970}]/u.test(text)) { scores.warm += 0.5; signals.push('love emoji -> warm'); }
  if (/[\u{1F622}\u{1F62D}\u{1F494}\u{1F61E}]/u.test(text)) { scores.sad += 0.5; signals.push('sad emoji -> sad'); }
  if (/[\u{1F389}\u{1F973}\u{1F38A}\u{1F3C6}\u2728]/u.test(text)) { scores.joyful += 0.5; signals.push('celebration emoji -> joyful'); }
  if (/[\u{1F525}\u26A1\u{1F6A8}\u23F0]/u.test(text)) { scores.urgent += 0.4; signals.push('urgency emoji -> urgent'); }

  const capsWords = text.match(/\b[A-Z]{3,}\b/g);
  if (capsWords && capsWords.length >= 2) {
    scores.urgent += 0.3;
    scores.joyful += 0.2;
    signals.push('CAPS -> urgency/excitement');
  }

  const exclamations = (text.match(/!/g) || []).length;
  if (exclamations >= 3) {
    scores.joyful += 0.3;
    signals.push('multiple ! -> joyful');
  } else if (exclamations === 0 && text.length > 50) {
    scores.formal += 0.2;
    signals.push('no ! in long text -> formal');
  }

  let bestMood: Mood = 'neutral';
  let bestScore = 0;
  let totalScore = 0;

  for (const [mood, score] of Object.entries(scores) as [Mood, number][]) {
    totalScore += score;
    if (score > bestScore) {
      bestScore = score;
      bestMood = mood;
    }
  }

  const confidence = totalScore > 0 ? Math.min(bestScore / totalScore, 1) : 0;
  const intensity = Math.min(signals.length / 5, 1);

  return { mood: bestMood, confidence, intensity, signals };
}
ENDOFFILE

# ── Step 3: MoodProfiles.ts ──
echo "📝 Creating MoodProfiles..."
cat > src/utils/MoodProfiles.ts << 'ENDOFFILE'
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
ENDOFFILE

# ── Step 4: PersonalityEngine.ts ──
echo "📝 Creating PersonalityEngine..."
cat > src/services/PersonalityEngine.ts << 'ENDOFFILE'
export type PersonalityType =
  | 'neutral' | 'casual' | 'playful' | 'formal'
  | 'warm' | 'sarcastic' | 'professional';

export interface PersonalityConfig {
  type: PersonalityType;
  customGreeting?: string;
  customFillers?: string[];
  useContractions: boolean;
  verbosity: 'brief' | 'normal' | 'verbose';
  customSignoff?: string;
}

export const PERSONALITY_PRESETS: Record<PersonalityType, PersonalityConfig> = {
  neutral: { type: 'neutral', useContractions: true, verbosity: 'normal' },
  casual: { type: 'casual', customGreeting: 'Hey,', useContractions: true, verbosity: 'brief' },
  playful: { type: 'playful', customGreeting: 'Ooh,', customFillers: ['so', 'like', 'totally'], useContractions: true, verbosity: 'normal' },
  formal: { type: 'formal', useContractions: false, verbosity: 'verbose' },
  warm: { type: 'warm', customGreeting: 'Hey love,', useContractions: true, verbosity: 'normal', customSignoff: 'Take care!' },
  sarcastic: { type: 'sarcastic', customGreeting: 'Oh joy,', useContractions: true, verbosity: 'brief' },
  professional: { type: 'professional', useContractions: false, verbosity: 'normal' },
};

const PROTECTED_PATTERNS = [
  /\d{1,2}:\d{2}\s*(AM|PM|am|pm)?/g,
  /\d+/g,
  /https?:\/\/\S+/g,
  /\b[A-Z]\d{1,2}\b/g,
];

function protectFacts(text: string): { cleaned: string; facts: Map<string, string> } {
  const facts = new Map<string, string>();
  let cleaned = text;
  let counter = 0;
  for (const pattern of PROTECTED_PATTERNS) {
    cleaned = cleaned.replace(pattern, (match) => {
      const placeholder = `__FACT_${counter++}__`;
      facts.set(placeholder, match);
      return placeholder;
    });
  }
  return { cleaned, facts };
}

function restoreFacts(text: string, facts: Map<string, string>): string {
  let restored = text;
  for (const [placeholder, original] of facts) {
    restored = restored.replace(placeholder, original);
  }
  return restored;
}

const CONTRACTIONS: Record<string, string> = {
  'you are': "you're", 'it is': "it's", 'do not': "don't",
  'does not': "doesn't", 'will not': "won't", 'cannot': "can't",
  'have not': "haven't", 'has not': "hasn't", 'would not': "wouldn't",
  'should not': "shouldn't", 'is not': "isn't", 'are not': "aren't",
  'they are': "they're", 'we are': "we're", 'i am': "I'm",
  'i have': "I've", 'i will': "I'll", 'that is': "that's",
};

const EXPANSIONS: Record<string, string> = Object.fromEntries(
  Object.entries(CONTRACTIONS).map(([full, contraction]) => [contraction, full])
);

function applyContractions(text: string): string {
  let result = text;
  for (const [full, contracted] of Object.entries(CONTRACTIONS)) {
    result = result.replace(new RegExp(full, 'gi'), contracted);
  }
  return result;
}

function expandContractions(text: string): string {
  let result = text;
  for (const [contracted, full] of Object.entries(EXPANSIONS)) {
    result = result.replace(new RegExp(contracted.replace("'", "\\'"), 'gi'), full);
  }
  return result;
}

function casualize(text: string): string {
  let result = text;
  result = result.replace(/Your (.+?) has been delivered/i, 'Your $1 is here');
  result = result.replace(/has been (submitted|sent|completed)/gi, 'is done');
  result = result.replace(/Reminder:/gi, 'Heads up,');
  result = result.replace(/Please note that/gi, 'Just so you know,');
  result = result.replace(/at this time/gi, 'right now');
  result = result.replace(/in order to/gi, 'to');
  result = applyContractions(result);
  return result;
}

function playfulize(text: string): string {
  let result = casualize(text);
  result = result.replace(/Congratulations/gi, 'Oh my gosh, congrats');
  result = result.replace(/has been cancelled/gi, 'got cancelled, boo');
  result = result.replace(/New message from/gi, 'Ooh, message from');
  result = result.replace(/Reminder:/gi, 'Psst,');
  if (!result.endsWith('!') && !result.endsWith('?') && !result.endsWith('.')) {
    result += '!';
  }
  return result;
}

function formalize(text: string): string {
  let result = expandContractions(text);
  result = result.replace(/\basap\b/gi, 'as soon as possible');
  result = result.replace(/\binfo\b/gi, 'information');
  result = result.replace(/Hey,/gi, 'Attention:');
  result = result.replace(/Heads up,/gi, 'Please note:');
  return result;
}

function warmify(text: string): string {
  let result = applyContractions(text);
  result = result.replace(/Reminder:/gi, 'Just a gentle reminder,');
  result = result.replace(/has been cancelled/gi, 'unfortunately had to be cancelled');
  result = result.replace(/New message from/gi, 'You got a message from');
  return result;
}

function sarcasticize(text: string): string {
  let result = applyContractions(text);
  result = result.replace(/Congratulations/gi, 'Well well well, congratulations');
  result = result.replace(/Reminder:/gi, 'Oh, another reminder.');
  result = result.replace(/has been cancelled/gi, 'got cancelled. Shocker.');
  result = result.replace(/New message from/gi, 'Guess who texted you.');
  result = result.replace(/!{2,}/g, '.');
  return result;
}

export function applyPersonality(text: string, config: PersonalityConfig): string {
  const { cleaned, facts } = protectFacts(text);
  let result: string;
  switch (config.type) {
    case 'casual': result = casualize(cleaned); break;
    case 'playful': result = playfulize(cleaned); break;
    case 'formal': case 'professional': result = formalize(cleaned); break;
    case 'warm': result = warmify(cleaned); break;
    case 'sarcastic': result = sarcasticize(cleaned); break;
    default: result = cleaned;
  }
  if (config.verbosity === 'brief') {
    result = result.replace(/Please be advised that /gi, '');
    result = result.replace(/Please note that /gi, '');
    result = result.replace(/We would like to inform you that /gi, '');
    result = result.replace(/This is to notify you that /gi, '');
  }
  if (config.customGreeting) {
    result = `${config.customGreeting} ${result}`;
  }
  result = restoreFacts(result, facts);
  return result.trim();
}

export function previewPersonalities(text: string): Record<PersonalityType, string> {
  const result = {} as Record<PersonalityType, string>;
  for (const [type, config] of Object.entries(PERSONALITY_PRESETS)) {
    result[type as PersonalityType] = applyPersonality(text, config);
  }
  return result;
}
ENDOFFILE

# ── Step 5: AudioDSP.ts ──
echo "📝 Creating AudioDSP..."
cat > src/services/AudioDSP.ts << 'ENDOFFILE'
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
  let audio = new Float32Array(samples);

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
ENDOFFILE

# ── Step 6: VoiceBlender.ts ──
echo "📝 Creating VoiceBlender..."
cat > src/services/VoiceBlender.ts << 'ENDOFFILE'
const STYLE_DIM = 256;

export interface VoiceBlend {
  name: string;
  weights: { voiceId: string; weight: number }[];
}

export function blendVoices(
  voices: Map<string, Float32Array>,
  weights: { voiceId: string; weight: number }[],
): Float32Array {
  const totalWeight = weights.reduce((sum, w) => sum + w.weight, 0);
  const normalizedWeights = weights.map(w => ({ ...w, weight: w.weight / totalWeight }));

  const firstVoice = voices.get(normalizedWeights[0].voiceId);
  if (!firstVoice) throw new Error(`Voice not found: ${normalizedWeights[0].voiceId}`);

  const result = new Float32Array(firstVoice.length);

  for (const { voiceId, weight } of normalizedWeights) {
    const voiceData = voices.get(voiceId);
    if (!voiceData) { console.warn(`Voice ${voiceId} not found, skipping`); continue; }
    for (let i = 0; i < result.length; i++) {
      result[i] += voiceData[i] * weight;
    }
  }

  return result;
}

export function getStyleForTokenCount(
  voiceData: Float32Array, tokenCount: number,
): Float32Array {
  const maxPositions = voiceData.length / STYLE_DIM;
  const position = Math.min(tokenCount, maxPositions - 1);
  const offset = position * STYLE_DIM;
  return voiceData.slice(offset, offset + STYLE_DIM);
}

export const BLEND_PRESETS: VoiceBlend[] = [
  { name: 'Androgynous Warm', weights: [{ voiceId: 'af_bella', weight: 0.5 }, { voiceId: 'am_adam', weight: 0.5 }] },
  { name: 'Deep Feminine', weights: [{ voiceId: 'af_nicole', weight: 0.7 }, { voiceId: 'am_michael', weight: 0.3 }] },
  { name: 'Soft Masculine', weights: [{ voiceId: 'am_echo', weight: 0.6 }, { voiceId: 'af_sarah', weight: 0.4 }] },
  { name: 'Narrator', weights: [{ voiceId: 'am_fenrir', weight: 0.6 }, { voiceId: 'af_kore', weight: 0.2 }, { voiceId: 'bm_lewis', weight: 0.2 }] },
];

export function voiceSimilarity(a: Float32Array, b: Float32Array): number {
  const positions = Math.min(5, a.length / STYLE_DIM, b.length / STYLE_DIM);
  let dotProduct = 0, normA = 0, normB = 0;
  for (let pos = 0; pos < positions; pos++) {
    for (let dim = 0; dim < STYLE_DIM; dim++) {
      const idx = pos * STYLE_DIM + dim;
      const va = a[idx] || 0, vb = b[idx] || 0;
      dotProduct += va * vb; normA += va * va; normB += vb * vb;
    }
  }
  const denom = Math.sqrt(normA) * Math.sqrt(normB);
  return denom > 0 ? dotProduct / denom : 0;
}
ENDOFFILE

# ── Step 7: Voice catalog ──
echo "📝 Creating voice catalog..."
cat > src/config/voices.ts << 'ENDOFFILE'
export interface VoiceInfo {
  id: string; name: string; gender: 'female' | 'male';
  accent: 'american' | 'british'; tags: string[];
  languages: string[]; defaultPersonality: string;
}

export const VOICE_CATALOG: VoiceInfo[] = [
  { id: 'af_alloy', name: 'Alloy', gender: 'female', accent: 'american', tags: ['versatile', 'clear'], languages: ['en-us'], defaultPersonality: 'neutral' },
  { id: 'af_bella', name: 'Bella', gender: 'female', accent: 'american', tags: ['warm', 'friendly'], languages: ['en-us'], defaultPersonality: 'warm' },
  { id: 'af_heart', name: 'Heart', gender: 'female', accent: 'american', tags: ['gentle', 'caring'], languages: ['en-us'], defaultPersonality: 'warm' },
  { id: 'af_jessica', name: 'Jessica', gender: 'female', accent: 'american', tags: ['professional'], languages: ['en-us'], defaultPersonality: 'professional' },
  { id: 'af_nicole', name: 'Nicole', gender: 'female', accent: 'american', tags: ['smooth', 'narrator'], languages: ['en-us'], defaultPersonality: 'neutral' },
  { id: 'af_nova', name: 'Nova', gender: 'female', accent: 'american', tags: ['bright', 'energetic'], languages: ['en-us'], defaultPersonality: 'playful' },
  { id: 'af_river', name: 'River', gender: 'female', accent: 'american', tags: ['calm', 'soothing'], languages: ['en-us'], defaultPersonality: 'warm' },
  { id: 'af_sarah', name: 'Sarah', gender: 'female', accent: 'american', tags: ['natural', 'everyday'], languages: ['en-us'], defaultPersonality: 'casual' },
  { id: 'af_sky', name: 'Sky', gender: 'female', accent: 'american', tags: ['light', 'airy'], languages: ['en-us'], defaultPersonality: 'playful' },
  { id: 'am_adam', name: 'Adam', gender: 'male', accent: 'american', tags: ['warm', 'friendly'], languages: ['en-us'], defaultPersonality: 'casual' },
  { id: 'am_echo', name: 'Echo', gender: 'male', accent: 'american', tags: ['smooth', 'mellow'], languages: ['en-us'], defaultPersonality: 'neutral' },
  { id: 'am_eric', name: 'Eric', gender: 'male', accent: 'american', tags: ['clear', 'professional'], languages: ['en-us'], defaultPersonality: 'professional' },
  { id: 'am_fenrir', name: 'Fenrir', gender: 'male', accent: 'american', tags: ['deep', 'powerful'], languages: ['en-us'], defaultPersonality: 'formal' },
  { id: 'am_liam', name: 'Liam', gender: 'male', accent: 'american', tags: ['natural'], languages: ['en-us'], defaultPersonality: 'casual' },
  { id: 'am_michael', name: 'Michael', gender: 'male', accent: 'american', tags: ['authoritative'], languages: ['en-us'], defaultPersonality: 'formal' },
  { id: 'am_onyx', name: 'Onyx', gender: 'male', accent: 'american', tags: ['deep', 'rich'], languages: ['en-us'], defaultPersonality: 'neutral' },
  { id: 'am_puck', name: 'Puck', gender: 'male', accent: 'american', tags: ['playful', 'quirky'], languages: ['en-us'], defaultPersonality: 'playful' },
  { id: 'bf_alice', name: 'Alice', gender: 'female', accent: 'british', tags: ['refined'], languages: ['en-gb'], defaultPersonality: 'formal' },
  { id: 'bf_emma', name: 'Emma', gender: 'female', accent: 'british', tags: ['warm'], languages: ['en-gb'], defaultPersonality: 'warm' },
  { id: 'bf_isabella', name: 'Isabella', gender: 'female', accent: 'british', tags: ['sophisticated'], languages: ['en-gb'], defaultPersonality: 'neutral' },
  { id: 'bf_lily', name: 'Lily', gender: 'female', accent: 'british', tags: ['gentle'], languages: ['en-gb'], defaultPersonality: 'warm' },
  { id: 'bm_daniel', name: 'Daniel', gender: 'male', accent: 'british', tags: ['charming'], languages: ['en-gb'], defaultPersonality: 'formal' },
  { id: 'bm_fable', name: 'Fable', gender: 'male', accent: 'british', tags: ['storyteller'], languages: ['en-gb'], defaultPersonality: 'playful' },
  { id: 'bm_george', name: 'George', gender: 'male', accent: 'british', tags: ['distinguished'], languages: ['en-gb'], defaultPersonality: 'formal' },
  { id: 'bm_lewis', name: 'Lewis', gender: 'male', accent: 'british', tags: ['friendly'], languages: ['en-gb'], defaultPersonality: 'casual' },
];

export function findVoices(filters: { gender?: 'female' | 'male'; accent?: 'american' | 'british'; tags?: string[] }): VoiceInfo[] {
  return VOICE_CATALOG.filter(voice => {
    if (filters.gender && voice.gender !== filters.gender) return false;
    if (filters.accent && voice.accent !== filters.accent) return false;
    if (filters.tags) { if (!filters.tags.some(t => voice.tags.includes(t))) return false; }
    return true;
  });
}

export function getVoice(id: string): VoiceInfo | undefined {
  return VOICE_CATALOG.find(v => v.id === id);
}
ENDOFFILE

# ── Step 8: EcholibriumEngine.ts ──
echo "📝 Creating EcholibriumEngine..."
cat > src/services/EcholibriumEngine.ts << 'ENDOFFILE'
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
ENDOFFILE

# ── Step 9: EcholibriumBridge.ts ──
echo "📝 Creating EcholibriumBridge..."
cat > src/services/EcholibriumBridge.ts << 'ENDOFFILE'
import KokoroOnnx from '../../kokoro/kokoroOnnx';
import { getVoiceData } from '../../kokoro/voices';
import {
  prepareForSynthesis,
  postProcessAudio,
  VoiceProfile,
  PRESET_VOICES,
  SynthesisResult,
} from './EcholibriumEngine';
import { blendVoices } from './VoiceBlender';
import { Audio } from 'expo-av';

export interface PlaybackResult {
  sound: Audio.Sound;
  synthesis: SynthesisResult;
  tokensPerSecond: number;
  processingTimeMs: number;
}

export async function speakNotification(
  text: string,
  voiceProfile: VoiceProfile,
  sourceApp?: string,
): Promise<PlaybackResult> {
  const startTime = Date.now();

  const synthesis = prepareForSynthesis({ text, sourceApp, voiceProfile });

  let customStyleData: Float32Array | null = null;

  if (voiceProfile.blendWeights && voiceProfile.blendWeights.length > 1) {
    try {
      const voiceDataMap = new Map<string, Float32Array>();
      for (const { voiceId } of voiceProfile.blendWeights) {
        await KokoroOnnx.downloadVoice(voiceId);
        const data = await getVoiceData(voiceId);
        voiceDataMap.set(voiceId, data);
      }
      customStyleData = blendVoices(voiceDataMap, voiceProfile.blendWeights);
    } catch (err) {
      console.warn('Voice blending failed, falling back to base voice:', err);
      customStyleData = null;
    }
  }

  const raw = await KokoroOnnx.synthesizeRaw(
    synthesis.processedText,
    synthesis.voiceId,
    synthesis.effectiveSpeed,
    customStyleData,
  );

  const processedAudio = postProcessAudio(
    raw.waveform, raw.sampleRate,
    voiceProfile.customization, synthesis.moodProfile,
  );

  const sound = await KokoroOnnx.playProcessedAudio(processedAudio);

  const processingTimeMs = Date.now() - startTime;

  console.log(`[Echolibrium] "${text.substring(0, 40)}..." mood:${synthesis.mood.mood} speed:${synthesis.effectiveSpeed.toFixed(2)}x ${processingTimeMs}ms`);

  return { sound, synthesis, tokensPerSecond: raw.tokensPerSecond, processingTimeMs };
}

export async function quickSpeak(
  text: string, presetIndex: number = 0, sourceApp?: string,
): Promise<PlaybackResult> {
  const voice = PRESET_VOICES[Math.min(presetIndex, PRESET_VOICES.length - 1)];
  return speakNotification(text, voice, sourceApp);
}

export async function previewVoice(voiceProfile: VoiceProfile): Promise<PlaybackResult> {
  return speakNotification("Hey! This is what I sound like. Pretty cool, right?", voiceProfile);
}

export function dryRun(
  text: string, voiceProfile: VoiceProfile, sourceApp?: string,
): SynthesisResult {
  return prepareForSynthesis({ text, sourceApp, voiceProfile });
}
ENDOFFILE

# ── Step 10: Backup and replace App.tsx ──
echo "💾 Backing up original App.tsx..."
cp App.tsx App.original.tsx

echo "📝 Creating new App.tsx..."
cat > App.tsx << 'ENDOFFILE'
import React, { useState, useEffect } from 'react';
import {
  StyleSheet, Text, View, TextInput, ScrollView,
  ActivityIndicator, SafeAreaView, TouchableOpacity,
  Alert, FlatList, Modal, Slider,
} from 'react-native';
import { StatusBar } from 'expo-status-bar';
import { Audio } from 'expo-av';
import KokoroOnnx from './kokoro/kokoroOnnx';
import { MODELS, downloadModel, getDownloadedModels } from './kokoro/models';
import { speakNotification, dryRun } from './src/services/EcholibriumBridge';
import { VoiceProfile, PRESET_VOICES } from './src/services/EcholibriumEngine';
import { DEFAULT_CUSTOMIZATION } from './src/services/AudioDSP';
import { analyzeMood } from './src/services/MoodAnalyzer';

const DEFAULT_MODEL_ID = 'model_q8f16.onnx';

const MOOD_COLORS: Record<string, string> = {
  joyful: '#FFD700', urgent: '#FF4444', warm: '#FF8C69', sad: '#6B8EC4',
  formal: '#8B8B8B', casual: '#7BC67E', sarcastic: '#B87BDB', neutral: '#CCCCCC',
};
const MOOD_EMOJI: Record<string, string> = {
  joyful: '😊', urgent: '🚨', warm: '💛', sad: '😢',
  formal: '👔', casual: '😎', sarcastic: '😏', neutral: '😐',
};

export default function App() {
  const [isModelReady, setIsModelReady] = useState(false);
  const [isDownloading, setIsDownloading] = useState(false);
  const [downloadProgress, setDownloadProgress] = useState(0);
  const [statusMessage, setStatusMessage] = useState('Checking model...');
  const [selectedPreset, setSelectedPreset] = useState(0);
  const [currentVoice, setCurrentVoice] = useState<VoiceProfile>(PRESET_VOICES[0]);
  const [showVoicePicker, setShowVoicePicker] = useState(false);
  const [showDesigner, setShowDesigner] = useState(false);
  const [pitchShift, setPitchShift] = useState(0);
  const [breathiness, setBreathiness] = useState(0);
  const [warmth, setWarmth] = useState(0);
  const [presence, setPresence] = useState(0);
  const [speed, setSpeed] = useState(1.0);
  const [text, setText] = useState("You just got accepted! Congratulations! 🎉");
  const [isSpeaking, setIsSpeaking] = useState(false);
  const [currentSound, setCurrentSound] = useState<Audio.Sound | null>(null);
  const [moodLabel, setMoodLabel] = useState('');
  const [processedText, setProcessedText] = useState('');
  const [lastStats, setLastStats] = useState('');

  useEffect(() => {
    setupAudioAndModel();
    return () => { if (currentSound) currentSound.unloadAsync(); };
  }, []);

  const setupAudioAndModel = async () => {
    await Audio.setAudioModeAsync({
      allowsRecordingIOS: false, playsInSilentModeIOS: true,
      staysActiveInBackground: true, shouldDuckAndroid: true,
    });
    const downloaded = await getDownloadedModels();
    if (downloaded.includes(DEFAULT_MODEL_ID)) {
      await initModel();
    } else {
      setStatusMessage('Model not downloaded. Tap to download (~86MB)');
    }
  };

  const downloadAndInit = async () => {
    setIsDownloading(true);
    setStatusMessage('Downloading model...');
    try {
      const success = await downloadModel(DEFAULT_MODEL_ID, (p: number) => {
        setDownloadProgress(p);
        setStatusMessage(`Downloading... ${Math.round(p * 100)}%`);
      });
      if (success) { await initModel(); }
      else { setStatusMessage('Download failed. Tap to retry.'); setIsDownloading(false); }
    } catch (_err) { setStatusMessage('Download failed. Tap to retry.'); setIsDownloading(false); }
  };

  const initModel = async () => {
    setStatusMessage('Loading model...');
    const success = await KokoroOnnx.loadModel(DEFAULT_MODEL_ID);
    if (success) { setIsModelReady(true); setStatusMessage('Ready'); }
    else { setStatusMessage('Model failed to load. Try restarting.'); }
    setIsDownloading(false);
  };

  useEffect(() => {
    if (text.length > 0) {
      const mood = analyzeMood(text);
      setMoodLabel(`${MOOD_EMOJI[mood.mood] || ''} ${mood.mood}`);
      const dry = dryRun(text, currentVoice);
      setProcessedText(dry.processedText);
    }
  }, [text, currentVoice]);

  useEffect(() => {
    setCurrentVoice(prev => ({
      ...prev,
      customization: { ...prev.customization, pitchShift, breathiness, warmth, presence, speed },
    }));
  }, [pitchShift, breathiness, warmth, presence, speed]);

  const selectPreset = (index: number) => {
    const preset = PRESET_VOICES[index];
    setSelectedPreset(index);
    setCurrentVoice(preset);
    setPitchShift(preset.customization.pitchShift);
    setBreathiness(preset.customization.breathiness);
    setWarmth(preset.customization.warmth);
    setPresence(preset.customization.presence);
    setSpeed(preset.customization.speed);
    setShowVoicePicker(false);
  };

  const handleSpeak = async () => {
    if (!isModelReady || isSpeaking) return;
    if (currentSound) { await currentSound.unloadAsync(); setCurrentSound(null); }
    setIsSpeaking(true);
    try {
      const result = await speakNotification(text, currentVoice);
      setCurrentSound(result.sound);
      setLastStats(`${result.synthesis.mood.mood} mood · ${result.synthesis.effectiveSpeed.toFixed(1)}x speed · ${result.tokensPerSecond.toFixed(0)} tok/s · ${result.processingTimeMs}ms`);
      result.sound.setOnPlaybackStatusUpdate((status: any) => {
        if (status.isLoaded && status.didJustFinish) setIsSpeaking(false);
      });
    } catch (err) {
      console.error('Speech error:', err);
      Alert.alert('Error', 'Failed to generate speech. Make sure a voice is downloaded.');
      setIsSpeaking(false);
    }
  };

  const handleStop = async () => {
    if (currentSound) { await currentSound.stopAsync(); await currentSound.unloadAsync(); setCurrentSound(null); }
    setIsSpeaking(false);
  };

  if (!isModelReady) {
    return (
      <SafeAreaView style={s.container}>
        <StatusBar style="light" />
        <View style={s.loadingContainer}>
          <Text style={s.logo}>ECHOLIBRIUM</Text>
          <Text style={s.tagline}>Your notifications, alive.</Text>
          {isDownloading ? (
            <>
              <ActivityIndicator size="large" color="#7B68EE" style={{ marginTop: 40 }} />
              <Text style={s.statusText}>{statusMessage}</Text>
              <View style={s.progressBar}>
                <View style={[s.progressFill, { width: `${downloadProgress * 100}%` }]} />
              </View>
            </>
          ) : (
            <TouchableOpacity style={s.downloadBtn} onPress={downloadAndInit}>
              <Text style={s.downloadBtnText}>{statusMessage}</Text>
            </TouchableOpacity>
          )}
        </View>
      </SafeAreaView>
    );
  }

  const moodKey = moodLabel.split(' ')[1] || 'neutral';

  return (
    <SafeAreaView style={s.container}>
      <StatusBar style="light" />
      <ScrollView style={s.scroll} contentContainerStyle={s.scrollContent}>
        <Text style={s.logo}>ECHOLIBRIUM</Text>

        <TouchableOpacity style={s.voiceCard} onPress={() => setShowVoicePicker(true)}>
          <View>
            <Text style={s.voiceName}>{currentVoice.name}</Text>
            <Text style={s.voicePersonality}>{currentVoice.personality.type} personality</Text>
          </View>
          <Text style={s.arrow}>▼</Text>
        </TouchableOpacity>

        <Text style={s.label}>Notification text</Text>
        <TextInput style={s.input} value={text} onChangeText={setText}
          multiline placeholder="Type or paste a notification..." placeholderTextColor="#666" />

        <View style={s.moodRow}>
          <View style={[s.moodBadge, { backgroundColor: MOOD_COLORS[moodKey] || '#666' }]}>
            <Text style={s.moodText}>{moodLabel}</Text>
          </View>
        </View>

        {processedText !== text && processedText.length > 0 && (
          <View style={s.preview}>
            <Text style={s.previewLabel}>Voice will say:</Text>
            <Text style={s.previewText}>"{processedText}"</Text>
          </View>
        )}

        <TouchableOpacity style={[s.speakBtn, isSpeaking && s.speakBtnStop]} onPress={isSpeaking ? handleStop : handleSpeak}>
          <Text style={s.speakBtnText}>{isSpeaking ? '■  STOP' : '▶  SPEAK'}</Text>
        </TouchableOpacity>

        {lastStats ? <Text style={s.stats}>{lastStats}</Text> : null}

        <TouchableOpacity style={s.designerToggle} onPress={() => setShowDesigner(!showDesigner)}>
          <Text style={s.designerToggleText}>{showDesigner ? '▲ Hide Voice Designer' : '▼ Voice Designer'}</Text>
        </TouchableOpacity>

        {showDesigner && (
          <View style={s.designerPanel}>
            <SRow label="Pitch" value={pitchShift} min={-6} max={6} step={0.5} display={`${pitchShift > 0 ? '+' : ''}${pitchShift}st`} onChange={setPitchShift} />
            <SRow label="Speed" value={speed} min={0.5} max={2.0} step={0.05} display={`${speed.toFixed(2)}x`} onChange={setSpeed} />
            <SRow label="Breathiness" value={breathiness} min={0} max={0.5} step={0.05} display={`${Math.round(breathiness * 100)}%`} onChange={setBreathiness} />
            <SRow label="Warmth" value={warmth} min={-1} max={1} step={0.1} display={warmth > 0 ? `+${warmth.toFixed(1)}` : warmth.toFixed(1)} onChange={setWarmth} />
            <SRow label="Presence" value={presence} min={-1} max={1} step={0.1} display={presence > 0 ? `+${presence.toFixed(1)}` : presence.toFixed(1)} onChange={setPresence} />
            <TouchableOpacity style={s.resetBtn} onPress={() => { setPitchShift(0); setBreathiness(0); setWarmth(0); setPresence(0); setSpeed(1.0); }}>
              <Text style={s.resetBtnText}>Reset All</Text>
            </TouchableOpacity>
          </View>
        )}

        <Text style={s.label}>Try these</Text>
        {TESTS.map((n, i) => (
          <TouchableOpacity key={i} style={s.testRow} onPress={() => setText(n.text)}>
            <Text style={s.testEmoji}>{n.emoji}</Text>
            <Text style={s.testText} numberOfLines={2}>{n.text}</Text>
          </TouchableOpacity>
        ))}
        <View style={{ height: 60 }} />
      </ScrollView>

      <Modal visible={showVoicePicker} animationType="slide" transparent>
        <View style={s.modalOverlay}>
          <View style={s.modalContent}>
            <Text style={s.modalTitle}>Choose Voice</Text>
            <FlatList data={PRESET_VOICES} keyExtractor={(_: any, i: number) => i.toString()}
              renderItem={({ item, index }: { item: VoiceProfile; index: number }) => (
                <TouchableOpacity style={[s.voiceOpt, index === selectedPreset && s.voiceOptSel]}
                  onPress={() => selectPreset(index)}>
                  <Text style={s.voiceOptName}>{item.name}</Text>
                  <Text style={s.voiceOptDetail}>{item.personality.type} · {item.kokoroVoiceId}</Text>
                </TouchableOpacity>
              )} />
            <TouchableOpacity style={s.modalClose} onPress={() => setShowVoicePicker(false)}>
              <Text style={s.modalCloseText}>Close</Text>
            </TouchableOpacity>
          </View>
        </View>
      </Modal>
    </SafeAreaView>
  );
}

function SRow({ label, value, min, max, step, display, onChange }:
  { label: string; value: number; min: number; max: number; step: number; display: string; onChange: (v: number) => void }) {
  return (
    <View style={s.sliderRow}>
      <View style={s.sliderHeader}>
        <Text style={s.sliderLabel}>{label}</Text>
        <Text style={s.sliderValue}>{display}</Text>
      </View>
      <Slider style={s.slider} value={value} minimumValue={min} maximumValue={max} step={step}
        onValueChange={onChange} minimumTrackTintColor="#7B68EE" maximumTrackTintColor="#333" thumbTintColor="#7B68EE" />
    </View>
  );
}

const TESTS = [
  { emoji: '🎉', text: "You just got accepted! Congratulations! 🎉" },
  { emoji: '🚨', text: "URGENT: Your flight departs in 45 minutes. Gate B7." },
  { emoji: '💛', text: "Hey, just thinking of you. Hope you're having a good day ❤️" },
  { emoji: '😢', text: "Unfortunately, your application has been rejected. We're sorry." },
  { emoji: '📧', text: "Reminder: Quarterly report due by 5 PM today." },
  { emoji: '😎', text: "lol did you see that video? im dying 😂😂" },
  { emoji: '📦', text: "Your package has been delivered to front door." },
  { emoji: '🏦', text: "Payment of $2,847.50 received. Current balance: $12,340.00" },
];

const s = StyleSheet.create({
  container: { flex: 1, backgroundColor: '#0D0D0F' },
  scroll: { flex: 1 },
  scrollContent: { padding: 20, paddingTop: 50 },
  logo: { fontSize: 28, fontWeight: '800', color: '#7B68EE', letterSpacing: 4, textAlign: 'center', marginBottom: 4 },
  tagline: { fontSize: 14, color: '#666', textAlign: 'center', marginBottom: 20 },
  loadingContainer: { flex: 1, justifyContent: 'center', alignItems: 'center', padding: 40 },
  statusText: { color: '#888', marginTop: 16, fontSize: 14 },
  progressBar: { width: '80%', height: 4, backgroundColor: '#222', borderRadius: 2, marginTop: 12, overflow: 'hidden' },
  progressFill: { height: '100%', backgroundColor: '#7B68EE', borderRadius: 2 },
  downloadBtn: { marginTop: 40, backgroundColor: '#7B68EE', paddingHorizontal: 32, paddingVertical: 16, borderRadius: 12 },
  downloadBtnText: { color: '#FFF', fontSize: 16, fontWeight: '600' },
  voiceCard: { backgroundColor: '#1A1A1E', borderRadius: 12, padding: 16, flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', marginBottom: 20, borderWidth: 1, borderColor: '#2A2A2E' },
  voiceName: { color: '#FFF', fontSize: 18, fontWeight: '700' },
  voicePersonality: { color: '#7B68EE', fontSize: 13, marginTop: 2 },
  arrow: { color: '#666', fontSize: 16 },
  label: { color: '#666', fontSize: 12, fontWeight: '600', textTransform: 'uppercase', letterSpacing: 1, marginBottom: 8, marginTop: 20 },
  input: { backgroundColor: '#1A1A1E', borderRadius: 12, padding: 16, color: '#FFF', fontSize: 16, minHeight: 80, textAlignVertical: 'top', borderWidth: 1, borderColor: '#2A2A2E' },
  moodRow: { flexDirection: 'row', marginTop: 12, marginBottom: 8 },
  moodBadge: { paddingHorizontal: 12, paddingVertical: 6, borderRadius: 20 },
  moodText: { color: '#000', fontSize: 13, fontWeight: '700' },
  preview: { backgroundColor: '#1A1A1E', borderRadius: 10, padding: 12, borderLeftWidth: 3, borderLeftColor: '#7B68EE', marginBottom: 8 },
  previewLabel: { color: '#666', fontSize: 11, marginBottom: 4 },
  previewText: { color: '#CCC', fontSize: 14, fontStyle: 'italic' },
  speakBtn: { backgroundColor: '#7B68EE', borderRadius: 16, paddingVertical: 18, alignItems: 'center', marginTop: 12 },
  speakBtnStop: { backgroundColor: '#FF4444' },
  speakBtnText: { color: '#FFF', fontSize: 18, fontWeight: '800', letterSpacing: 2 },
  stats: { color: '#555', fontSize: 11, textAlign: 'center', marginTop: 8 },
  designerToggle: { marginTop: 24, paddingVertical: 12, borderTopWidth: 1, borderTopColor: '#1A1A1E' },
  designerToggleText: { color: '#7B68EE', fontSize: 14, fontWeight: '600', textAlign: 'center' },
  designerPanel: { backgroundColor: '#1A1A1E', borderRadius: 12, padding: 16, marginTop: 8 },
  sliderRow: { marginBottom: 16 },
  sliderHeader: { flexDirection: 'row', justifyContent: 'space-between', marginBottom: 4 },
  sliderLabel: { color: '#AAA', fontSize: 13, fontWeight: '600' },
  sliderValue: { color: '#7B68EE', fontSize: 13, fontWeight: '700' },
  slider: { width: '100%', height: 36 },
  resetBtn: { marginTop: 8, alignItems: 'center', paddingVertical: 10, borderTopWidth: 1, borderTopColor: '#2A2A2E' },
  resetBtnText: { color: '#666', fontSize: 13 },
  testRow: { flexDirection: 'row', alignItems: 'center', backgroundColor: '#1A1A1E', borderRadius: 10, padding: 12, marginBottom: 8 },
  testEmoji: { fontSize: 24, marginRight: 12 },
  testText: { color: '#CCC', fontSize: 14, flex: 1 },
  modalOverlay: { flex: 1, backgroundColor: 'rgba(0,0,0,0.85)', justifyContent: 'flex-end' },
  modalContent: { backgroundColor: '#1A1A1E', borderTopLeftRadius: 20, borderTopRightRadius: 20, padding: 20, maxHeight: '70%' },
  modalTitle: { color: '#FFF', fontSize: 20, fontWeight: '700', marginBottom: 16, textAlign: 'center' },
  voiceOpt: { padding: 16, borderRadius: 10, marginBottom: 8, backgroundColor: '#0D0D0F' },
  voiceOptSel: { borderWidth: 2, borderColor: '#7B68EE' },
  voiceOptName: { color: '#FFF', fontSize: 16, fontWeight: '600' },
  voiceOptDetail: { color: '#666', fontSize: 12, marginTop: 2 },
  modalClose: { marginTop: 12, paddingVertical: 14, alignItems: 'center' },
  modalCloseText: { color: '#7B68EE', fontSize: 16, fontWeight: '600' },
});
ENDOFFILE

# ── Step 11: Patch kokoroOnnx.ts ──
echo "🔧 Patching kokoro/kokoroOnnx.ts..."

# Create the patch content
PATCH_CONTENT='
  // ══ ECHOLIBRIUM: Raw synthesis for DSP post-processing ══

  async synthesizeRaw(text, voiceId, speed = 1.0, customStyleData = null) {
    if (!this.isOnnxAvailable) {
      throw new Error('\''ONNX Runtime is not available on this platform'\'');
    }
    if (!this.isModelLoaded) {
      throw new Error('\''Model not loaded. Call loadModel() first.'\'');
    }
    try {
      await this.downloadVoice(voiceId);
      const tokens = this.tokenize(text);
      const numTokens = Math.min(Math.max(tokens.length - 2, 0), 509);
      let styleData;
      if (customStyleData) {
        const offset = numTokens * STYLE_DIM;
        styleData = customStyleData.slice(offset, offset + STYLE_DIM);
      } else {
        const voiceData = await getVoiceData(voiceId);
        const offset = numTokens * STYLE_DIM;
        styleData = voiceData.slice(offset, offset + STYLE_DIM);
      }
      const inputs = {};
      try {
        inputs['\''input_ids'\''] = new Tensor('\''int64'\'', new Int32Array(tokens), [1, tokens.length]);
      } catch (error) {
        inputs['\''input_ids'\''] = new Tensor('\''int64'\'', tokens, [1, tokens.length]);
      }
      inputs['\''style'\''] = new Tensor('\''float32'\'', new Float32Array(styleData), [1, STYLE_DIM]);
      inputs['\''speed'\''] = new Tensor('\''float32'\'', new Float32Array([speed]), [1]);
      const inferenceStartTime = Date.now();
      const outputs = await this.session.run(inputs);
      const inferenceTimeSeconds = (Date.now() - inferenceStartTime) / 1000;
      const tokensPerSecond = inferenceTimeSeconds > 0 ? numTokens / inferenceTimeSeconds : 0;
      if (!outputs || !outputs['\''waveform'\''] || !outputs['\''waveform'\''].data) {
        throw new Error('\''Invalid output from model inference'\'');
      }
      const waveform = new Float32Array(outputs['\''waveform'\''].data);
      return { waveform, sampleRate: SAMPLE_RATE, tokensPerSecond };
    } catch (error) {
      console.error('\''Error in synthesizeRaw:'\'', error);
      throw error;
    }
  }

  async playProcessedAudio(processedWaveform) {
    try {
      const audioUri = await this._floatArrayToAudioFile(processedWaveform);
      const { sound } = await Audio.Sound.createAsync(
        { uri: audioUri },
        { shouldPlay: true }
      );
      return sound;
    } catch (error) {
      console.error('\''Error playing processed audio:'\'', error);
      throw error;
    }
  }
'

# Use Python for safe file patching (more reliable than sed for large insertions)
python3 << 'PYPATCH'
import re

with open('kokoro/kokoroOnnx.ts', 'r') as f:
    content = f.read()

# Check if already patched
if 'synthesizeRaw' in content:
    print('  Already patched, skipping.')
else:
    patch = '''
  // ══ ECHOLIBRIUM: Raw synthesis for DSP post-processing ══

  async synthesizeRaw(text, voiceId, speed = 1.0, customStyleData = null) {
    if (!this.isOnnxAvailable) {
      throw new Error('ONNX Runtime is not available on this platform');
    }
    if (!this.isModelLoaded) {
      throw new Error('Model not loaded. Call loadModel() first.');
    }
    try {
      await this.downloadVoice(voiceId);
      const tokens = this.tokenize(text);
      const numTokens = Math.min(Math.max(tokens.length - 2, 0), 509);
      let styleData;
      if (customStyleData) {
        const offset = numTokens * STYLE_DIM;
        styleData = customStyleData.slice(offset, offset + STYLE_DIM);
      } else {
        const voiceData = await getVoiceData(voiceId);
        const offset = numTokens * STYLE_DIM;
        styleData = voiceData.slice(offset, offset + STYLE_DIM);
      }
      const inputs = {};
      try {
        inputs['input_ids'] = new Tensor('int64', new Int32Array(tokens), [1, tokens.length]);
      } catch (error) {
        inputs['input_ids'] = new Tensor('int64', tokens, [1, tokens.length]);
      }
      inputs['style'] = new Tensor('float32', new Float32Array(styleData), [1, STYLE_DIM]);
      inputs['speed'] = new Tensor('float32', new Float32Array([speed]), [1]);
      const inferenceStartTime = Date.now();
      const outputs = await this.session.run(inputs);
      const inferenceTimeSeconds = (Date.now() - inferenceStartTime) / 1000;
      const tokensPerSecond = inferenceTimeSeconds > 0 ? numTokens / inferenceTimeSeconds : 0;
      if (!outputs || !outputs['waveform'] || !outputs['waveform'].data) {
        throw new Error('Invalid output from model inference');
      }
      const waveform = new Float32Array(outputs['waveform'].data);
      return { waveform, sampleRate: SAMPLE_RATE, tokensPerSecond };
    } catch (error) {
      console.error('Error in synthesizeRaw:', error);
      throw error;
    }
  }

  async playProcessedAudio(processedWaveform) {
    try {
      const audioUri = await this._floatArrayToAudioFile(processedWaveform);
      const { sound } = await Audio.Sound.createAsync(
        { uri: audioUri },
        { shouldPlay: true }
      );
      return sound;
    } catch (error) {
      console.error('Error playing processed audio:', error);
      throw error;
    }
  }

'''
    # Insert before streamAudio method
    target = '  async streamAudio('
    if target in content:
        content = content.replace(target, patch + target)
        print('  Patched successfully (before streamAudio).')
    else:
        # Fallback: insert before _floatArrayToAudioFile
        target2 = '  async _floatArrayToAudioFile('
        if target2 in content:
            content = content.replace(target2, patch + target2)
            print('  Patched successfully (before _floatArrayToAudioFile).')
        else:
            print('  WARNING: Could not find insertion point. Manual patch needed.')

    with open('kokoro/kokoroOnnx.ts', 'w') as f:
        f.write(content)

PYPATCH

# ── Step 12: Verify ──
echo ""
echo "✅ Verifying file structure..."
echo ""
find . -not -path '*/node_modules/*' -not -path '*/.git/*' \( -name '*.ts' -o -name '*.tsx' \) | sort
echo ""
echo "═══════════════════════════════════════════════════════════"
echo "🎙️  ECHOLIBRIUM — Installation complete!"
echo "═══════════════════════════════════════════════════════════"
echo ""
echo "Next steps:"
echo "  1. Run: npm install"
echo "  2. Run: npx tsc --noEmit    (check for errors)"
echo "  3. Run: npx eas build --platform android --profile preview"
echo ""
echo "If you get TypeScript errors, paste them into Claude for fixes."
echo "If you want to undo everything:"
echo "  mv App.original.tsx App.tsx"
echo ""
echo "To push to GitHub:"
echo "  git add -A"
echo '  git commit -m "Add Echolibrium engine"'
echo "  git push"
echo ""
