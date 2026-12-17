/* 本地预混「雨声与猫呼噜」。音频时钟负责渐弱和停声，页面只读取进度。 */
(function (A) {
  let context, mix, active;
  let generation = 0;

  // 20 秒的无缝音色片段。将原有粉红噪声与低频呼噜合成一轨，
  // 省去为 15 / 30 / 60 分钟分别申请大块 PCM 内存。
  function buildMix(ctx) {
    const rate = 24000;
    const length = rate * 20;
    const overlap = Math.round(rate * 0.08);
    const buffer = ctx.createBuffer(1, length, rate);
    const samples = buffer.getChannelData(0);
    let b0 = 0, b1 = 0, b2 = 0, b3 = 0, rain = 0;
    const tau = 2 * Math.PI;
    for (let i = 0; i < length + overlap; i++) {
      const noise = Math.random() * 2 - 1;
      b0 = 0.99886 * b0 + noise * 0.0555179;
      b1 = 0.99332 * b1 + noise * 0.0750759;
      b2 = 0.969 * b2 + noise * 0.153852;
      b3 = 0.8665 * b3 + noise * 0.3104856;
      rain += 0.34 * (b0 + b1 + b2 + b3 + noise - rain);

      const t = i / rate;
      const breath = Math.sin(tau * 0.3 * t);
      const phase = tau * 27 * t + 0.7 * breath;
      const purr = (Math.sin(phase) + Math.sin(2 * phase) + 0.35 * Math.sin(4 * phase))
        * (0.026 + 0.017 * breath);
      const value = 0.009 * rain + purr;
      if (i < length) {
        samples[i] = value;
      } else {
        const pos = i - length;
        samples[pos] = value + (samples[pos] - value) * (pos / overlap);
      }
    }
    return buffer;
  }

  function elapsed() {
    if (!active) return 0;
    const { offset, start, total } = active;
    return Math.min(total, offset + Math.max(0, context.currentTime - start));
  }

  function stop() {
    generation++;
    if (!active) return;
    const { source, gain } = active;
    active = null;
    source.onended = null;
    const now = context.currentTime;
    const fade = context.state === 'running' ? 0.045 : 0;
    const current = gain.gain.value;
    gain.gain.cancelScheduledValues(now);
    gain.gain.setValueAtTime(current, now);
    gain.gain.linearRampToValueAtTime(0, now + fade);
    source.stop(now + fade);
  }

  async function play(offset, total, onEnd, onInterrupt) {
    stop();
    const request = generation;
    if (!context || context.state === 'closed') {
      const AudioContext = window.AudioContext || window.webkitAudioContext;
      if (!AudioContext) throw new Error('此浏览器不支持 Web Audio');
      context = new AudioContext();
      context.onstatechange = () => {
        if (active && context.state !== 'running') active.onInterrupt();
      };
    }
    if (context.state !== 'running') {
      let timer;
      try {
        // 某些浏览器拒绝自动播放后会一直挂起 resume()。
        await Promise.race([
          context.resume(),
          new Promise((_, reject) => { timer = setTimeout(() => reject(new Error('音频不可用')), 3500); })
        ]);
      } finally {
        clearTimeout(timer);
      }
    }
    if (generation !== request) return false;
    if (context.state !== 'running') throw new Error('音频已中断');
    if (!mix) mix = buildMix(context);
    const source = context.createBufferSource();
    source.buffer = mix;
    source.loop = true;
    const gain = context.createGain();
    source.connect(gain).connect(context.destination);
    const start = context.currentTime;
    const end = start + total - offset;
    const fadeIn = Math.min(1.2, (end - start) / 2);
    const peak = Math.min(1, (end - start) / 15);
    gain.gain.setValueAtTime(0, start);
    gain.gain.linearRampToValueAtTime(peak, start + fadeIn);
    gain.gain.setValueAtTime(peak, Math.max(start + fadeIn, end - 15));
    gain.gain.linearRampToValueAtTime(0, end);
    source.onended = () => {
      if (active?.source !== source) return;
      active = null;
      onEnd();
    };
    source.start(start, offset % mix.duration);
    source.stop(end);
    active = { source, gain, start, offset, total, onInterrupt };
    return true;
  }

  A.audio = { play, elapsed, stop };
})(window.MochiApp);
