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
