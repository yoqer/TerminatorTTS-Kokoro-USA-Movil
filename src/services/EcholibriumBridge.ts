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
    customStyleData as any,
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
