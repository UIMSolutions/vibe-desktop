const {test} = require("node:test");
const assert = require("node:assert/strict");
require("../../assets/signature/signature-pad.js");
class Canvas {
  constructor() {
    this.width=640; this.height=200;
    this.listeners={}; this.captured=null;
    this.ctx={clearRect(){},beginPath(){},moveTo(){},lineTo(){},stroke(){},arc(){},fill(){}};
  }
  getContext(){return this.ctx;}
  addEventListener(name,fn){this.listeners[name]=fn;}
  setPointerCapture(id){this.captured=id;}
  hasPointerCapture(id){return this.captured===id;}
  releasePointerCapture(id){if(this.captured===id){this.captured=null;this.fire("lostpointercapture",0,0,id);}}
  getBoundingClientRect(){return {left:0,top:0,width:320,height:100};}
  toBlob(cb,type){cb(new Blob(["test"],{type}));}
  fire(name,x,y,id=1){this.listeners[name]({pointerId:id,button:0,clientX:x,clientY:y,preventDefault(){},pressure:0.9,timeStamp:12});}
}
test("scaled coordinates, completed strokes, defensive export", async () => {
  const c=new Canvas(), pad=new VibeSignaturePad(c);
  assert.throws(()=>pad.toJson());
  c.fire("pointerdown",1,2);
  assert.throws(()=>pad.toJson());
  c.fire("pointermove",20,30,2); // unrelated pointer ignored
  c.fire("pointermove",100,50);
  c.fire("pointerup",999,999);
  const mark=JSON.parse(pad.toJson());
  assert.deepEqual(mark,{schemaVersion:1,width:640,height:200,strokes:[[[2,4],[200,100],[640,200]]]});
  mark.strokes[0][0][0]=42;
  assert.equal(pad.snapshot().strokes[0][0][0],2);
  assert.equal((await pad.pngBlob()).type,"image/png");
  assert.equal(pad.undo(),true);
  assert.equal(pad.ready,false);
});
test("cancel and clear discard incomplete marks",()=>{
  const c=new Canvas(), pad=new VibeSignaturePad(c);
  c.fire("pointerdown",1,2);c.fire("pointerup",2,3);
  c.fire("pointerdown",3,4);c.fire("pointercancel",4,5);
  assert.equal(pad.snapshot().strokes.length,1);
  c.fire("pointerdown",3,4);pad.clear();c.fire("pointermove",9,9);
  assert.equal(pad.ready,false);
  assert.equal(c.captured,null);
});
test("stroke and total point bounds",()=>{
  const c=new Canvas(), pad=new VibeSignaturePad(c);
  for(let i=0;i<65;i++){c.fire("pointerdown",1,2);c.fire("pointerup",1,2);}
  assert.equal(pad.snapshot().strokes.length,64);
  pad.clear();c.fire("pointerdown",1,2);
  for(let i=0;i<8300;i++)c.fire("pointermove",i%320,(i%100));
  c.fire("pointerup",20,20);
  assert.equal(pad.snapshot().strokes[0].length,8192);
});
