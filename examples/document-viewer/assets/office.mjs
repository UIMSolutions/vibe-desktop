// Restricted OOXML preview. No archive extraction to disk or external relationships.
const limit = 8 * 1024 * 1024;
const crcTable = Uint32Array.from({length:256}, (_, n) => {
    for(let i=0;i<8;i++) n=(n>>>1)^((n&1)?0xedb88320:0);
    return n>>>0;
});
function crc32(bytes) {
    let c=0xffffffff;
    for(const byte of bytes) c=(c>>>8)^crcTable[(c^byte)&255];
    return (c^0xffffffff)>>>0;
}
// Separate Word model API avoids changing the spreadsheet preview contract.
export async function wordPreview(buffer) {
    return officePreview(buffer, 'word-structured');
}
export async function officePreview(buffer, kind, structured = false) {
    const bytes = new Uint8Array(buffer), v = new DataView(buffer);
    const u16 = i => v.getUint16(i, true), u32 = i => v.getUint32(i, true);
    const require = (ok) => { if (!ok) throw new Error('Unsupported or invalid Office archive'); };
    require(bytes.length >= 22 && bytes.length <= 50 * 1024 * 1024);
    let end = bytes.length - 22;
    while (end >= Math.max(0, bytes.length - 65557) &&
        !(u32(end) === 0x06054b50 && end + 22 + u16(end+20) === bytes.length)) --end;
    require(end >= Math.max(0, bytes.length - 65557));
    const count = u16(end+10), start = u32(end+16), size = u32(end+12);
    require(u16(end+4) === 0 && u16(end+6) === 0 && u16(end+8) === count &&
        count <= 4096 && start + size === end);
    const entries = new Map(), decoder = new TextDecoder('utf-8', {fatal:true});
    let pos = start;
    for (let i=0; i<count; i++) {
        require(pos + 46 <= end && u32(pos) === 0x02014b50);
        const flags = u16(pos+8), method = u16(pos+10), compressed = u32(pos+20),
            crc = u32(pos+16), length = u32(pos+24), n = u16(pos+28), extra = u16(pos+30), comment = u16(pos+32), offset = u32(pos+42);
        require(pos+46+n+extra+comment <= end && u16(pos+34) === 0);
        const name = decoder.decode(bytes.subarray(pos+46,pos+46+n));
        require(!entries.has(name));
        entries.set(name,{flags,method,compressed,length,offset,crc});
        pos += 46+n+extra+comment;
    }
    require(pos === end);
    let total = 0;
    async function xml(name) {
        const e = entries.get(name); require(e && !(e.flags & 1) && e.length <= limit && total+e.length <= 24*1024*1024);
        const o=e.offset;
        require(o+30<=start && u32(o)===0x04034b50 && u16(o+8)===e.method && !(u16(o+6)&1));
        require(u16(o+6)===e.flags);
        if (!(e.flags & 8)) require(u32(o+14)===e.crc && u32(o+18)===e.compressed && u32(o+22)===e.length);
        const n=u16(o+26), extra=u16(o+28), from=o+30+n+extra;
        require(from+e.compressed<=start && decoder.decode(bytes.subarray(o+30,o+30+n))===name);
        const input=bytes.subarray(from,from+e.compressed);
        let output;
        if(e.method===0) { require(input.length===e.length); output=input; }
        else {
            require(e.method===8);
            const reader=new Blob([input]).stream().pipeThrough(new DecompressionStream('deflate-raw')).getReader();
            output=new Uint8Array(e.length);
            let at=0;
            try {
                for (;;) {
                    const {done,value}=await reader.read(); if(done) break;
                    require(at+value.length<=output.length); output.set(value,at); at+=value.length;
                }
                require(at===output.length);
            } finally { await reader.cancel(); reader.releaseLock(); }
        }
        require(crc32(output)===e.crc);
        total+=output.length;
        const text=decoder.decode(output);
        require(!/<!\s*(DOCTYPE|ENTITY)/i.test(text));
        const doc=new DOMParser().parseFromString(text,'application/xml');
        require(!doc.getElementsByTagNameNS('*','parsererror').length);
        return doc;
    }
    const nodes=(root,tag)=>Array.from(root.getElementsByTagNameNS('*',tag));
    const texts=(root)=>nodes(root,'t').map(n=>n.textContent).join('');
    let output=[];
    if(kind==='word-structured') {
        const doc=await xml('word/document.xml');
        const ns=doc.documentElement.namespaceURI;
        require(ns==='http://schemas.openxmlformats.org/wordprocessingml/2006/main' ||
            ns==='http://purl.oclc.org/ooxml/wordprocessingml/main');
        const children=(el,tag)=>Array.from(el?.children??[]).filter(n=>n.namespaceURI===ns && (!tag||n.localName===tag));
        const first=(el,tag)=>children(el,tag)[0];
        const attr=(el,name)=>el?.getAttributeNS(ns,name);
        const enabled=(el)=>!!el && !['0','false','off'].includes(attr(el,'val'));
        let units=0, chars=0;
        function paragraph(p) {
            require(++units<=20000);
            const props=first(p,'pPr');
            const style=attr(first(props,'pStyle'),'val')??'';
            const heading=/^Heading([1-6])$/i.exec(style);
            const runs=[];
            for(const r of children(p,'r')) {
                require(++units<=20000);
                const rp=first(r,'rPr');
                const text=children(r).map(n=>n.localName==='t'?n.textContent:
                    n.localName==='tab'?'\t':n.localName==='br'?'\n':'').join('');
                require((chars+=text.length)<=2*1024*1024);
                runs.push({text,bold:enabled(first(rp,'b')),italic:enabled(first(rp,'i')),
                    underline:!!first(rp,'u') && attr(first(rp,'u'),'val')!=='none'});
            }
            return {kind:'paragraph',heading:heading?Number(heading[1]):0,runs};
        }
        const body=first(doc.documentElement,'body');
        require(body);
        const blocks=[];
        for(const el of children(body)) {
            if(el.localName==='p') blocks.push(paragraph(el));
            if(el.localName==='tbl') {
                require(++units<=20000);
                const rows=children(el,'tr').map(row=>{
                    require(++units<=20000);
                    return children(row,'tc').map(cell=>{
                        require(++units<=20000);
                        return children(cell,'p').map(paragraph);
                    });
                });
                blocks.push({kind:'table',rows});
            }
        }
        return blocks;
    } else if(kind==='docx') {
        const doc=await xml('word/document.xml');
        output=nodes(doc,'p').map(texts);
    } else if(kind==='pptx') {
        const slides=[...entries.keys()].filter(n=>/^ppt\/slides\/slide[1-9]\d*\.xml$/.test(n))
            .sort((a,b)=>Number(a.match(/(\d+)\.xml$/)[1])-Number(b.match(/(\d+)\.xml$/)[1]));
        require(slides.length>0 && slides.length<=100);
        const model=[];
        let chars=0, paragraphs=0;
        for(const name of slides) {
            const content=nodes(await xml(name),'p').map(texts);
            require((paragraphs+=content.length)<=20000);
            for(const line of content) require((chars+=line.length)<=2*1024*1024);
            model.push({name,paragraphs:content});
            if(!structured) output.push(name+'\n'+content.join('\n'));
        }
        if(structured) return model;
    } else if(kind==='xlsx') {
        const sheets=[...entries.keys()].filter(n=>/^xl\/worksheets\/sheet[1-9]\d*\.xml$/.test(n))
            .sort((a,b)=>Number(a.match(/(\d+)\.xml$/)[1])-Number(b.match(/(\d+)\.xml$/)[1]));
        require(sheets.length>0 && sheets.length<=50);
        const shared=entries.has('xl/sharedStrings.xml')?nodes(await xml('xl/sharedStrings.xml'),'si').map(texts):[];
        const workbook = [];
        let cellCount=0, charCount=0;
        for(const name of sheets) {
            const rows=nodes(await xml(name),'row');
            const data = rows.map(row=>nodes(row,'c').map(c=>{
                const raw=nodes(c,'v')[0]?.textContent??'';
                const type=c.getAttribute('t');
                const value=type==='s'?shared[Number(raw)]??'':type==='inlineStr'?texts(c):raw;
                const address = c.getAttribute('r')??'';
                require(/^([A-Z]{1,3})([1-9][0-9]{0,6})$/.test(address));
                require(++cellCount <= 100000 && (charCount += value.length + address.length + 3) <= 2*1024*1024);
                return {address,value};
            }));
            workbook.push({name,rows:data});
            if (!structured) output.push(name+'\n'+data.map(row=>row.map(c=>c.address+': '+c.value).join('\t')).join('\n'));
        }
        if (structured) return workbook;
    } else throw new Error('Unsupported Office format');
    const result=output.join('\n\n');
    require(result.length<=2*1024*1024);
    return result;
}
