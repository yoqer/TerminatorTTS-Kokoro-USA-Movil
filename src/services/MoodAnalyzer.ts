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
