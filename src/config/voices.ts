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
