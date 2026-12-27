// Build a standalone HTML file without fetching dependencies at page load.
import { readFileSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';
import { Script } from 'node:vm';
import { strict as assert } from 'node:assert';

const read = path => readFileSync(path, 'utf8').replaceAll('\r\n','\n');
const home = process.env.MOON_TOOLCHAIN_ROOT || process.env.MOON_HOME || join(homedir(),'.moon');
const core = process.argv[2] || join(home,'lib','core');
const bundle = read('_build/js/release/build/bridge/bridge.js');
const last = bundle.match(/export\s*\{([^}]+)\}\s*;?\s*$/);
assert.ok(last, 'Expected Named ESM exports from the MoonBit compiler');
const names = last[1].split(',').map(pair => {
  const [symbol, name=symbol] = pair.trim().split(/\s+as\s+/);
  return [name,symbol];
});
assert.deepEqual(names.map(n=>n[0]).sort(), ['budget','frames','logbook','recordings','render']);
const lib = bundle.slice(0,last.index)+'\nreturn {'+names.map(([n,v])=>n+':'+v).join(',')+'};';
assert.doesNotMatch(lib, /<\/script/i);
const sample = read('examples/pond.tsv');
const audio = read('web/wav.js') + '\n' + read('web/player.js');
assert.doesNotMatch(audio, /<\/script/i);
const notices = ['LICENSE',join(core,'LICENSE'),join(core,'NOTICE')].map(read).join('\n\n')
  .replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;');
const output = read('web/index.template.html')
  .replace('@LIB@',()=>lib)
  .replace('@AUDIO@',()=>audio)
  .replace('@EXAMPLE@',()=>JSON.stringify(sample).replaceAll('<','\\u003c'))
  .replace('@LICENSE@',()=>notices);
const script=output.split('<script>')[1].split('</script>')[0];
new Script(script);
const cm = new Script(script.slice(0,script.indexOf('const $=id'))+'\ncm;').runInNewContext();
assert.equal(cm.render(sample,'pond.wav',1,0.5,0),'2.000000\t7.000000\tParus major\n');
assert.equal(cm.recordings(sample),'1\tdawn.wav\n1\tpond.wav\n');
assert.equal(cm.budget(sample,5),'0.94\t3000000\t1\n');
assert.match(cm.logbook(sample,0.5,0),/pond\.wav/);
assert.match(cm.recordings('bad'),/^!1/);
assert.equal(cm.frames(cm.render(sample,'pond.wav',1,0.5,0),48000,336000),'96000\t336000');
assert.equal(cm.render('Start (s),End (s),File,Confidence,Scientific name\n0,3,湖.wav,0.5,jay','湖.wav',1,0.5,0),'0.000000\t3.000000\tjay\n');
writeFileSync('_build/Callmarks.html',output,'utf8');
console.log('Built _build/Callmarks.html and checked its embedded converter');
