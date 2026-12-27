"""Cross-check a local copy of BirdNET's 120 s example against Python's wave reader."""
import hashlib
import pathlib
import subprocess
import sys
import wave

ROOT = pathlib.Path(__file__).resolve().parents[1]
SHA256 = "df312b45bc82ce4c638c3e9e09d748702ea14a91ec29e4e8e0676d3e3e015fd7"

# Feed the built page a combined Raven table with a 60 s global offset.
# Spacing the selections across three keys keeps adjacent labels separate.
DRIVER = r"""
const {readFileSync} = require('node:fs');
const {Script} = require('node:vm');
const page = readFileSync('_build/Callmarks.html','utf8');
const source = page.split('<script>')[1].split('const $=id')[0];
const {cm, wav} = new Script(source + '\n({cm,wav});').runInNewContext();
async function run() {
  const file = new Blob([readFileSync(process.argv[1])]);
  file.name = 'soundscape.wav';
  const info = await wav.open(file);
  let table = 'Begin Path\tChannel\tScientific Name\tBegin Time (s)\tEnd Time (s)\tFile Offset (s)\tConfidence\n';
  for (let i=0; i<120; i++) {
    table += [file.name, 1, 'test'+i%3, i+60, i+61, i, 1].join('\t')+'\n';
  }
  const labels = cm.render(table, file.name, 1, 0.5, 0).trimEnd().split('\n');
  if (labels.length !== 120) throw Error('Unexpected label count');
  for (const line of labels) {
    const values = await wav.excerpt(info, file.name, 1, line);
    if (values.length !== 48000) throw Error('Wrong frame count: '+line);
    const buf = Buffer.alloc(values.length * 2);
    for (let i=0; i<values.length; i++) buf.writeInt16LE(values[i]*32768, i*2);
    process.stdout.write(buf);
  }
}
run().catch(e=>{console.error(e);process.exitCode=1});
"""

if len(sys.argv) != 2:
    raise SystemExit("Usage: python tools/verify-soundscape.py PATH_TO_SOUNDSCAPE_WAV")
path = pathlib.Path(sys.argv[1]).resolve()
if hashlib.sha256(path.read_bytes()).hexdigest() != SHA256:
    raise SystemExit("Expected BirdNET's example recording at the revision in README.md")
with wave.open(str(path), "rb") as recording:
    reference = recording.readframes(recording.getnframes())
actual = subprocess.run(
    ["node", "-e", DRIVER, str(path)], cwd=ROOT, check=True, stdout=subprocess.PIPE
).stdout
if actual != reference:
    raise SystemExit("The joined PCM excerpts differ from the reference")
print(f"120 one-second windows, {len(actual) // 2:,} PCM samples, exact match")
