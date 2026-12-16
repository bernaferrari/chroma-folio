// Exercise the distributed entry points including the stdio handshake.
import { strict as assert } from 'node:assert';
import { spawn, execFileSync, spawnSync } from 'node:child_process';
import { createInterface } from 'node:readline';

const binary = process.argv[2];
const native = (...args) => JSON.parse(execFileSync(binary, [...args, '--json']));
const node = (...args) => JSON.parse(execFileSync('node', ['node/cli.cjs', ...args, '--json']));
const manifest = native('manifest');
const seed = 'E8A317';
for(const args of [['generate','--seed',seed],['compare','--seed',seed]]) {
  assert.deepEqual(node(...args),native(...args));
}
const palette = native('generate','--seed',seed);
const preview = execFileSync('node',['node/cli.cjs','preview','--input','-'],{input:JSON.stringify(palette)});
assert.equal(preview.toString().trim(),palette.url);
const invalid=spawnSync(binary,['generate','--seed','bad','--json']);
assert.equal(invalid.status,64);
assert.match(JSON.parse(invalid.stderr).error,/hex/);

const server = spawn(binary, ['mcp'], {stdio: ['pipe', 'pipe', 'inherit']});
const lines = createInterface({input: server.stdout})[Symbol.asyncIterator]();
let id = 0;
const send = body => server.stdin.write(JSON.stringify({jsonrpc:'2.0', ...body}) + '\n');
async function call(method, params = {}) {
  send({id: ++id, method, params});
  while (true) {
    const {done, value: line} = await lines.next();
    if (done) break;
    const message = JSON.parse(line);
    if (message.id !== id) continue;
    assert(!message.error, JSON.stringify(message.error));
    return message.result;
  }
  assert.fail('MCP server disconnected');
}
const timer = setTimeout(() => server.kill(), 15000);
try {
  await call('initialize', {protocolVersion:'2025-06-18',capabilities:{},clientInfo:{name:'check',version:'1'}});
  send({method:'notifications/initialized'});
  const {tools} = await call('tools/list');
  assert.equal(tools.length, 5);
  for (const [command, {tool}] of Object.entries(manifest.commands)) {
    assert(tools.some(t => t.name === tool));
    const result = await call('tools/call', {name:tool, arguments:{seed}});
    assert.deepEqual(result.structuredContent, native(command, '--seed', seed));
  }
  const invalid = await call('tools/call', {name:'generate_palette', arguments:{seed:'bad'}});
  assert(invalid.isError);
} finally {
  clearTimeout(timer);
  server.kill();
}
