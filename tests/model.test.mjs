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

test('far and overlapping drops attach to an unobstructed monitor edge', () => {
 const rows = [{name:'A',x:0,y:0,mode:'1920x1080',scale:1,transform:0,enabled:true}, {name:'B',x:1920,y:0,mode:'1920x1080',scale:1,transform:0,enabled:true}];
 for (const [x,y] of [[9000,9000],[200,100],[-9000,300]]) {
  const b=model.move(rows,'B',x,y,30)[1];
  const vertical=(b.x===1920||b.x===-1920)&&b.y<1080&&b.y+1080>0;
  const horizontal=(b.y===1080||b.y===-1080)&&b.x<1920&&b.x+1920>0;
  assert.ok(vertical||horizontal);
 }
});
