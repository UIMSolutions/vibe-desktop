import {test} from "node:test";
import assert from "node:assert/strict";
import {visualMarkPlacement,paintVisualMark,encodeVisualPdf,renderVisualPdf} from "../../examples/document-viewer/assets/pdf-visual-mark.mjs";
const mark={width:640,height:200,strokes:[[[0,0],[640,200]],[[10,20]]]};
const jpeg=new Uint8Array([255,216,255,217]); // framing fixture, not a decodable JPEG
test("placement clamps to page bounds and preserves aspect ratio",()=>{
    for(const [x,y] of [[0,0],[1,1],[.5,.5]]) {
        const p=visualMarkPlacement(2,x,y,600,800,mark);
        assert.equal(p.page,2);
        assert(p.x>=0 && p.y>=0 && p.x+p.w<=1 && p.y+p.h<=1);
        assert(Math.abs((p.w*600)/(p.h*800)-3.2)<1e-8);
    }
    assert.throws(()=>visualMarkPlacement(0,.5,.5,600,800,mark));
    assert.throws(()=>visualMarkPlacement(1,NaN,.5,600,800,mark));
});
test("paint uses placement transform and restores context",()=>{
    const calls=[];
    const ctx=new Proxy({}, {get(target,key){return (...args)=>calls.push([key,...args]);}});
    const p=visualMarkPlacement(1,.5,.5,600,800,mark);
    paintVisualMark(ctx,1200,1600,p,mark);
    assert.deepEqual(calls[0],["save"]);
    assert.deepEqual(calls[1],["translate",p.x*1200,p.y*1600]);
    assert.deepEqual(calls.at(-1),["restore"]);
    assert(calls.some(c=>c[0]==="stroke"));
    assert(calls.some(c=>c[0]==="arc"));
});
test("writer constructs valid cross-reference offsets and bounds",async()=>{
    const page={width:600,height:800,pixelWidth:1200,pixelHeight:1600,jpeg};
    const blob=encodeVisualPdf([page,page]);
    assert.equal(blob.type,"application/pdf");
    const text=Buffer.from(await blob.arrayBuffer()).toString("latin1");
    assert(text.includes("/Count 2"));
    const xref=Number(text.match(/startxref\n(\d+)/)[1]);
    assert.equal(text.slice(xref,xref+4),"xref");
    const entries=text.slice(xref).split("\n").slice(3,3+8);
    entries.forEach((entry,i)=> {
        const offset=Number(entry.slice(0,10));
        assert.equal(text.slice(offset,offset+7),(i+1)+" 0 obj");
    });
    assert.throws(()=>encodeVisualPdf([]));
    assert.throws(()=>encodeVisualPdf(Array(26).fill(page)));
    assert.throws(()=>encodeVisualPdf([{...page,width:Infinity}]));
    assert.throws(()=>encodeVisualPdf([{...page,pixelWidth:9000}]));
});
test("renders all pages but paints only selected page, releases canvases",async()=>{
    const paints=[],rendered=[],canvases=[];
    let current=0;
    const pdf={numPages:3,async getPage(n){current=n;return {
        getViewport({scale}){return {width:600*scale,height:800*scale};},
        render(){rendered.push(n);return {promise:Promise.resolve()};}
    };}};
    const makeCanvas=()=>{
        const n=current;
        const canvas={width:0,height:0,getContext(){return new Proxy({}, {get(target,key){
            return ()=>{if(key==="stroke") paints.push(n);};
        }});},toBlob(cb){cb(new Blob([jpeg],{type:"image/jpeg"}));}};
        canvases.push(canvas);return canvas;
    };
    const blob=await renderVisualPdf(pdf,visualMarkPlacement(2,.5,.5,600,800,mark),mark,makeCanvas);
    assert.deepEqual(rendered,[1,2,3]); assert.deepEqual(paints,[2]);
    assert(canvases.every(c=>c.width===0 && c.height===0));
    assert.equal(blob.type,"application/pdf");
    await assert.rejects(renderVisualPdf({...pdf,numPages:26},{page:1},mark,makeCanvas));
    await assert.rejects(renderVisualPdf(pdf,{page:4},mark,makeCanvas));
});
