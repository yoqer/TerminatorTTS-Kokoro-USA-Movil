import React, { useState, useEffect } from 'react';
import {
  StyleSheet, Text, View, TextInput, ScrollView,
  ActivityIndicator, SafeAreaView, TouchableOpacity,
  Alert, FlatList, Modal,
} from 'react-native';
import Slider from '@react-native-community/slider';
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
      const success = await downloadModel(DEFAULT_MODEL_ID, ((p: number) => {
        setDownloadProgress(p);
        setStatusMessage(`Downloading... ${Math.round(p * 100)}%`);
      }) as any);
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
