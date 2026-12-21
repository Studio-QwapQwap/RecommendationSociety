/**
 * Procedural Web Audio SFX + Cozy Lo-Fi Shop BGM engine for 《추천사회》.
 * Zero external audio assets required; works 100% offline with instant mute/BGM toggles.
 */
class SoundEngine {
  private ctx: AudioContext | null = null;
  private muted = false;
  private bgmEnabled = false;
  private bgmTimer: number | null = null;
  private bgmStep = 0;

  isMuted(): boolean {
    return this.muted;
  }

  isBgmEnabled(): boolean {
    return this.bgmEnabled;
  }

  toggleMute(): boolean {
    this.muted = !this.muted;
    if (this.muted) this.stopBgmLoop();
    else if (this.bgmEnabled) this.startBgmLoop();
    return this.muted;
  }

  toggleBgm(): boolean {
    this.bgmEnabled = !this.bgmEnabled;
    if (this.bgmEnabled && !this.muted) this.startBgmLoop();
    else this.stopBgmLoop();
    return this.bgmEnabled;
  }

  private ensureContext(): AudioContext | null {
    if (this.muted || typeof window === 'undefined') return null;
    if (!this.ctx) {
      const Ctor =
        window.AudioContext ||
        (window as unknown as { webkitAudioContext?: typeof AudioContext }).webkitAudioContext;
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
    gain.gain.exponentialRampToValueAtTime(gainPeak, now + 0.014);
    gain.gain.exponentialRampToValueAtTime(0.0001, now + durationSec);

    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(now);
    osc.stop(now + durationSec + 0.02);
  }

  private startBgmLoop(): void {
    if (this.bgmTimer !== null || typeof window === 'undefined') return;
    // Gentle cozy indie-shop pentatonic chord progression (C - Am - F - G)
    const melody = [523.25, 659.25, 783.99, 659.25, 440.0, 523.25, 659.25, 587.33, 349.23, 440.0, 523.25, 440.0, 392.0, 493.88, 587.33, 493.88];
    const bass = [130.81, 130.81, 130.81, 130.81, 110.0, 110.0, 110.0, 110.0, 87.31, 87.31, 87.31, 87.31, 98.0, 98.0, 98.0, 98.0];
    this.bgmTimer = window.setInterval(() => {
      if (this.muted || !this.bgmEnabled) return;
      const i = this.bgmStep % melody.length;
      this.playTone(melody[i], 0.34, 'sine', 0.022, 0);
      if (i % 2 === 0) {
        this.playTone(bass[i], 0.55, 'triangle', 0.018, 0);
      }
      this.bgmStep += 1;
    }, 460);
  }

  private stopBgmLoop(): void {
    if (this.bgmTimer !== null) {
      window.clearInterval(this.bgmTimer);
      this.bgmTimer = null;
    }
  }

  playClick(): void {
    this.playTone(520, 0.055, 'triangle', 0.05);
  }

  playBarcodeBeep(): void {
    // Crisp Supermarket Simulator barcode scanner laser *BEEP!*
    this.playTone(2350, 0.075, 'square', 0.045, 0);
  }

  playBoxPickup(): void {
    this.playTone(240, 0.06, 'triangle', 0.06, 0);
    this.playTone(320, 0.07, 'triangle', 0.05, 0.04);
  }

  playShelfStock(): void {
    this.playTone(380, 0.06, 'triangle', 0.06, 0);
    this.playTone(540, 0.08, 'sine', 0.06, 0.05);
  }

  playDoorBell(): void {
    // Cozy shop entrance bell *딸랑!*
    this.playTone(1046.5, 0.14, 'sine', 0.045, 0);
    this.playTone(1318.5, 0.22, 'sine', 0.04, 0.09);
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
