import { getDocument, GlobalWorkerOptions } from '/pdf.mjs';
GlobalWorkerOptions.workerSrc = '/pdf.worker.mjs';
const $ = id => document.getElementById(id);
const canvas = $('canvas');
let pdf, task, page = 1, scale = 1.2, rotation = 0, busy = false;
function controls() {
    $('pdf-file').disabled = busy;
    for (const id of ['prev','next','minus','plus','rotate','close']) $(id).disabled = busy || !pdf;
    if (pdf) {
        $('prev').disabled ||= page <= 1;
        $('next').disabled ||= page >= pdf.numPages;
        $('minus').disabled ||= scale <= 0.5;
        $('plus').disabled ||= scale >= 3;
    }
}
async function render() {
    const p = await pdf.getPage(page);
    const viewport = p.getViewport({ scale, rotation: (p.rotate + rotation) % 360 });
    if (viewport.width * viewport.height > 16000000 || viewport.width > 8192 || viewport.height > 8192)
        throw new Error('Page too large');
    canvas.width = Math.ceil(viewport.width);
    canvas.height = Math.ceil(viewport.height);
    await p.render({ canvasContext: canvas.getContext('2d'), canvas, viewport }).promise;
    $('page').textContent = page + ' / ' + pdf.numPages;
    $('status').textContent = Math.round(scale * 100) + '%';
}
async function reset() {
    if (task) await task.destroy();
    task = undefined; pdf = undefined; page = 1; scale = 1.2; rotation = 0;
    canvas.width = 0; canvas.height = 0; $('page').textContent = '0 / 0';
}
async function run(action) {
    if (busy) return;
    busy = true; controls();
    try { await action(); }
    catch {
        try { await reset(); } catch { /* release best effort */ }
        $('status').textContent = 'Unable to display this PDF.';
    } finally { busy = false; controls(); }
}
$('pdf-file').addEventListener('change', () => run(async () => {
    const file = $('pdf-file').files[0];
    $('pdf-file').value = '';
    if (!file) return;
    await reset();
    if (file.size > 50 * 1024 * 1024) throw new Error('File too large');
    const data = new Uint8Array(await file.arrayBuffer());
    task = getDocument({ data, isEvalSupported: false, useWasm: false, disableFontFace: true,
        useSystemFonts: false, isOffscreenCanvasSupported: false, isImageDecoderSupported: false });
    pdf = await task.promise;
    await render();
}));
$('prev').onclick = () => run(async () => { if (page > 1) { --page; await render(); } });
$('next').onclick = () => run(async () => { if (page < pdf.numPages) { ++page; await render(); } });
$('minus').onclick = () => run(async () => { scale = Math.max(0.5, scale - 0.25); await render(); });
$('plus').onclick = () => run(async () => { scale = Math.min(3, scale + 0.25); await render(); });
$('rotate').onclick = () => run(async () => { rotation = (rotation + 90) % 360; await render(); });
$('close').onclick = () => run(async () => { await reset(); $('status').textContent = 'Select a PDF document.'; });
controls();
