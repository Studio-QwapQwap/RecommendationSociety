/**
 * Lightweight, zero-asset procedural Web Audio SFX engine for 《추천사회》.
 * Respects browser autoplay policy and provides instant mute toggle.
 */
class SoundEngine {
  private ctx: AudioContext | null = null;
  private muted = false;

  isMuted(): boolean {
    return this.muted;
  }

  toggleMute(): boolean {
    this.muted = !this.muted;
    return this.muted;
  }

  private ensureContext(): AudioContext | null {
    if (this.muted || typeof window === 'undefined') return null;
    if (!this.ctx) {
      const Ctor = window.AudioContext || (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
      if (!Ctor) return null;
      this.ctx = new Ctor();
    }
    if (this.ctx.state === 'suspended') {
      void this.ctx.resume();
    }
    return this.ctx;
  }

  private playTone(
    freq: number,
    durationSec: number,
    type: OscillatorType = 'triangle',
    gainPeak = 0.08,
    delaySec = 0,
  ): void {
    const ctx = this.ensureContext();
    if (!ctx) return;

    const now = ctx.currentTime + delaySec;
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = type;
    osc.frequency.setValueAtTime(freq, now);

    gain.gain.setValueAtTime(0.0001, now);
    gain.gain.exponentialRampToValueAtTime(gainPeak, now + 0.015);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + durationSec);

    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(now);
    osc.stop(now + durationSec + 0.02);
  }

  playClick(): void {
    this.playTone(520, 0.06, 'triangle', 0.05);
  }

  playCoin(): void {
    this.playTone(880, 0.09, 'sine', 0.07, 0);
    this.playTone(1318.5, 0.14, 'sine', 0.08, 0.06);
  }

  playAiPing(): void {
    this.playTone(660, 0.08, 'sine', 0.05, 0);
    this.playTone(990, 0.12, 'sine', 0.06, 0.07);
  }

  playSuccessSparkle(): void {
    this.playTone(523.25, 0.1, 'triangle', 0.07, 0);
    this.playTone(659.25, 0.1, 'triangle', 0.07, 0.07);
    this.playTone(783.99, 0.12, 'triangle', 0.08, 0.14);
    this.playTone(1046.5, 0.22, 'sine', 0.08, 0.21);
  }

  playEventChime(): void {
    this.playTone(440, 0.14, 'triangle', 0.06, 0);
    this.playTone(554.37, 0.18, 'triangle', 0.06, 0.1);
  }
}

export const soundEngine = new SoundEngine();
