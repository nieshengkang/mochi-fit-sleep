/* ==========================================================================
   Web Audio API 实时白噪音混音合成器（0 外部音频依赖：窗外细雨 / 煤球呼噜 / 壁炉轻响）
   ========================================================================== */
(function (global) {
  const MochiApp = (global.MochiApp = global.MochiApp || {});

  class SleepAudioEngine {
    constructor() {
      this.ctx = null;
      this.masterGain = null;
      this.gains = { rain: null, purr: null, fire: null };
      this.isPlaying = false;
      this.fireTimer = null;
    }

    ensureContext() {
      if (this.ctx) return true;
      const AudioCtx = global.AudioContext || global.webkitAudioContext;
      if (!AudioCtx) return false;

      const ctx = new AudioCtx();
      this.ctx = ctx;

      const master = ctx.createGain();
      master.gain.value = 0;
      master.connect(ctx.destination);
      this.masterGain = master;

      // 1. 窗外细雨：柔和粉红噪声 + 低通/带通
      const rainBuf = this._createNoiseBuffer(ctx, 4, 'pink');
      const rainSrc = ctx.createBufferSource();
      rainSrc.buffer = rainBuf;
      rainSrc.loop = true;

      const rainFilter = ctx.createBiquadFilter();
      rainFilter.type = 'lowpass';
      rainFilter.frequency.value = 1350;
      rainFilter.Q.value = 0.7;

      const rainGain = ctx.createGain();
      rainGain.gain.value = 0.25;
      rainSrc.connect(rainFilter).connect(rainGain).connect(master);
      rainSrc.start();
      this.gains.rain = rainGain;

      // 2. 煤球呼噜：27Hz + 54Hz 暖低频震动 + 0.3Hz 呼吸起伏 LFO
      const purrOsc1 = ctx.createOscillator();
      purrOsc1.type = 'triangle';
      purrOsc1.frequency.value = 27;

      const purrOsc2 = ctx.createOscillator();
      purrOsc2.type = 'sine';
      purrOsc2.frequency.value = 54;

      const purrFilter = ctx.createBiquadFilter();
      purrFilter.type = 'lowpass';
      purrFilter.frequency.value = 160;

      const purrEnvelope = ctx.createGain();
      purrEnvelope.gain.value = 0.45;

      const lfo = ctx.createOscillator();
      lfo.type = 'sine';
      lfo.frequency.value = 0.3;
      const lfoDepth = ctx.createGain();
      lfoDepth.gain.value = 0.35;
      lfo.connect(lfoDepth).connect(purrEnvelope.gain);

      const purrGain = ctx.createGain();
      purrGain.gain.value = 0.22;

      purrOsc1.connect(purrFilter);
      purrOsc2.connect(purrFilter);
      purrFilter.connect(purrEnvelope).connect(purrGain).connect(master);
      purrOsc1.start();
      purrOsc2.start();
      lfo.start();
      this.gains.purr = purrGain;

      // 3. 壁炉轻响：低频暖色布朗噪声底 + 偶发温柔噼啪火花
      const fireBuf = this._createNoiseBuffer(ctx, 4, 'brown');
      const fireSrc = ctx.createBufferSource();
      fireSrc.buffer = fireBuf;
      fireSrc.loop = true;

      const fireFilter = ctx.createBiquadFilter();
      fireFilter.type = 'lowpass';
      fireFilter.frequency.value = 420;

      const fireGain = ctx.createGain();
      fireGain.gain.value = 0.14;
      fireSrc.connect(fireFilter).connect(fireGain).connect(master);
      fireSrc.start();
      this.gains.fire = fireGain;

      this.fireTimer = global.setInterval(() => {
        if (!this.isPlaying || !this.ctx) return;
        const level = MochiApp.state.sleepPlayer.fire / 100;
        if (level < 0.05 || Math.random() > 0.48) return;
        this._triggerCrackle(level);
      }, 320);

      return true;
    }

    _createNoiseBuffer(ctx, seconds, mode) {
      const length = Math.floor(ctx.sampleRate * seconds);
      const buffer = ctx.createBuffer(1, length, ctx.sampleRate);
      const data = buffer.getChannelData(0);

      if (mode === 'pink') {
        let b0 = 0, b1 = 0, b2 = 0, b3 = 0, b4 = 0, b5 = 0, b6 = 0;
        for (let i = 0; i < length; i++) {
          const white = Math.random() * 2 - 1;
          b0 = 0.99886 * b0 + white * 0.0555179;
          b1 = 0.99332 * b1 + white * 0.0750759;
          b2 = 0.96900 * b2 + white * 0.1538520;
          b3 = 0.86650 * b3 + white * 0.3104856;
          b4 = 0.55000 * b4 + white * 0.5329522;
          b5 = -0.7616 * b5 - white * 0.0168980;
          data[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.05;
          b6 = white * 0.115926;
        }
      } else {
        let lastOut = 0;
        for (let i = 0; i < length; i++) {
          const white = Math.random() * 2 - 1;
          lastOut = (lastOut + 0.02 * white) / 1.02;
          data[i] = lastOut * 2.4;
        }
      }
      return buffer;
    }

    _triggerCrackle(level) {
      if (!this.ctx || !this.gains.fire) return;
      const now = this.ctx.currentTime;
      const osc = this.ctx.createOscillator();
      const g = this.ctx.createGain();
      osc.type = 'triangle';
      osc.frequency.setValueAtTime(600 + Math.random() * 900, now);
      g.gain.setValueAtTime(0.001, now);
      g.gain.exponentialRampToValueAtTime(0.045 * level, now + 0.006);
      g.gain.exponentialRampToValueAtTime(0.0001, now + 0.05);
      osc.connect(g).connect(this.masterGain);
      osc.start(now);
      osc.stop(now + 0.06);
    }

    syncMix(levels) {
      if (!this.ctx) return;
      const now = this.ctx.currentTime;
      if (this.gains.rain) {
        this.gains.rain.gain.setTargetAtTime((levels.rain / 100) * 0.36, now, 0.06);
      }
      if (this.gains.purr) {
        this.gains.purr.gain.setTargetAtTime((levels.purr / 100) * 0.32, now, 0.06);
      }
      if (this.gains.fire) {
        this.gains.fire.gain.setTargetAtTime((levels.fire / 100) * 0.28, now, 0.06);
      }
    }

    setPlaying(playing, levels) {
      this.isPlaying = playing;
      if (playing) {
        if (!this.ensureContext()) return;
        if (this.ctx.state === 'suspended') {
          this.ctx.resume().catch(() => {});
        }
        this.syncMix(levels);
        this.masterGain.gain.setTargetAtTime(0.75, this.ctx.currentTime, 0.18);
      } else if (this.ctx && this.masterGain) {
        this.masterGain.gain.setTargetAtTime(0, this.ctx.currentTime, 0.14);
      }
    }

    playSoftBeep(freq = 520, dur = 0.07) {
      try {
        const AudioCtx = global.AudioContext || global.webkitAudioContext;
        if (!AudioCtx) return;
        if (!this.ctx) this.ensureContext();
        if (this.ctx.state === 'suspended') {
          this.ctx.resume().catch(() => {});
        }
        const now = this.ctx.currentTime;
        const osc = this.ctx.createOscillator();
        const gain = this.ctx.createGain();
        osc.type = 'sine';
        osc.frequency.setValueAtTime(freq, now);
        gain.gain.setValueAtTime(0.05, now);
        gain.gain.exponentialRampToValueAtTime(0.0001, now + dur);
        osc.connect(gain).connect(this.ctx.destination);
        osc.start(now);
        osc.stop(now + dur + 0.02);
      } catch (_) {}
    }
  }

  MochiApp.audio = new SleepAudioEngine();
})(window);
