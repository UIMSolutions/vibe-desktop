// Appended only to the fixture viewer's real module bundle, never production.
// The same UI event handlers, PDF.js worker, local PDF-lib bundle and CSP run
// inside native protected WebKit. File selection and pointer input are synthetic.
(async () => {
    const headers = {"X-Desktop-Token":location.hash.slice(1)};
    const check = (v,m) => { if (!v) throw new Error(m); };
    const wait = async (predicate, label) => {
        const deadline = Date.now()+15000;
        while (!predicate()) {
            if (Date.now() > deadline) throw new Error("Timeout: "+label);
            await new Promise(resolve=>setTimeout(resolve,50));
        }
    };
    let stage = "fixture";
    try {
        const api = await import("/pdf-lib.mjs");
        const fixture = await api.PDFDocument.create();
        const font = await fixture.embedFont(api.StandardFonts.Helvetica);
        for (let i=1;i<=2;++i) {
            const p=fixture.addPage([300,400]);
            p.drawText("VECTOR WEBKIT PAGE "+i,{x:30,y:350,size:18,font});
        }
        const original = await fixture.save({useObjectStreams:false});
        const expected = await hashDocumentBytes(original);
        check(expected && expected.length===64,"Web Crypto unavailable");
        const files = new DataTransfer();
        files.items.add(new File([original],"fixture.pdf",{type:"application/pdf"}));
        stage = "open";
        $("document-file").files = files.files;
        $("document-file").dispatchEvent(new Event("change",{bubbles:true}));
        await wait(()=>!busy && pdf && !$("canvas").hidden,"document loaded");
        check($("document-mark-digest").textContent===expected,"document hash mismatch");
        $("next").click();
        await wait(()=>!busy && page===2,"second page");
        stage = "capture";
        const pad = $("document-mark-pad");
        const r = pad.getBoundingClientRect();
        check(r.width>0 && r.height>0,"mark pad not visible");
        // Synthetic pointer events cannot acquire OS pointer capture. Shim
        // only this fixture canvas; real gesture/download tests are separate.
        pad.setPointerCapture = ()=>{};
        try {
            for (const [type,x,y] of [["pointerdown",.1,.2],["pointermove",.4,.4],["pointerup",.8,.7]]) {
                pad.dispatchEvent(new PointerEvent(type,{bubbles:true,cancelable:true,pointerId:1,button:0,
                    clientX:r.left+r.width*x,clientY:r.top+r.height*y}));
            }
        } finally { delete pad.setPointerCapture; }
        check(signaturePanel.ready && !$("pdf-mark-place").disabled,"mark not captured");
        $("pdf-mark-place").click();
        const preview = canvas.getBoundingClientRect();
        canvas.dispatchEvent(new MouseEvent("click",{bubbles:true,clientX:preview.left+.6*preview.width,
            clientY:preview.top+.75*preview.height}));
        check(visualPlacement?.page===2 && !overlay.hidden && !$("pdf-mark-vector").disabled,"mark not placed");
        stage = "export";
        let result;
        const create = URL.createObjectURL;
        URL.createObjectURL = function(blob) {
            if (blob?.type==="application/pdf") result=blob;
            return create.call(URL,blob);
        };
        try {
            $("pdf-mark-vector").click();
            await wait(()=>!busy,"vector export");
        } finally { URL.createObjectURL=create; }
        check(result && !$("pdf-mark-download").hidden && visualUrl,"vector copy unavailable");
        // Do not fetch a Blob URL or change CSP: retain the exact test output
        // Blob intercepted at creation. Native Save consent is covered by
        // the independent actual-download tests.
        stage = "verify";
        const copyBytes = new Uint8Array(await result.arrayBuffer());
        const copy = await api.PDFDocument.load(copyBytes);
        check(copy.getPageCount()===2 && copy.getPage(1).getSize().width===300,"copy geometry");
        const reopened = getDocument({data:copyBytes,isEvalSupported:false,useWasm:false,
            disableFontFace:true,useSystemFonts:false,isOffscreenCanvasSupported:false,isImageDecoderSupported:false});
        try {
            const doc=await reopened.promise;
            for(let i=1;i<=2;i++) {
                const p=await doc.getPage(i);
                const content=await p.getTextContent();
                check(content.items.map(item=>item.str??"").join(" ").includes("VECTOR WEBKIT PAGE "+i),"text not retained");
            }
        } finally { await reopened.destroy(); }
        stage = "reset";
        $("close").click();
        await wait(()=>!busy && !pdf,"close");
        check($("pdf-mark-download").hidden && !visualUrl && !signaturePanel.ready,"stale export retained");
        await fetch("/api/pass",{method:"POST",headers});
    } catch (e) {
        console.error(stage,String(e));
        await fetch("/api/fail",{method:"POST",headers,body:stage});
    }
})();
