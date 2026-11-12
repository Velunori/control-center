import fs from 'node:fs';
import vm from 'node:vm';
import test from 'node:test';
import assert from 'node:assert/strict';
const model = vm.createContext({});
vm.runInContext(fs.readFileSync(new URL('../Model.js', import.meta.url), 'utf8'), model);
test('scaled and rotated screens use logical geometry', () => {
    assert.equal(JSON.stringify(model.logicalSize({mode: '1920x1080@60', scale: 1.5, transform: 1})), JSON.stringify({width: 720, height: 1280}));
});
test('drag snapping preserves other monitors and the input draft', () => {
    const rows = [{name: 'A', x: 0, y: 0, mode: '1920x1080@60', scale: 1, transform: 0, enabled: true}, {name: 'B', x: 2000, y: 0, mode: '1920x1080@60', scale: 1, transform: 0, enabled: true}];
    const moved = model.move(rows, 'B', 1911, 9, 30);
    assert.equal(moved[1].x, 1920); assert.equal(moved[1].y, 0); assert.equal(rows[1].x, 2000);
});
