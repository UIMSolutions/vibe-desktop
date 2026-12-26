import { createPresentationViewer } from '/presentation.mjs';
import { officePreview, wordPreview } from '/office.mjs';
import { getDocument, GlobalWorkerOptions } from '/pdf.mjs';
GlobalWorkerOptions.workerSrc = '/pdf.worker.mjs';
const $ = id => document.getElementById(id);
const canvas = $('canvas');
const signaturePanel = createDocumentSignaturePanel($, () => {
    clearVisualPlacement();
    updateVisualControls();
});
let pdf, task, image, textOpen = false, page = 1, scale = 1.2, rotation = 0, busy = false;
let visualPlacement = null, visualMark = null, placing = false, visualUrl = null;
const overlay = $('document-mark-overlay');
function revokeVisualDownload() {
    if (visualUrl) URL.revokeObjectURL(visualUrl);
    visualUrl = null;
    const link = $('pdf-mark-download');
    if (link) { link.hidden = true; link.removeAttribute('href'); }
}
function drawVisualPreview() {
    if (!overlay) return;
    overlay.hidden = true;
    if (!pdf || !visualPlacement || visualPlacement.page !== page || rotation !== 0 || canvas.hidden) return;
    overlay.width = canvas.width; overlay.height = canvas.height;
    const ctx = overlay.getContext('2d');
    paintVisualMark(ctx, overlay.width, overlay.height, visualPlacement, visualMark);
    overlay.hidden = false;
}
function clearVisualPlacement() {
    visualPlacement = null; visualMark = null; placing = false;
    revokeVisualDownload();
    if (overlay) { overlay.hidden = true; overlay.width = 0; overlay.height = 0; }
    if ($('pdf-mark-status')) $('pdf-mark-status').textContent = '';
}
function updateVisualControls() {
    if (!$('pdf-visual-mark')) return;
    $('pdf-visual-mark').hidden = !pdf;
    $('pdf-mark-place').disabled = busy || !pdf || !signaturePanel?.ready || rotation !== 0;
    $('pdf-mark-remove').disabled = busy || (!placing && !visualPlacement);
    $('pdf-mark-build').disabled = busy || !visualPlacement || !pdf || !signaturePanel?.ready;
    $('pdf-mark-vector').disabled = $('pdf-mark-build').disabled;
    if (pdf && rotation !== 0 && !busy) $('pdf-mark-status').textContent = 'Return to the original page rotation to place a mark.';
    $('pdf-mark-download').classList.toggle('disabled', busy);
    canvas.classList.toggle('document-mark-placing', placing && !busy);
}
if ($('pdf-visual-mark')) {
    $('pdf-mark-place').onclick = () => {
        if (busy || !pdf || !signaturePanel.ready || rotation !== 0) return;
        clearVisualPlacement();
        placing = true;
        $('pdf-mark-status').textContent = 'Click the desired position on this PDF page.';
        updateVisualControls();
    };
    $('pdf-mark-remove').onclick = () => {
        if (busy) return;
        clearVisualPlacement(); updateVisualControls();
    };
    canvas.addEventListener('click', event => {
        if (!placing || busy || !pdf || !signaturePanel.ready || rotation !== 0) return;
        const rect = canvas.getBoundingClientRect();
        if (rect.width <= 0 || rect.height <= 0) return;
        const x = (event.clientX-rect.left)/rect.width, y = (event.clientY-rect.top)/rect.height;
        if (x < 0 || x > 1 || y < 0 || y > 1) return;
        visualMark = signaturePanel.snapshot().mark;
        visualPlacement = visualMarkPlacement(page,x,y,canvas.width,canvas.height,visualMark);
        placing = false; drawVisualPreview();
        $('pdf-mark-status').textContent = 'Mark placed on page '+page+'. Review before preparing a copy.';
        updateVisualControls();
    });
    async function preparePdfCopy(vector) {
        if (busy || !pdf || !visualPlacement || !signaturePanel.ready) return;
        // Hold one document and immutable-by-convention mark snapshot for the
        // entire export; all document controls are disabled during rendering.
        busy = true; controls(); revokeVisualDownload();
        $('pdf-mark-status').textContent = vector ? 'Preparing restricted vector PDF copy…' : 'Preparing image-only PDF copy…';
        try {
            let blob;
            if (vector) {
                const bytes = await pdf.getData();
                if (bytes.length > 16 * 1024 * 1024 ||
                    await hashDocumentBytes(bytes) !== signaturePanel.snapshot().documentSha256)
                    throw new Error("Document bytes differ or exceed limit");
                const api = await import('/pdf-lib.mjs');
                const result = await buildVectorPdf(bytes,visualPlacement,visualMark,api);
                blob = new Blob([result],{type:"application/pdf"});
            } else {
                blob = await renderVisualPdf(pdf,visualPlacement,visualMark);
            }
            visualUrl = URL.createObjectURL(blob);
            const link = $('pdf-mark-download');
            link.href = visualUrl; link.hidden = false;
            $('pdf-mark-status').textContent = (vector ? 'Vector copy prepared.' : 'Image-only copy prepared.') + ' Select Save PDF copy to choose a new local file.';
        } catch {
            $('pdf-mark-status').textContent = vector ? 'Vector copy unavailable for this PDF. Review whether the separate image-only export is suitable.' : 'Unable to prepare a visual copy (page, image or size limit).';
        } finally { busy = false; controls(); }
    }
    $('pdf-mark-build').onclick = () => preparePdfCopy(false);
    $('pdf-mark-vector').onclick = () => preparePdfCopy(true);
    $('pdf-mark-download').onclick = event => {
        if (busy || !visualUrl) event.preventDefault();
    };
}
function renderWord(blocks, host) {
    const paragraph = block => {
        const p = document.createElement(block.heading ? 'h'+block.heading : 'p');
        p.className='text-break';
        for(const run of block.runs) {
            let node=document.createTextNode(run.text);
            for(const tag of [run.bold?'strong':'',run.italic?'em':'',run.underline?'u':''].filter(Boolean)) {
                const wrapper=document.createElement(tag); wrapper.append(node); node=wrapper;
            }
            p.append(node);
        }
        return p;
    };
    for(const block of blocks) {
        if(block.kind==='paragraph') host.append(paragraph(block));
        else {
            const wrap=document.createElement('div'); wrap.className='table-responsive';
            const table=document.createElement('table'); table.className='table table-bordered';
            const body=table.createTBody();
            for(const row of block.rows) {
                const tr=body.insertRow();
                for(const cell of row) {
                    const td=tr.insertCell();
                    for(const p of cell) td.append(paragraph(p));
                }
            }
            wrap.append(table); host.append(wrap);
        }
    }
}
let workbook = [];
function renderSheet() {
    const sheet = workbook[Number($('sheet-select').value)];
    const query = $('sheet-filter').value.toLowerCase();
    const host = $('sheet-table');
    host.replaceChildren();
    if (!sheet) return;
    const columns = [...new Set(sheet.rows.flatMap(row=>row.map(c=>c.address.match(/^[A-Z]+/)[0])))];
    const index = c => [...c].reduce((n,x)=>n*26+x.charCodeAt(0)-64,0);
    columns.sort((a,b)=>index(a)-index(b));
    const visible = columns.slice(0,100);
    const matching = sheet.rows.filter(row=>!query || row.some(c=>c.value.toLowerCase().includes(query)));
    const table = document.createElement('table');
    table.className = 'table table-bordered table-striped table-sm';
    const head = table.createTHead().insertRow();
    for (const label of ['Row',...visible]) {
        const th=document.createElement('th'); th.scope='col'; th.textContent=label; head.append(th);
    }
    const body=table.createTBody();
    for (const row of matching.slice(0,200)) {
        const tr=body.insertRow(), cells=new Map(row.map(c=>[c.address.match(/^[A-Z]+/)[0],c.value]));
        tr.insertCell().textContent=row[0]?.address.match(/[0-9]+$/)[0]??'';
        for(const column of visible) tr.insertCell().textContent=cells.get(column)??'';
    }
    host.append(table);
    $('sheet-count').textContent='Showing '+Math.min(matching.length,200)+' of '+matching.length+' matching rows; '+visible.length+' of '+columns.length+' columns';
}
$('sheet-select').onchange=renderSheet;
$('sheet-filter').oninput=renderSheet;
function controls() {
    signaturePanel?.refresh(Boolean(pdf || image || textOpen), busy);
    updateVisualControls();
    $('document-file').disabled = busy;
    for (const id of ['prev','next','minus','plus','rotate','close']) $(id).disabled = busy || !pdf;
    $('close').disabled = busy || !(pdf || image || textOpen);
    for (const id of ['minus','plus','rotate']) $(id).disabled = busy || !(pdf || image);
    if (pdf) {
        $('prev').disabled ||= page <= 1;
        $('next').disabled ||= page >= pdf.numPages;
        $('minus').disabled ||= scale <= 0.5;
        $('plus').disabled ||= scale >= 3;
    }
}
async function render() {
    canvas.hidden = false;
    if (overlay) overlay.hidden = true;
    if (image) {
        const w = Math.ceil(image.width * scale), h = Math.ceil(image.height * scale);
        if (w * h > 16000000 || w > 8192 || h > 8192) throw new Error('Image too large');
        const swap = rotation % 180 !== 0;
        canvas.width = swap ? h : w; canvas.height = swap ? w : h;
        const ctx = canvas.getContext('2d');
        ctx.translate(canvas.width / 2, canvas.height / 2);
        ctx.rotate(rotation * Math.PI / 180);
        ctx.drawImage(image, -w / 2, -h / 2, w, h);
        $('page').textContent = '1 / 1';
        $('status').textContent = Math.round(scale * 100) + '%';
        return;
    }
    const p = await pdf.getPage(page);
    const viewport = p.getViewport({ scale, rotation: (p.rotate + rotation) % 360 });
    if (viewport.width * viewport.height > 16000000 || viewport.width > 8192 || viewport.height > 8192)
        throw new Error('Page too large');
    canvas.width = Math.ceil(viewport.width);
    canvas.height = Math.ceil(viewport.height);
    await p.render({ canvasContext: canvas.getContext('2d'), canvas, viewport }).promise;
    drawVisualPreview();
    $('page').textContent = page + ' / ' + pdf.numPages;
    $('status').textContent = Math.round(scale * 100) + '%';
}
async function reset() {
    clearVisualPlacement();
    signaturePanel?.reset();
    if (task) await task.destroy();
    task = undefined; pdf = undefined;
    if (image) image.close();
    image = undefined; textOpen = false;
    canvas.hidden = true;
    workbook=[]; $('sheet-panel').hidden=true; $('sheet-select').replaceChildren(); $('sheet-filter').value=''; $('sheet-table').replaceChildren(); $('sheet-count').textContent='';
    $('presentation-panel').hidden=true; $('presentation-panel').replaceChildren();
    $('word-panel').hidden=true; $('word-panel').replaceChildren();
    $('document-text').hidden = true; $('document-text').textContent = ''; page = 1; scale = 1.2; rotation = 0;
    canvas.width = 0; canvas.height = 0; $('page').textContent = '0 / 0';
}
async function run(action) {
    if (busy) return;
    busy = true; controls();
    try { await action(); }
    catch {
        try { await reset(); } catch { /* release best effort */ }
        $('status').textContent = 'Unable to display this document.';
    } finally { busy = false; controls(); }
}
$('document-file').addEventListener('change', () => run(async () => {
    const file = $('document-file').files[0];
    $('document-file').value = '';
    if (!file) return;
    await reset();
    if (file.size > 50 * 1024 * 1024) throw new Error('File too large');
    const ext = file.name.split('.').pop().toLowerCase();
    if (['txt','md','csv','json','xml','html','htm','log'].includes(ext) && file.size > 2 * 1024 * 1024)
        throw new Error('Text too large');
    const bytes = await file.arrayBuffer();
    if (signaturePanel) signaturePanel.setDigest(await hashDocumentBytes(bytes));
    if (ext==='docx') {
        const blocks=await wordPreview(bytes);
        renderWord(blocks,$('word-panel'));
        $('word-panel').hidden=false; textOpen=true;
        $('page').textContent='1 / 1'; $('status').textContent=file.name+' — structured content preview';
        return;
    }
    if (ext==='xlsx') {
        workbook=await officePreview(bytes,ext,true);
        workbook.forEach((sheet,i)=>{
            const option=document.createElement('option'); option.value=String(i);
            option.textContent=sheet.name.split('/').pop(); $('sheet-select').append(option);
        });
        $('sheet-panel').hidden=false; textOpen=true;
        $('page').textContent='1 / 1'; $('status').textContent=file.name+' — cached cell values';
        renderSheet(); return;
    }
    if (ext==='pptx') {
        createPresentationViewer($('presentation-panel'),await officePreview(bytes,ext,true));
        $('presentation-panel').hidden = false; textOpen = true;
        $('page').textContent = 'Presentation'; $('status').textContent = file.name + ' — slide text preview';
        return;
    }
    if (['txt','md','csv','json','xml','html','htm','log'].includes(ext)) {
        const value = new TextDecoder('utf-8', { fatal: true }).decode(bytes);
        $('document-text').textContent = value;
        $('document-text').hidden = false; textOpen = true;
        $('page').textContent = '1 / 1'; $('status').textContent = file.name;
        return;
    }
    if (['png','jpg','jpeg','webp','gif','bmp'].includes(ext)) {
        const types = {png:'image/png',jpg:'image/jpeg',jpeg:'image/jpeg',webp:'image/webp',gif:'image/gif',bmp:'image/bmp'};
        const imageBytes = new Uint8Array(bytes);
        const ascii = (at, str) => [...str].every((c,i) => imageBytes[at+i] === c.charCodeAt(0));
        const signatures = {png: imageBytes[0]===137 && ascii(1,'PNG') && imageBytes[4]===13 && imageBytes[5]===10 && imageBytes[6]===26 && imageBytes[7]===10,
            jpg: imageBytes[0]===255 && imageBytes[1]===216 && imageBytes[2]===255,
            jpeg: imageBytes[0]===255 && imageBytes[1]===216 && imageBytes[2]===255,
            webp: ascii(0,'RIFF') && ascii(8,'WEBP'), gif: ascii(0,'GIF87a') || ascii(0,'GIF89a'), bmp: ascii(0,'BM')};
        if (!signatures[ext]) throw new Error('Invalid image');
        image = await createImageBitmap(new Blob([imageBytes], {type: types[ext]}));
        if (image.width * image.height > 16000000) throw new Error('Image too large');
        scale = Math.min(1, 8192/image.width, 8192/image.height);
        await render(); return;
    }
    if (ext !== 'pdf') throw new Error('Unsupported document');
    const data = new Uint8Array(bytes);
    task = getDocument({ data, isEvalSupported: false, useWasm: false, disableFontFace: true,
        useSystemFonts: false, isOffscreenCanvasSupported: false, isImageDecoderSupported: false });
    pdf = await task.promise;
    await render();
}));
$('prev').onclick = () => run(async () => { if (page > 1) { if (placing) clearVisualPlacement(); --page; await render(); } });
$('next').onclick = () => run(async () => { if (page < pdf.numPages) { if (placing) clearVisualPlacement(); ++page; await render(); } });
$('minus').onclick = () => run(async () => { scale = Math.max(0.5, scale - 0.25); await render(); });
$('plus').onclick = () => run(async () => { scale = Math.min(3, scale + 0.25); await render(); });
$('rotate').onclick = () => run(async () => { clearVisualPlacement(); rotation = (rotation + 90) % 360; await render(); });
$('close').onclick = () => run(async () => { await reset(); $('status').textContent = 'Select a document.'; });
controls();
