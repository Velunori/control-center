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

test('corner and center magnets expose alignment guides without mutating the draft', () => {
 const rows = [{name:'A',x:0,y:0,mode:'2560x1440',scale:1,transform:0,enabled:true}, {name:'B',x:2560,y:0,mode:'1920x1080',scale:1,transform:0,enabled:true}];
 for (const [y,expected] of [[12,0],[168,180],[349,360]]) {
  const preview=model.placement(rows,'B',2570,y,30,false);
  assert.equal(preview.rows[1].x,2560);
  assert.equal(preview.rows[1].y,expected);
  assert.ok(preview.guides.some(g=>g.axis==='y'));
 }
 const free=model.placement(rows,'B',6000,1200,30,true);
 assert.equal(free.rows[1].x,6000); assert.equal(free.rows[1].y,1200);
 assert.equal(free.guides.length,0); assert.equal(rows[1].y,0);
});
test('scaled portrait screens align on logical corners and avoid a third output', () => {
 const rows=[{name:'A',x:0,y:0,mode:'2560x1440',scale:1,transform:0,enabled:true}, {name:'B',x:2560,y:0,mode:'1920x1080',scale:1.5,transform:1,enabled:true}, {name:'C',x:-1920,y:0,mode:'1920x1080',scale:1,transform:0,enabled:true}];
 const preview=model.placement(rows,'B',2570,150,30,false);
 assert.equal(preview.rows[1].y,160);
 assert.equal(preview.rows[1].x,2560);
 const blocked=model.placement(rows,'B',-700,0,30,false).rows[1];
 assert.ok(blocked.x>=2560||blocked.y>=1080||blocked.y+1280<=0||blocked.x+720<=-1920);
});

test('resolution and Hz choices retain supported raw modes and deduplicate labels', () => {
 const row={mode:'2560x1440@143.97301',modes:['2560x1440@143.97','2560x1440@60','1920x1080@60','1920x1080@120']};
 assert.equal(JSON.stringify(model.resolutions(row)),JSON.stringify(['2560x1440','1920x1080']));
 const rates=model.refreshOptions(row,'2560x1440');
 assert.equal(rates.length,2); assert.equal(rates[0].label,'143.97 Hz');
 assert.equal(rates[0].mode,row.mode);
 assert.equal(model.modeForResolution(row,'1920x1080'),'1920x1080@120');
 assert.equal(model.modeForResolution({...row,mode:'2560x1440@60'},'1920x1080'),'1920x1080@60');
});

test('audio labels retain useful monitor and connector names without changing device IDs', () => {
 const entry={id:'7',name:'alsa_output.long.name',label:'Raven/Raven2/Fenghuang HDMI/DP Audio Controller Digital Stereo (HDMI 2) [DELL P2424HEB]'};
 assert.equal(model.audioLabel(entry,[]),'DELL P2424HEB · HDMI 2');
 assert.equal(entry.name,'alsa_output.long.name');
 assert.equal(model.audioLabel({label:'Ryzen HD Audio Controller Analog Stereo'},[]),'Ryzen · Analog stereo');
 assert.equal(model.audioLabel({label:'USB Headphones'},[]),'USB Headphones');
 const peers=[entry,{...entry,id:'8',name:'second_output'}];
 assert.equal(model.audioLabel(entry,peers),'DELL P2424HEB · HDMI 2 · 7');
 assert.equal(model.audioLabel(peers[1],peers),'DELL P2424HEB · HDMI 2 · 8');
});
