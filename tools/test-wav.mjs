// Test the exact code embedded in the portable HTML, without an audio device.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {Script} from 'node:vm';

const page = readFileSync('_build/Callmarks.html', 'utf8');
const script = page.split('<script>')[1].split('const $=id')[0];
const played = [];
class TestAudioContext {
  resume() { return Promise.resolve(); }
  createBuffer(channels, length, rate) {
    assert.deepEqual([channels,length,rate],[1,3,8000]);
    return {copyToChannel(data, channel) {
      assert.equal(channel,0);
      this.data = [...data];
    }};
  }
  createBufferSource() {
    return {
      start() { played.push(this); },
      stop() { this.stopped = true; },
      connect() { this.connected = true; },
      disconnect() { this.connected = false; },
    };
  }
}
const {wav, createPlayer} = new Script(script + '\n({wav, createPlayer});')
  .runInNewContext({AudioContext:TestAudioContext});

function fixture(bits, channels=2, count=16) {
  const bytes = bits / 8, stride = channels * bytes;
  const buf = Buffer.alloc(56 + count * stride + ((count * stride) & 1));
  buf.write('RIFF');
  buf.writeUInt32LE(buf.length - 8, 4);
  buf.write('WAVEJUNK', 8);
  buf.writeUInt32LE(3, 16); // Padded metadata preceding fmt.
  buf.write('fmt ', 24);
  buf.writeUInt32LE(16, 28);
  buf.writeUInt16LE(1, 32);
  buf.writeUInt16LE(channels, 34);
  buf.writeUInt32LE(8000, 36);
  buf.writeUInt32LE(8000 * stride, 40);
  buf.writeUInt16LE(stride, 44);
  buf.writeUInt16LE(bits, 46);
  buf.write('data', 48);
  buf.writeUInt32LE(count * stride, 52);
  for (let i = 0; i < count; ++i) {
    const base = 56 + i * stride;
    buf.writeIntLE(i, base, bytes);
    if (channels > 1) buf.writeIntLE(i === 3 ? -(2 ** (bits - 1)) : -i, base + bytes, bytes);
  }
  return buf;
}
function fileFor(buf) {
  const blob = new Blob([buf]);
  const reads = [];
  return {name: '池塘.wav', size: buf.length, reads,
    slice(a,b) {reads.push([a,b]); return blob.slice(a,b);}};
}
const label = '0.000250\t0.000625\tParus major'; // frame indices 2,3,4
for (const bits of [16,24]) {
  const file = fileFor(fixture(bits)), info = await wav.open(file);
  assert.equal(info.count,16);
  assert.ok(file.reads.every(([,end])=>end<=56));
  const scale = 2 ** (bits-1);
  const right = await wav.excerpt(info, 'd:\\birds\\池塘.wav', 2, label);
  assert.deepEqual([...right], [-2/scale, -1, -4/scale]);
  assert.deepEqual(file.reads.at(-1), [56+2*info.stride,56+5*info.stride]);
  assert.deepEqual([...(await wav.excerpt(info,'pool/池塘.wav',1,label))], [2/scale,3/scale,4/scale]);
  assert.deepEqual([...wav.envelope(right,1)[0]],[-1,-2/scale]);
  assert.equal((await wav.excerpt(info,file.name,1,'0.001999\t0.002000')).length,1);
  const n = file.reads.length;
  await assert.rejects(wav.excerpt(info,'lake.wav',1,label), /文件名/);
  await assert.rejects(wav.excerpt(info,file.name,3,label), /声道/);
  await assert.rejects(wav.excerpt(info,file.name,1,'0.000000\t0.002001'), /超出/);
  assert.equal(file.reads.length,n);
}
assert.equal((await wav.open(fileFor(fixture(24,1,5)))).count,5);
await assert.rejects(wav.open(fileFor(fixture(16).subarray(0,60))), /不完整/);
for (const [index,value,pattern] of [[0,0,/RIFF/],[32,3,/PCM/],[44,1,/声道/],[52,63,/完整/]]) {
  const buf=fixture(16);
  buf[index]=value;
  await assert.rejects(wav.open(fileFor(buf)),pattern);
}

// Simulate selection and cancellation while a segment is loading.
const dom = {}, button = {disabled:true};
const $ = id => dom[id] ??= {querySelectorAll:()=>[button], scrollIntoView(){}};
$('wave').width = 10;
$('wave').height = 10;
$('wave').getContext = () => ({clearRect(){}, fillRect(){}});
const player = createPlayer($, wav);
player.bind('池塘.wav',2);
$('audioFile').files = [fileFor(fixture(16))];
await $('audioFile').onchange();
assert.equal(button.disabled,false);
await player.view(label);
assert.equal($('preview').hidden,false);
assert.equal($('play').disabled,false);
assert.match($('clip').textContent,/Parus major/);
assert.equal(played.length,0);
await $('play').onclick();
assert.deepEqual(played[0].buffer.data,[-2/32768,-1,-4/32768]);
assert.equal($('play').disabled,true);
assert.equal($('stop').disabled,false);
$('stop').onclick();
assert.ok(played[0].stopped && !played[0].connected);
assert.equal($('play').disabled,false);
await $('play').onclick();
played[1].onended();
assert.equal($('stop').disabled,true);
const interrupted = $('play').onclick();
$('stop').onclick();
await interrupted;
assert.equal(played.length,2);
const pending = player.view(label);
player.clear();
await pending;
assert.equal($('preview').hidden,true);
assert.equal($('play').disabled,true);
assert.equal(button.disabled,true);
console.log('WAV checks passed: PCM16/24, channel isolation, seek bounds, malformed files, playback and cancellation');
