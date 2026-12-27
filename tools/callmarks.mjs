#!/usr/bin/env node
import { readFileSync } from 'node:fs';
import { parseArgs } from 'node:util';

const usage = [
  'callmarks tracks INPUT',
  'callmarks labels INPUT --recording PATH [--channel 1] [--cutoff 0.5] [--gap-ms 0]',
  'callmarks log INPUT [--cutoff 0.5] [--gap-ms 0]',
  'callmarks budget INPUT --seconds 600',
  'Use - for standard input. Output is UTF-8. Times in the budget result are microseconds.',
].join('\n');

function numeric(value, key, min, max, integral = true) {
  const n = Number(value);
  if (!value?.trim() || !Number.isFinite(n) || n < min || n > max || (integral && !Number.isInteger(n))) {
    throw Error('Invalid --' + key);
  }
  return n;
}

function check(text) {
  if (text.startsWith('!')) throw Error(text.replace(/^!(\d+) /, (_, i) => i === '0' ? '' : 'Line ' + i + ': '));
  return text;
}

function run() {
  const str = {type: 'string'};
  const { values, positionals } = parseArgs({
    options: {recording:str, channel:str, cutoff:str, 'gap-ms':str, seconds:str, help:{type:'boolean'}},
    allowPositionals:true,
  });
  if (values.help) return usage + '\n';
  const [mode, path] = positionals;
  const modes = { tracks:[], labels:['recording','channel','cutoff','gap-ms'], log:['cutoff','gap-ms'], budget:['seconds'] };
  if (positionals.length !== 2 || !Object.hasOwn(modes, mode)) throw Error(usage);
  for (const k of Object.keys(values)) {
    if (!modes[mode].includes(k)) throw Error('Unexpected --' + k + ' for ' + mode);
  }
  const data = new TextDecoder('utf-8', {fatal:true}).decode(readFileSync(path === '-' ? 0 : path));
  const cutoff = numeric(values.cutoff ?? '0.5','cutoff',0,1,false);
  const pause = numeric(values['gap-ms'] ?? '0','gap-ms',0,2147483647);
  if (mode === 'log') return check(core.logbook(data,cutoff,pause));
  if (mode === 'budget') {
    const n = numeric(values.seconds,'seconds',0,2147483647);
    const out = check(core.budget(data,n));
    if (!out) throw Error('No nonempty score threshold fits this budget.');
    return 'cutoff\tplayback_us\twindows\n' + out;
  }
  const tracks = check(core.recordings(data));
  if (mode === 'tracks') return tracks;
  const channel = numeric(values.channel ?? '1','channel',1,2147483647);
  if (!values.recording || !tracks.split('\n').includes(channel + '\t' + values.recording)) {
    throw Error('No such recording and channel. Run tracks to list the exact keys.');
  }
  return check(core.render(data,values.recording,channel,cutoff,pause));
}

let core;
try {
  const build = new URL('../_build/js/release/build/bridge/bridge.js', import.meta.url);
  const code = readFileSync(build);
  core = await import('data:text/javascript;base64,' + code.toString('base64'));
  process.stdout.write(run());
} catch (e) {
  console.error(core ? e.message : 'Build the adapter first: moon build --target js --release bridge');
  process.exitCode = 1;
}
