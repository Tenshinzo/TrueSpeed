// Rechnet die Musikschichten aus und legt sie als Ogg in assets/music ab.
// node tools/music/render.js   (braucht ffmpeg), einzelne Schichten: Namen anhängen
const fs = require("fs"), path = require("path"), os = require("os");
const { execFileSync } = require("child_process");
const S = require("./synth.js");
const OUT = path.join(__dirname, "../../assets/music");
const GAIN = 1.8; // für alle Schichten gleich, damit das Verhältnis der Hörprobe bleibt
const NAMES = ["flaeche", "zupfen", "bass", "takt", "schlagzeug", "melodie", "nachtflaeche", "herzschlag", "nachtmotiv",
  "stadt1", "stadt2", "stadt3", "stadt4", "stadt5"];

function wav(ch) {
  const n = ch[0].length, b = Buffer.alloc(44 + n * 4);
  b.write("RIFF", 0); b.writeUInt32LE(36 + n * 4, 4); b.write("WAVEfmt ", 8);
  b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(2, 22); b.writeUInt32LE(S.SR, 24);
  b.writeUInt32LE(S.SR * 4, 28); b.writeUInt16LE(4, 32); b.writeUInt16LE(16, 34);
  b.write("data", 36); b.writeUInt32LE(n * 4, 40);
  let top = 0;
  for (let i = 0; i < n; i++) for (let c = 0; c < 2; c++) {
    const v = ch[c][i] * GAIN; top = Math.max(top, Math.abs(v));
    b.writeInt16LE(Math.round(Math.max(-1, Math.min(1, v)) * 32767), 44 + i * 4 + c * 2);
  }
  return [b, top];
}

fs.mkdirSync(OUT, { recursive: true });
const dir = fs.mkdtempSync(path.join(os.tmpdir(), "musik-"));
for (const name of process.argv.length > 2 ? process.argv.slice(2) : NAMES) {
  const [data, top] = wav(S.STEMS[name]());
  const file = path.join(dir, name + ".wav");
  fs.writeFileSync(file, data);
  execFileSync("ffmpeg", ["-v", "error", "-y", "-i", file, "-c:a", "libvorbis", "-q:a", "4", path.join(OUT, name + ".ogg")]);
  console.log(name, "Spitze", top.toFixed(2));
}
fs.rmSync(dir, { recursive: true });
