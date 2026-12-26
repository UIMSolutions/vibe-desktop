// Experimental, restricted vector copy. Do not treat this as a PDF sanitizer
// or a digital signature. Rebuild a fresh catalog rather than copy the source
// document's page tree, annotation dictionaries or interactive features.
const vectorMaxInput = 16 * 1024 * 1024;
const vectorMaxOutput = 64 * 1024 * 1024;
const vectorMaxPages = 25;

function vectorPageSize(page, api) {
    const m = page.getMediaBox(), c = page.getCropBox();
    if (m.x !== 0 || m.y !== 0 || c.x !== 0 || c.y !== 0 ||
        c.width !== m.width || c.height !== m.height ||
        !Number.isFinite(m.width) || !Number.isFinite(m.height) ||
        m.width < 1 || m.height < 1 || m.width > 14400 || m.height > 14400 ||
        page.getRotation().angle % 360 !== 0 ||
        page.node.get(api.PDFName.of("UserUnit")) ||
        page.node.get(api.PDFName.of("Group")) ||
        page.node.get(api.PDFName.of("AA")) ||
        page.node.Annots()?.size())
        throw new Error("Unsupported page geometry or interactive content");
    return [m.width, m.height];
}

function validateVectorMark(placement, mark, count) {
    const {page,x,y,w,h} = placement;
    if (!Number.isInteger(page) || page < 1 || page > count ||
        ![x,y,w,h].every(Number.isFinite) || x < 0 || y < 0 || w <= 0 || h <= 0 ||
        x+w > 1+1e-9 || y+h > 1+1e-9 ||
        !Number.isInteger(mark.width) || !Number.isInteger(mark.height) ||
        mark.width < 1 || mark.height < 1 || mark.width > 4096 || mark.height > 4096 ||
        !Array.isArray(mark.strokes) || !mark.strokes.length || mark.strokes.length > 64)
        throw new Error("Invalid vector mark");
    let total = 0;
    for (const stroke of mark.strokes) {
        if (!Array.isArray(stroke) || !stroke.length || (total += stroke.length) > 8192)
            throw new Error("Invalid stroke");
        for (const point of stroke) {
            if (!Array.isArray(point) || point.length !== 2 ||
                !point.every(Number.isInteger) || point[0] < 0 || point[0] > mark.width ||
                point[1] < 0 || point[1] > mark.height)
                throw new Error("Invalid coordinate");
        }
    }
}

function drawVectorMark(page, width, height, placement, mark, api) {
    const sx = placement.w * width / mark.width;
    const sy = placement.h * height / mark.height;
    const map = ([x,y]) => ({
        x: placement.x*width + x*sx,
        y: height - placement.y*height - y*sy
    });
    const color = api.rgb(24/255,36/255,51/255);
    const thickness = 2*Math.min(sx,sy);
    for (const stroke of mark.strokes) {
        // Round dots at vertices match the preview's round line joins.
        for (let i=0; i<stroke.length; i++) {
            const point = map(stroke[i]);
            if (i) {
                const previous = map(stroke[i-1]);
                if (previous.x !== point.x || previous.y !== point.y)
                    page.drawLine({start:previous,end:point,thickness,color,lineCap:api.LineCapStyle.Round});
            }
            page.drawCircle({...point,size:thickness/2,color});
        }
    }
}

export async function buildVectorPdf(bytes, placement, mark, api) {
    if (!(bytes instanceof Uint8Array) || bytes.length < 1 || bytes.length > vectorMaxInput)
        throw new Error("Vector copy input limit");
    const source = await api.PDFDocument.load(bytes, {updateMetadata:false,throwOnInvalidObject:true});
    const pages = source.getPages();
    if (source.isEncrypted || pages.length < 1 || pages.length > vectorMaxPages)
        throw new Error("Unsupported PDF");
    // In particular, do not misrepresent signed or form-filled PDFs as copies
    // of their complete contents. Do not carry source catalog features over.
    for (const name of ["AcroForm","Perms","OCProperties","OpenAction","AA","Names","Collection"]) {
        if (source.catalog.get(api.PDFName.of(name))) throw new Error("Unsupported catalog features");
    }
    validateVectorMark(placement,mark,pages.length);
    const sizes = pages.map(page => vectorPageSize(page,api));
    // PDF-lib's page copier traverses all dictionary entries before embedding
    // content. Drop non-rendering page entries in this private parsed object,
    // not in the original byte array. Resource graphs can still contain
    // metadata or arbitrary objects; this is not data-loss prevention.
    const retained = new Set(["/Type","/Parent","/MediaBox","/CropBox","/Rotate","/Resources","/Contents"]);
    for (const page of pages)
        for (const [key] of page.node.entries())
            if (!retained.has(key.toString())) page.node.delete(key);
    const output = await api.PDFDocument.create();
    for (let i=0; i<pages.length; i++) {
        const [width,height] = sizes[i];
        const page = output.addPage([width,height]);
        const embedded = await output.embedPage(pages[i], {left:0,bottom:0,right:width,top:height});
        page.drawPage(embedded,{x:0,y:0,width,height});
        if (i+1 === placement.page) drawVectorMark(page,width,height,placement,mark,api);
    }
    const result = await output.save({useObjectStreams:false,addDefaultPage:false,updateFieldAppearances:false});
    if (result.length > vectorMaxOutput) throw new Error("Vector copy output limit");
    return result;
}
