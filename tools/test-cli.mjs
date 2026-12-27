import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';

const sample = 'Start (s),End (s),Scientific name,Confidence,File\n' +
  '0,3,jay,0.5,"林地,1.wav"\n2,5,jay,0.8,"林地,1.wav"\n';
function run(args,input=sample,expected=0) {
  const cmd=fileURLToPath(new URL('callmarks.mjs',import.meta.url));
  const result=spawnSync(process.execPath,[cmd,...args],{input,encoding:'utf8'});
  assert.equal(result.status,expected,result.stderr);
  if(expected) assert.equal(result.stdout,'');
  return expected ? result.stderr : result.stdout;
}
assert.equal(run(['tracks','-']),'1\t林地,1.wav\n');
assert.equal(run(['labels','-','--recording','林地,1.wav']),'0.000000\t5.000000\tjay\n');
assert.match(run(['log','-']),/0\.8\t2\t1,2/);
assert.match(run(['budget','-','--seconds','3']),/0.8\t3000000\t1/);
assert.match(run(['labels','-','--recording','other'],sample,1),/No such/);
assert.match(run(['log','-','--cutoff','NaN'],sample,1),/Invalid/);
assert.match(run(['tracks','-'],'bad header',1),/Line 1/);
assert.match(run(['budget','-','--seconds','2'],sample,1),/No nonempty/);
console.log('8 CLI checks passed');
