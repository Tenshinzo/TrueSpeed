// TrueSpeed Hörprobe: alle Klänge werden berechnet, es gibt keine Audiodateien.
// 120 Schläge pro Minute, 8 Takte = 16 Sekunden pro Schleife.
const Synth = (() => {
  const SR = 44100, LEN = 16, N = SR * LEN, BEAT = 0.5;
  const hz = m => 440 * Math.pow(2, (m - 69) / 12);
  let seed = 7;
  const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 1073741823.5 - 1; };
  const stem = () => [new Float32Array(N), new Float32Array(N)];

  // Schreibt einen Ton in die Schleife; Ausklang läuft über das Ende in den Anfang hinein.
  function put(s, at, dur, gain, pan, fn) {
    const n = Math.floor(dur * SR), o = Math.floor(at * SR);
    const l = gain * Math.cos((pan + 1) * Math.PI / 4), r = gain * Math.sin((pan + 1) * Math.PI / 4);
    for (let i = 0; i < n; i++) {
      const v = fn(i / SR, i), k = (o + i) % s[0].length;
      s[0][k] += v * l; s[1][k] += v * r;
    }
  }
  const saw = (p, bright) => { let v = 0; for (let h = 1; h <= 6; h++) v += Math.sin(p * h) / h * Math.exp(-h / bright); return v; };

  // Je zwei Takte ein Akkord
  const DAY = [[46, 58, 62, 65, 69, 72], [48, 60, 64, 67, 69, 74], [50, 57, 62, 65, 69, 76], [45, 57, 60, 64, 67, 72]];
  // Nacht: Mollakkorde aus derselben Tonleiter, passend zum Tagesakkord der gleichen Stelle (g, a, d, a)
  const NIGHT = [[43, 50, 55, 58, 62, 65], [45, 52, 57, 60, 64, 67], [38, 50, 57, 62, 65, 69], [45, 52, 57, 60, 64, 67]];

  function pad(chords, bright) {
    const s = stem();
    chords.forEach((c, b) => c.slice(1).forEach((m, j) => {
      for (const side of [-1, 1]) {
        const f = hz(m) * (1 + side * 0.0025);
        put(s, b * 4, 5.2, 0.12, side * 0.7, t => {
          const env = Math.min(1, t / 0.9) * Math.min(1, (5.2 - t) / 1.2);
          return saw(2 * Math.PI * f * t, bright + 0.5 * Math.sin(t * 0.9 + j)) * env;
        });
      }
    }));
    return s;
  }
  function pluckTone(f, bright) {
    return t => saw(2 * Math.PI * f * t, 0.6 + bright * Math.exp(-t * 9)) * Math.exp(-t * 5.5) * Math.min(1, t * 400);
  }
  // Jeden Ton nur einmal berechnen, danach nur noch kopieren
  function once(len, fn) {
    const a = new Float32Array(Math.ceil(len * SR));
    for (let i = 0; i < a.length; i++) a[i] = fn(i / SR);
    return (t, i) => a[i] || 0;
  }
  function arp(chords, order, step, bright, up) {
    const s = stem(), notes = {};
    chords.forEach((c, b) => {
      for (let i = 0; i < 4 / step; i++) {
        const m = c[1 + order[i % order.length] % (c.length - 1)] + up;
        notes[m] = notes[m] || once(0.9, pluckTone(hz(m), bright));
        for (const [d, g, p] of [[0, 1, -0.25], [0.375, 0.35, 0.6], [0.75, 0.14, -0.6]])
          put(s, b * 4 + i * step + d, 0.9, 0.3 * g * (i % 4 ? 0.8 : 1), p, notes[m]);
      }
    });
    return s;
  }
  function bass(chords, hits, bright) {
    const s = stem();
    chords.forEach((c, b) => {
      for (let bar = 0; bar < 2; bar++) for (const [at, len, oct] of hits) {
        const f = hz((c[0] >= 45 ? c[0] - 12 : c[0]) + oct);
        put(s, b * 4 + bar * 2 + at, len, 0.6, 0, t => Math.tanh(1.6 * saw(2 * Math.PI * f * t, bright)) * Math.min(1, t * 150) * Math.min(1, (len - t) * 40) * Math.exp(-t * 1.2));
      }
    });
    return s;
  }
  const kick = t => Math.sin(2 * Math.PI * (48 * t + 9 * (1 - Math.exp(-t * 30)))) * Math.exp(-t * 9);
  const noiseHit = (decay, hp) => { let a = 0; return t => { const x = rnd(); a += (x - a) * hp; return (x - a) * Math.exp(-t * decay); }; };
  function light() {
    const s = stem();
    for (let i = 0; i < 64; i++) put(s, i * 0.25, 0.12, i % 2 ? 0.16 : 0.08, i % 4 < 2 ? 0.3 : -0.3, noiseHit(i % 8 === 7 ? 22 : 60, 0.6));
    for (let bar = 0; bar < 8; bar++) for (const a of [0, 1]) put(s, bar * 2 + a, 0.4, 0.55, 0, kick);
    return s;
  }
  function full() {
    const s = stem();
    for (let bar = 0; bar < 8; bar++) {
      for (const a of [0.5, 1.5, 1.75]) if (a !== 1.75 || bar % 2) put(s, bar * 2 + a, 0.4, 0.5, 0, kick);
      for (const a of [0.5, 1.5]) { put(s, bar * 2 + a, 0.35, 0.42, 0.1, noiseHit(16, 0.25)); put(s, bar * 2 + a, 0.2, 0.3, 0, t => Math.sin(2 * Math.PI * 190 * t) * Math.exp(-t * 25)); }
      for (let i = 0; i < 16; i++) put(s, bar * 2 + i * 0.125, 0.06, i % 4 === 2 ? 0.16 : 0.07, i % 2 ? 0.5 : -0.5, noiseHit(90, 0.7));
    }
    put(s, 0, 2.2, 0.28, 0, noiseHit(2.4, 0.5));
    return s;
  }
  const bell = f => t => (Math.sin(2 * Math.PI * f * t) + 0.4 * Math.sin(4 * Math.PI * f * t) * Math.exp(-t * 4) + 0.18 * Math.sin(2 * Math.PI * f * 3.01 * t) * Math.exp(-t * 8)) * Math.exp(-t * 2.6) * Math.min(1, t * 300);
  function lead() {
    const s = stem();
    // [Schlag, Länge, Ton] über acht Takte, d-Moll-Pentatonik
    const tune = [[0, 1.5, 74], [1.5, 1.5, 77], [3, 1, 79], [4, 3, 81], [7, 1, 79], [8, 1.5, 79], [9.5, 1.5, 76], [11, 1, 74], [12, 4, 72],
      [16, 1.5, 74], [17.5, 1.5, 77], [19, 1, 79], [20, 2, 81], [22, 2, 84], [24, 1.5, 84], [25.5, 1.5, 81], [27, 1, 79], [28, 3.5, 76]];
    for (const [b, d, m] of tune) for (const [dl, g, p] of [[0, 1, 0], [0.375, 0.3, 0.7], [0.75, 0.15, -0.7]]) {
      const f = hz(m), len = d * BEAT + 0.25;
      put(s, b * BEAT + dl, len, 0.3 * g, p, t => {
        const ph = 2 * Math.PI * f * t + 0.16 * Math.min(1, t * 2) * Math.sin(2 * Math.PI * 5.2 * t);
        return saw(ph, 1.6) * Math.min(1, t * 40) * Math.min(1, (len - t) * 5);
      });
    }
    return s;
  }
  // Das Hauptthema auf dem Instrument einer Stadt. Alle fünf teilen sich Tonleiter, Akkorde und Raster,
  // jedes hat eigene Töne, Lage und Seite, damit sie zusammen klingen statt zu verschwimmen.
  const wave = (p, parts) => { let v = 0; for (const [h, g] of parts) v += Math.sin(p * h) * g; return v; };
  function city(notes, up, side, tone, echo) {
    const s = stem();
    for (const [b, d, m] of notes) for (const [dl, g, p] of [[0, 1, side], [0.375, echo, -side], [0.75, echo * 0.45, side * 0.4]])
      put(s, b * BEAT + dl, tone.len ? tone.len : d * BEAT + 0.4, g * 0.3, p, tone(hz(m + up), d * BEAT + 0.4));
    return s;
  }
  const THEME = [[0, 1.5, 74], [1.5, 1.5, 77], [3, 1, 79], [4, 3, 81], [8, 1.5, 79], [9.5, 1.5, 76], [11, 1, 74], [12, 4, 72],
    [16, 1.5, 74], [17.5, 1.5, 77], [19, 1, 79], [20, 2, 81], [22, 2, 84], [24, 1.5, 84], [25.5, 1.5, 81], [27, 1, 79], [28, 3.5, 76]];
  const glass = f => t => wave(2 * Math.PI * f * t, [[1, 1], [2.76, 0.35 * Math.exp(-t * 5)], [5.4, 0.15 * Math.exp(-t * 12)]]) * Math.exp(-t * 2.2) * Math.min(1, t * 400);
  glass.len = 2.2;
  const wood = f => t => wave(2 * Math.PI * f * t, [[1, 1], [3.9, 0.4 * Math.exp(-t * 30)], [9.2, 0.12 * Math.exp(-t * 60)]]) * Math.exp(-t * 8) * Math.min(1, t * 900);
  wood.len = 0.8;
  const flute = (f, len) => { const air = smooth(0.35, 0.05); return t => {
    const v = 0.012 * Math.min(1, t * 2.5) * Math.sin(2 * Math.PI * 4.8 * t);
    return (wave(2 * Math.PI * f * t + v * 14, [[1, 1], [2, 0.22], [3, 0.08]]) + air() * 0.35) * Math.min(1, t * 9) * Math.min(1, (len - t) * 4); }; };
  const harp = f => t => saw(2 * Math.PI * f * t, 0.5 + 1.6 * Math.exp(-t * 6)) * Math.exp(-t * 2.8) * Math.min(1, t * 500);
  harp.len = 1.7;
  const choir = (f, len) => t => { let v = 0; for (const k of [-0.006, 0, 0.005]) v += wave(2 * Math.PI * f * (1 + k) * t + 0.1 * Math.sin(2 * Math.PI * 5 * t + k * 900), [[1, 1], [2, 0.5], [3, 0.35], [4, 0.1]]); return v * Math.min(1, t * 3) * Math.min(1, (len - t) * 3); };
  // Holz spielt gegen den Schlag, die Harfe zerlegt den Akkord, der Chor hält nur die Zieltöne
  const OFFBEAT = DAY.flatMap((c, b) => [0.5, 1.5, 2.25, 3.5, 4.5, 5.5, 6.25, 7].map((a, i) => [b * 8 + a, 0.5, c[2 + [0, 1, 2, 1, 3, 2, 1, 0][i]]]));
  const HARP = DAY.flatMap((c, b) => [0, 0.5, 1, 1.5, 2, 4, 4.5, 5, 5.5, 6].map((a, i) => [b * 8 + a, 1, c[1 + i % 5] + (i % 5 === 4 ? 0 : 12)]));
  const LONG = [[0, 4, 74], [4, 4, 77], [8, 4, 76], [12, 4, 72], [16, 4, 74], [20, 4, 81], [24, 4, 79], [28, 4, 76]];

  function pulse() {
    const s = stem();
    for (let bar = 0; bar < 8; bar++) for (const [a, g] of [[0, 1], [0.25, 0.65]]) put(s, bar * 2 + a, 0.5, 0.9 * g, 0, t => Math.sin(2 * Math.PI * (44 * t + 3 * (1 - Math.exp(-t * 25)))) * Math.exp(-t * 9));
    return s;
  }
  function smooth(cut, hp) {
    let a = 0, b = 0, c = 0;
    return () => { a += (rnd() - a) * cut; b += (a - b) * cut; c += (b - c) * hp; return b - c; };
  }
  function engine() {
    const s = [new Float32Array(SR * 2), new Float32Array(SR * 2)], air = smooth(0.12, 0.004);
    for (let i = 0; i < SR * 2; i++) {
      const t = i / SR; let v = 0;
      for (const [f, g] of [[64, 1], [96, 0.7], [128, 0.8], [192, 0.5], [256, 0.4], [384, 0.22], [512, 0.12]]) v += Math.sin(2 * Math.PI * f * t) * g;
      s[0][i] = s[1][i] = Math.tanh(v * 1.3 * (1 + 0.18 * Math.sin(2 * Math.PI * 16 * t))) + air();
    }
    return s;
  }
  function wind() {
    const s = [new Float32Array(SR * 5), new Float32Array(SR * 5)], F = SR, M = SR * 5;
    for (const ch of s) {
      const f = smooth(0.06, 0.004), raw = new Float32Array(M + F);
      for (let i = 0; i < M + F; i++) raw[i] = f();
      for (let i = 0; i < M; i++) ch[i] = i < F ? raw[i] * Math.sqrt(i / F) + raw[M + i] * Math.sqrt(1 - i / F) : raw[i];
    }
    return s;
  }
  function level(s, rms) {
    let e = 0; for (const ch of s) for (const v of ch) e += v * v;
    const k = rms / Math.sqrt(e / (2 * s[0].length));
    for (const ch of s) for (let i = 0; i < ch.length; i++) ch[i] *= k;
    return s;
  }
  function shot(len, parts) { const s = [new Float32Array(SR * len), new Float32Array(SR * len)]; for (const p of parts) put(s, ...p); return s; }

  // Name, gemeinsame Lautheit, Bauanleitung
  const STEMS = {
    flaeche: () => level(pad(DAY, 1.5), 0.050),
    zupfen: () => level(arp(DAY, [0, 2, 1, 3, 4, 3, 1, 2], 0.25, 2.6, 0), 0.040),
    bass: () => level(bass(DAY, [[0, 0.7, 0], [0.75, 0.2, 0], [1, 0.45, 0], [1.5, 0.22, 12], [1.75, 0.22, 0]], 1.6), 0.055),
    takt: () => level(light(), 0.040),
    schlagzeug: () => level(full(), 0.050),
    melodie: () => level(lead(), 0.045),
    nachtflaeche: () => level(pad(NIGHT, 0.9), 0.055),
    herzschlag: () => level(pulse(), 0.060),
    nachtmotiv: () => level(arp(NIGHT, [0, 2, 1, 3, 4, 3, 1, 2], 0.25, 1.2, 0), 0.032),
    stadt1: () => level(city(THEME, 12, -0.45, glass, 0.4), 0.024),
    stadt2: () => level(city(OFFBEAT, 0, 0.5, wood, 0.25), 0.026),
    stadt3: () => level(city(THEME, 0, 0.3, flute, 0.3), 0.026),
    stadt4: () => level(city(HARP, 0, -0.6, harp, 0.3), 0.024),
    stadt5: () => level(city(LONG, -12, 0, choir, 0.5), 0.030),
    motor: () => level(engine(), 0.050),
    wind: () => level(wind(), 0.035),
  };
  // Töne für Techniken: Tonleiter, die zu jedem Tagesakkord passt
  const LADDER = [74, 77, 79, 81, 84, 86, 89, 91];
  const SHOTS = {
    technik: i => shot(1.6, [[0, 1.3, 0.22, -0.2, bell(hz(LADDER[i]))], [0.12, 1.3, 0.1, 0.4, bell(hz(LADDER[i] + 12))]]),
    sturz: () => { const n = smooth(0.12, 0.01); return shot(1.6, [[0, 1.5, 2.2, 0, t => n() * Math.exp(-t * 4)], [0, 1.2, 0.35, 0, t => Math.sin(2 * Math.PI * (90 * t - 28 * t * t)) * Math.exp(-t * 4)]]); },
    leuchtturm: () => shot(5, [65, 69, 72, 77, 81, 84, 89].map((m, i) => [i * 0.125, 3.6, 0.13, (i % 3 - 1) * 0.6, bell(hz(m))]).concat([53, 60, 65, 69].map(m => [0.75, 4, 0.09, 0, t => saw(2 * Math.PI * hz(m) * t, 2.2) * Math.min(1, t * 6) * Math.exp(-t * 0.9)]))),
  };

  // Der eigentliche Plan: Spielzustand rein, Pegel (0 bis 1) je Schicht raus.
  const ramp = (x, a, b) => Math.max(0, Math.min(1, (x - a) / (b - a)));
  function mix(speed, flow, dark) {
    const day = Math.cos(dark * Math.PI / 2), night = Math.sin(dark * Math.PI / 2);
    return {
      flaeche: day * (1 - 0.35 * flow), zupfen: day * ramp(speed, 60, 200), bass: day * ramp(speed, 250, 450), takt: day * ramp(speed, 450, 750),
      schlagzeug: day * ramp(flow, 0.35, 0.6), melodie: day * ramp(flow, 0.7, 0.95),
      nachtflaeche: night, herzschlag: night * ramp(dark, 0.4, 0.9), nachtmotiv: night * ramp(speed, 60, 200),
      motor: 0.35 + 0.65 * ramp(speed, 0, 1200), wind: ramp(speed, 60, 2500),
    };
  }
  return { SR, LEN, STEMS, SHOTS, LADDER, mix };
})();
if (typeof module !== "undefined") module.exports = Synth;
