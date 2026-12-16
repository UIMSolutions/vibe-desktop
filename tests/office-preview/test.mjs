import {createPresentationViewer} from '/presentation.mjs';
import {officePreview, wordPreview} from '/office.mjs';
const token = location.hash.slice(1);
const headers = {'X-Desktop-Token':token};
try {
    const response = await fetch('/api/fixtures', {headers});
    if (!response.ok) throw Error('Fixture fetch failed');
    const fixtures = await response.json();
    const data = key => Uint8Array.from(atob(fixtures[key]), c=>c.charCodeAt(0)).buffer;
    const check = (v,m) => {if(!v) throw Error(m);};
    for (const key of ['word','stored'])
        check((await officePreview(data(key),'docx')).includes('Grüße & Neko'),key);
    const blocks=await wordPreview(data('formatted'));
    check(blocks.length===2 && blocks[0].heading===1 && blocks[0].runs[0].bold &&
        blocks[0].runs[0].text==='Heading' && blocks[1].rows[0][0][0].runs[0].text==='Cell','Word structure');
    const sheet = await officePreview(data('sheet'),'xlsx');
    check(sheet.includes('A1: Notebook') && sheet.includes('B1: 12'),'sheet');
    const workbook = await officePreview(data('sheet'),'xlsx',true);
    check(workbook.length===1 && workbook[0].rows[0][0].address==='A1' &&
        workbook[0].rows[0][0].value==='Notebook' && workbook[0].rows[0][1].value==='12','structured sheet');
    const slides = await officePreview(data('slides'),'pptx');
    check(slides.includes('First') && slides.indexOf('First') < slides.indexOf('Second'),'slides');
    const model=await officePreview(data('slides'),'pptx',true);
    check(model.length===2 && model[0].paragraphs[0]==='First','slide model');
    const host=document.createElement('div');
    document.body.append(host);
    const viewer=createPresentationViewer(host,model);
    check(viewer.page===1 && host.textContent.includes('First'),'initial slide');
    host.querySelectorAll('button')[1].click();
    check(viewer.page===2 && host.querySelector('article').textContent.includes('Second'),'next slide');
    host.remove();
    for (const key of ['malformed','entity','oversized','truncated','crc']) {
        let rejected=false;
        try {await officePreview(data(key),'docx');} catch {rejected=true;}
        check(rejected,'Expected rejection: '+key);
    }
    const odt=await officePreview(data('odt'),'odt',true);
    check(odt[0].heading===2 && odt[1].runs[0].text==='Grüße','ODT');
    const ods=await officePreview(data('ods'),'ods',true);
    check(ods[0].name==='Inventory' && ods[0].rows[1][1].address==='B2' && ods[0].rows[1][1].value==='12','ODS repeats');
    const odp=await officePreview(data('odp'),'odp',true);
    check(odp.length===2 && odp[1].paragraphs[0]==='Second','ODP');
    let rejectedExpansion=false;
    try {await officePreview(data('ods_expansion'),'ods',true);} catch {rejectedExpansion=true;}
    check(rejectedExpansion,'ODS expansion limit');
    await fetch('/api/pass',{method:'POST',headers});
} catch(e) {
    console.error(String(e));
    await fetch('/api/fail',{method:'POST',headers});
}
