import { test } from "node:test";
import assert from "node:assert/strict";
import { webcrypto } from "node:crypto";
import { hashDocumentBytes, DocumentMarkSession, createDocumentSignaturePanel } from "../../examples/document-viewer/assets/document-signature.mjs";
const abc = new TextEncoder().encode("abc");
const sha = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad";
test("hash exact bytes; missing or broken crypto disables capture", async () => {
    assert.equal(await hashDocumentBytes(abc, webcrypto.subtle), sha);
    assert.notEqual(await hashDocumentBytes(new Uint8Array([97,98,99,10]), webcrypto.subtle), sha);
    assert.equal(await hashDocumentBytes(abc, null), null);
    assert.equal(await hashDocumentBytes(abc, {digest(){throw new Error("unavailable");}}), null);
});
test("mark never carries over to another document, even the same digest", () => {
    const pad = {ready:false, clear(){this.ready=false;}, snapshot(){return {schemaVersion:1,width:640,height:200,strokes:[[[1,2]]]};}};
    const session = new DocumentMarkSession(pad);
    pad.ready = true;
    assert.throws(() => session.snapshot());
    session.open(sha);
    assert.equal(session.ready, false);
    pad.ready = true;
    assert.deepEqual(session.snapshot(), {schemaVersion:1,documentSha256:sha,mark:pad.snapshot()});
    session.open(sha);
    assert.equal(session.ready, false);
    pad.ready = true;
    session.open(sha + "\n");
    assert.throws(() => session.snapshot());
    session.open("invalid");
    assert.throws(() => session.snapshot());
    session.open(sha); pad.ready = true; session.reset();
    assert.throws(() => session.snapshot());
});
test("panel export resets on document change; rendering blocks export", () => {
    const els = new Map();
    const get = id => {
        if (!els.has(id)) els.set(id, {classList:{toggle(){}},value:""});
        return els.get(id);
    };
    let pad;
    globalThis.VibeSignaturePad = class {
        constructor(canvas, change) { this.change=change; this.ready=false; pad=this; }
        clear(){this.ready=false;this.change();}
        undo(){this.clear();}
        snapshot(){return {schemaVersion:1,width:640,height:200,strokes:[[[1,2]]]};}
        draw(){this.ready=true;this.change();}
    };
    const panel=createDocumentSignaturePanel(get), output=get("document-mark-json"), button=get("document-mark-export");
    panel.setDigest(sha); panel.refresh(true,false);
    pad.draw();
    assert.equal(button.disabled,false);
    button.onclick(); assert.equal(JSON.parse(output.value).documentSha256,sha);
    panel.refresh(true,true);
    assert.equal(button.disabled,true);
    panel.reset();
    assert.equal(output.value,"");
    assert.equal(get("document-signature").hidden,true);
    panel.setDigest("0".repeat(64)); panel.refresh(true,false);
    assert.equal(button.disabled,true);
    pad.draw(); button.onclick();
    assert.equal(JSON.parse(output.value).documentSha256,"0".repeat(64));
    panel.reset();
    panel.setDigest(null); panel.refresh(true,false);
    assert.equal(button.disabled,true);
});
