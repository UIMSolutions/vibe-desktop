import {test} from "node:test";
import assert from "node:assert/strict";
import {createRequire} from "node:module";
import {writeFile} from "node:fs/promises";
import {buildVectorPdf} from "../../examples/document-viewer/assets/pdf-vector-mark.mjs";
const require = createRequire(new URL("../../examples/document-viewer/package.json",import.meta.url));
const api = require("pdf-lib");
const {PDFDocument,StandardFonts,PDFName,PDFNumber,degrees}=api;
const mark={width:640,height:200,strokes:[[[0,0],[640,200]],[[20,20]]]};
const placement={page:2,x:.4,y:.65,w:.3,h:.1};

async function fixture(change = () => {}) {
    const doc=await PDFDocument.create();
    const font=await doc.embedFont(StandardFonts.Helvetica);
    for(let i=1;i<=2;i++) {
        const p=doc.addPage([300,400]);
        p.drawText("VECTOR PAGE "+i,{x:30,y:350,size:18,font});
    }
    await change(doc);
    return doc.save({useObjectStreams:false,updateFieldAppearances:false});
}
test("fresh PDF preserves both page dimensions and adds mark",async()=>{
    const bytes=await fixture();
    const before=bytes.slice();
    const copy=await buildVectorPdf(bytes,placement,mark,api);
    assert.deepEqual(bytes,before);
    const parsed=await PDFDocument.load(copy);
    assert.equal(parsed.getPageCount(),2);
    assert.deepEqual(parsed.getPages().map(p=>p.getSize()),[{width:300,height:400},{width:300,height:400}]);
    assert(parsed.getPages().every(p=>!p.node.Annots()?.size()));
    assert(!parsed.catalog.get(PDFName.of("AcroForm")));
    if(process.env.VECTOR_PDF_TEST_OUTPUT) await writeFile(process.env.VECTOR_PDF_TEST_OUTPUT,copy);
});
test("reject nonstandard orientation, crop, annotations, forms, optional content",async()=>{
    const changes=[
        doc=>doc.getPage(0).setRotation(degrees(90)),
        doc=>doc.getPage(0).setCropBox(10,10,200,300),
        doc=>doc.getPage(0).node.set(PDFName.of("UserUnit"),PDFNumber.of(2)),
        doc=>doc.getPage(0).node.set(PDFName.of("Annots"),doc.context.obj([{}])),
        doc=>doc.getForm(),
        doc=>doc.catalog.set(PDFName.of("OCProperties"),doc.context.obj({})),
    ];
    for(const change of changes) await assert.rejects(buildVectorPdf(await fixture(change),placement,mark,api));
});
test("reject invalid mark, page and input bounds",async()=>{
    const bytes=await fixture();
    await assert.rejects(buildVectorPdf(bytes,{...placement,page:3},mark,api));
    await assert.rejects(buildVectorPdf(bytes,{...placement,x:.9},mark,api));
    await assert.rejects(buildVectorPdf(bytes,placement,{...mark,strokes:[[[641,0]]]},api));
    await assert.rejects(buildVectorPdf(new Uint8Array(16*1024*1024+1),placement,mark,api));
});
