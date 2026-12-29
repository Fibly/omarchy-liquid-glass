import test from 'node:test';
import assert from 'node:assert/strict';
import {createRequire} from 'node:module';
import {readFileSync} from 'node:fs';
import vm from 'node:vm';

const require = createRequire(import.meta.url);
const kit = require('../components/plugins/fibly.bar/LayoutKit.js');
const metrics = require('../components/plugins/fibly.resources/Metrics.js');
const power = require('../components/plugins/fibly.bar/widgets/PowerModel.js');

function surface(file) {
  const code = readFileSync(new URL('../components/plugins/fibly.notifications/' + file, import.meta.url), 'utf8');
  const env = {};
  vm.runInNewContext(code.replace(/^\.(?:pragma|import).*$/gm, ''), env);
  return env;
}

const catalog = Object.fromEntries(['omarchy.clock', 'fibly.indicators', 'fibly.workspaces', 'omarchy.tray',
  'omarchy.monitor', 'omarchy.power', 'fibly.resources', 'fibly.menu'].map(k => [k, {name: k}]));

function desktop() {
  const raw = {
    left: [{id: 'omarchy.clock', format: 'HH:mm'}, {id: 'fibly.indicators', modular: true}],
    centerBegin: [], center: ['fibly.workspaces'], centerEnd: [],
    right: [{id: 'omarchy.tray'}, {id: 'fibly.resources'}, {id: 'omarchy.power'}],
    tray: [{id: 'omarchy.monitor'}, ...kit.controls.map(k => ({...kit.single(k), popout: 'controls'}))],
  };
  return {raw, layout: kit.decode(raw), store: []};
}

test('all nine controls survive a shell.json round trip with order and metadata', () => {
  const {raw, layout} = desktop();
  assert.deepEqual(kit.encode(layout), raw);
  assert.deepEqual(layout.quick.map(kit.token), kit.controls);
  assert.equal(kit.heading(layout.quick.at(-1), catalog), 'Passwordless sudo');
  assert.equal(kit.token(layout.tray[0]), 'omarchy.monitor');
  assert.equal(kit.heading(layout.left[0], catalog), 'Clock');
  assert.equal(kit.find(layout, 'omarchy.power').index, kit.find(layout, 'fibly.resources').index + 1);
});

test('a nested control can be pinned, transferred and restored alone', () => {
  const {layout, store} = desktop();
  assert.ok(kit.move(layout, store, 'quick', 2, 'right', 0));
  assert.equal(kit.token(layout.right[0]), 'Dnd');
  assert.ok(kit.move(layout, store, 'right', 0, 'tray', 1));
  assert.equal(kit.encode(layout).tray[1].popout, undefined);
  assert.ok(kit.remove(layout, store, 'tray', 1));
  const item = kit.available(layout, store, catalog).find(a => a.key === 'Dnd');
  assert.equal(item.region, 'tray');
  assert.ok(kit.add(layout, store, item, 'tray', 1));
  assert.equal(kit.add(layout, store, item, 'quick', 2), false);
  assert.equal(store.length, 0);
});

test('group removal remembers its contents, rejects recursion and restores order', () => {
  const {layout, store, raw} = desktop();
  assert.equal(kit.move(layout, store, 'left', 1, 'tray', 0), false);
  assert.equal(kit.move(layout, store, 'right', 0, 'quick', 0), false);
  assert.ok(kit.remove(layout, store, 'left', 1));
  assert.equal(layout.quick.length, 0);
  const group = kit.available(layout, store, catalog).find(a => a.key === 'fibly.indicators');
  assert.equal(group.saved, 0);
  assert.ok(kit.add(layout, store, group, group.region, group.index));
  assert.deepEqual(kit.encode(layout), raw);
  assert.deepEqual(store, []);
});

test('no quick controls are offered without their plugin', () => {
  const layout = kit.decode({left: ['omarchy.clock']});
  const entries = kit.available(layout, [], {'omarchy.clock': {}, 'omarchy.tray': {}});
  assert.deepEqual(entries.map(a => a.key), ['omarchy.tray']);
  assert.equal(kit.allowed({id: 'omarchy.clock'}, 'quick', {}), false);
});

test('2,000 reproducible layout operations do not lose widgets or duplicate a control', () => {
  let seed = 42;
  const rand = n => Math.floor(((seed = (Math.imul(1664525, seed) + 1013904223) >>> 0) / 2 ** 32) * n);
  const {layout, store} = desktop();
  const keys = () => kit.sections.flatMap(s => layout[s].map(kit.token))
    .concat(store.map(r => kit.token(r.entry))).sort();
  const initial = keys();
  for (let n = 0; n < 2000; n++) {
    const active = kit.sections.filter(s => layout[s].length);
    const from = active[rand(active.length || 1)];
    const to = kit.sections[rand(kit.sections.length)];
    const index = from ? rand(layout[from].length) : 0;
    if (store.length && (rand(4) === 0 || !from)) {
      const saved = kit.available(layout, store, catalog).filter(a => a.saved >= 0);
      const item = saved[rand(saved.length)];
      kit.add(layout, store, item, to, rand(layout[to].length + 1));
    } else if (rand(4) === 0) {
      kit.remove(layout, store, from, index);
    } else {
      kit.move(layout, store, from, index, to, rand(layout[to].length + 1));
    }
    assert.deepEqual(keys(), initial, 'step ' + n);
    assert.deepEqual(kit.decode(kit.encode(layout)), layout);
    for (const s of ['quick', 'tray']) {
      if (layout[s].length) assert.ok(kit.find(layout, s === 'quick' ? 'fibly.indicators' : 'omarchy.tray'));
      assert.equal(layout[s].some(e => kit.host(e)), false);
    }
  }
});

test('Linux counters ignore guest CPU times, loopback traffic and cache memory', () => {
  const first = metrics.cpu("cpu  100 5 30 500 50 5 10 0 9 9\ncpu0  1\ncpu1  1");
  const second = metrics.cpu("cpu  125 5 30 575 50 5 10 0 99 99\ncpu0 0\ncpu1 0");
  assert.equal(first.threads, 2);
  assert.equal(metrics.load(first, second), .25);
  assert.equal(metrics.load(first, first), null);
  assert.equal(metrics.load(second, first), null);
  assert.equal(metrics.cpu(''), null);
  assert.deepEqual(metrics.memory("MemTotal: 2048 kB\nMemFree: 20 kB\nMemAvailable: 512 kB\n"),
    {used: 1536 * 1024, total: 2048 * 1024});
  assert.equal(metrics.memory('MemTotal: 0 kB'), null);
  assert.deepEqual(metrics.disk('1B-blocks Used\n 2000 123\n'), {total: 2000, used: 123});
  assert.deepEqual(metrics.network('lo: 100 0 0 0 0 0 0 0 900\nwlan0: 12 0 0 0 0 0 0 0 7\n', 100),
    {down: 12, up: 7, time: 100});
});

test('no battery history differs from an actual zero percent reading', () => {
  const time = 3600 * 240;
  const empty = power.usageChart({}, time);
  const recorded = power.usageChart({[time]: {level: 0}, [time - 7200]: {level: 8}}, time);
  assert.equal(empty.columns.length, 24);
  assert.equal(empty.columns.some(h => h.level >= 0), false);
  assert.equal(recorded.columns.at(-1).measured, true);
  assert.equal(recorded.columns.at(-1).level, 0);
  assert.equal(recorded.columns.at(-2).level, 4);
});

test('expanded notifications separate correctly and clear the occupied edge', () => {
  const layout = surface('Layout.js'), delivery = surface('Delivery.js');
  const rows = Array.from({length: 5}, (_, k) => ({key: 'r' + k, source: k < 4 ? 'Mail' : 'Editor'}));
  const hidden = layout.compute(rows, {});
  assert.equal(hidden.placements.r3.hidden, true);
  const cards = layout.compute(rows, {expanded: true, gap: 6, deckGap: 12, heightOf: () => 54});
  assert.equal(cards.placements.r1.y, 60);
  assert.equal(cards.placements.r4.y, 246);
  assert.equal(cards.height, 300);
  assert.equal(delivery.deckMargins('top', 40, 10).top, 50);
  assert.equal(delivery.deckMargins('right', 40, 10).right, 50);
  assert.equal(delivery.deckMargins('bottom', 40, 10).top, 10);
});

test('restore a removed third-party widget after the registry drops its active instance', () => {
  const {layout, store} = desktop();
  const original = {id: 'vendor.clock', location: 'UTC', offsets: [2, 3, 9]};
  layout.right.splice(1, 0, original);
  assert.ok(kit.remove(layout, store, 'right', 1));
  const installed = [{id: original.id, name: 'Travel clock', kinds: ['bar-widget'], enabled: false}];
  const pick = kit.available(layout, store, kit.catalogue(installed, {}, store)).find(i => i.key === original.id);
  assert.equal(pick.title, 'Travel clock');
  assert.equal(pick.index, 1);
  assert.ok(!kit.available(layout, store, kit.catalogue([], {}, store)).some(i => i.key === original.id));
  assert.ok(kit.add(layout, store, pick, pick.region, pick.index));
  assert.deepEqual(layout.right[1], original);
  assert.deepEqual(store, []);
});
