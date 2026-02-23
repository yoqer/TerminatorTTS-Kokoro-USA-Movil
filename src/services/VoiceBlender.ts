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
