// Read just the RIFF headers and the requested interleaved frames.
const wav = (() => {
  const tag = (v, i) => String.fromCharCode(...new Uint8Array(v.buffer, i, 4));
  async function read(file, pos, size) {
    const buf = await file.slice(pos, pos + size).arrayBuffer();
    if (buf.byteLength !== size) throw Error('录音文件不完整。');
    return new DataView(buf);
  }
  async function open(file) {
    const h = await read(file, 0, 12);
    if (tag(h, 0) !== 'RIFF' || tag(h, 8) !== 'WAVE') throw Error('请打开 RIFF 格式的 WAV 录音。');
    const limit = h.getUint32(4, true) + 8;
    if (limit > file.size) throw Error('录音文件不完整。');
    let format, data;
    for (let pos = 12, i = 0; pos + 8 <= limit && i < 512; i++) {
      const chunk = await read(file, pos, 8);
      const name = tag(chunk, 0), size = chunk.getUint32(4, true);
      pos += 8;
      if (pos + size > limit) throw Error('WAV 数据块长度有误。');
      if (name === 'fmt ') {
        if (size < 16 || format) throw Error('WAV 格式头有误。');
        const f = await read(file, pos, 16);
        const type = f.getUint16(0, true), channels = f.getUint16(2, true);
        const rate = f.getUint32(4, true), stride = f.getUint16(12, true);
        const bits = f.getUint16(14, true);
        if (type !== 1 || ![16, 24].includes(bits)) throw Error('请选择 16 或 24 位的 PCM WAV 录音。');
        if (rate < 8000 || rate > 96000) throw Error('支持的采样率为 8 至 96 kHz。');
        if (!channels || stride !== channels * bits / 8 || f.getUint32(8, true) !== rate * stride)
          throw Error('WAV 声道或字节速率有误。');
        format = {rate, channels, stride, bytes: bits / 8};
      } else if (name === 'data') {
        data = {pos, size};
      }
      if (format && data) break;
      pos += size + (size & 1);
    }
    if (!format || !data || !data.size || data.size % format.stride)
      throw Error('找不到完整的 PCM 录音。');
    return {file, ...format, offset: data.pos, count: data.size / format.stride};
  }
  function match(info, path, channel) {
    const base = path.split(/[\\/]/).pop();
    if (info.file.name !== base) throw Error('文件名与检测表不符，请选择 ' + base + '。');
    if (!Number.isInteger(channel) || channel < 1 || channel > info.channels)
      throw Error('这段录音没有声道 ' + channel + '。');
  }
  async function excerpt(info, path, channel, label) {
    match(info, path, channel);
    const bounds = cm.frames(label, info.rate, info.count);
    if (bounds.startsWith('!')) throw Error('标注超出录音时长，请核对检测表与原录音。');
    const [first, stop] = bounds.split('\t').map(Number);
    const n = stop - first, bytes = n * info.stride;
    if (bytes > 32 * 1024 * 1024 || n > 8 * 1024 * 1024)
      throw Error('片段过长，请缩小允许间隔，或下载标签后在 Audacity 中复听。');
    const v = await read(info.file, info.offset + first * info.stride, bytes);
    const samples = new Float32Array(n);
    for (let i = 0, k = (channel - 1) * info.bytes; i < n; i++, k += info.stride) {
      samples[i] = info.bytes === 2 ? v.getInt16(k, true) / 32768 :
        (v.getInt16(k + 1, true) * 256 + v.getUint8(k)) / 8388608;
    }
    return samples;
  }
  // Preserve short peaks even when a pixel represents many frames.
  function envelope(samples, width) {
    const bins = Math.min(width, samples.length), pairs = [];
    for (let i = 0; i < bins; i++) {
      const from = Math.floor(i * samples.length / bins);
      const to = Math.floor((i + 1) * samples.length / bins);
      let lo = samples[from], hi = lo;
      for (let j = from + 1; j < to; j++) {
        lo = Math.min(lo, samples[j]);
        hi = Math.max(hi, samples[j]);
      }
      pairs.push([lo, hi]);
    }
    return pairs;
  }
  return {open, match, excerpt, envelope};
})();
