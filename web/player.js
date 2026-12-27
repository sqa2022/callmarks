function createPlayer($, wav) {
  const picker = $('audioFile'), status = $('audioStatus'), panel = $('preview');
  const play = $('play'), stopButton = $('stop'), canvas = $('wave');
  let path, channel, info, context, source, selection;
  let revision = 0;
  function stop() {
    if (source) {
      source.onended = null;
      source.stop();
      source.disconnect();
      source = null;
    }
    play.disabled = !selection;
    stopButton.disabled = true;
  }
  function cancel() {
    revision++;
    selection = null;
    stop();
    panel.hidden = true;
    for (const button of $('rows').querySelectorAll('button')) button.disabled = true;
  }
  function clear() {
    cancel();
    path = info = null;
    picker.value = '';
    $('audioBox').hidden = true;
  }
  function bind(file, ch) {
    if (file !== path) clear();
    path = file;
    channel = ch;
    $('audioBox').hidden = false;
    const base = path.split(/[\\/]/).pop();
    status.textContent = '选取 ' + base + '，再点表中的“波形”。请核对同名文件所在的目录。';
    if (!info) return;
    try {
      wav.match(info, path, channel);
      status.textContent = base + ' · 声道 ' + channel + ' / ' + info.channels + ' · ' +
        info.rate / 1000 + ' kHz · ' + (info.count / info.rate).toFixed(2) + ' 秒';
      for (const button of $('rows').querySelectorAll('button')) button.disabled = false;
    } catch (e) { status.textContent = e.message; }
  }
  picker.onchange = async () => {
    const file = picker.files[0];
    if (!file) return;
    cancel();
    info = null;
    const expected = path;
    picker.value = '';
    if (file.name !== path.split(/[\\/]/).pop()) {
      status.textContent = '文件名与检测表不符，请选择 ' + path.split(/[\\/]/).pop() + '。';
      return;
    }
    status.textContent = '正在读取录音信息…';
    const token = revision;
    try {
      const data = await wav.open(file);
      if (token !== revision || expected !== path) return;
      info = data;
      bind(path, channel);
    } catch (e) {
      if (token === revision) status.textContent = e.message;
    }
  };
  function draw(samples) {
    const ctx = canvas.getContext('2d'), mid = canvas.height / 2;
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    ctx.fillStyle = '#bbb';
    ctx.fillRect(0, mid, canvas.width, 1);
    ctx.fillStyle = '#111';
    const bins = wav.envelope(samples, canvas.width);
    const step = canvas.width / bins.length;
    const scale = mid / Math.max(0.000001, ...bins.map(([a,b]) => Math.max(-a,b)));
    bins.forEach(([lo,hi], i) => {
      ctx.fillRect(i * step, mid - hi * scale, step, Math.max(1, (hi - lo) * scale));
    });
  }
  async function view(line) {
    const token = ++revision;
    selection = null;
    stop();
    panel.hidden = true;
    status.textContent = '正在读取片段…';
    try {
      const audio = await wav.excerpt(info, path, channel, line);
      if (token !== revision) return;
      bind(path, channel);
      const [a,b,name] = line.split('\t');
      $('clip').textContent = name + ' · 第 ' + Number(a) + ' 至 ' + Number(b) + ' 秒';
      draw(audio);
      selection = audio;
      panel.hidden = false;
      play.disabled = false;
      panel.scrollIntoView({block:'nearest'});
    } catch (e) { if (token === revision) status.textContent = e.message; }
  }
  play.onclick = async () => {
    if (!selection || play.disabled) return;
    const token = ++revision;
    play.disabled = true;
    stopButton.disabled = false;
    try {
      context ??= new AudioContext();
      await context.resume();
      if (token !== revision) return;
      const buffer = context.createBuffer(1, selection.length, info.rate);
      buffer.copyToChannel(selection, 0);
      const node = context.createBufferSource();
      node.buffer = buffer;
      node.connect(context.destination);
      node.onended = () => {
        node.disconnect();
        if (source === node) {
          source = null;
          stopButton.disabled = true;
          play.disabled = false;
        }
      };
      node.start();
      source = node;
    } catch {
      if (token === revision) {
        stop();
        status.textContent = '浏览器无法播放这段录音，可以下载标签后在 Audacity 中复听。';
      }
    }
  };
  stopButton.onclick = () => { revision++; stop(); };
  return {cancel, clear, bind, view};
}
