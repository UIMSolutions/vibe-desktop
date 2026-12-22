// Local coordinate mark sidecar; no signature or document bytes are transmitted.
const documentDigestPattern = /^[0-9a-f]{64}$/;
export async function hashDocumentBytes(bytes, subtle = globalThis.crypto?.subtle) {
    if (!subtle) return null;
    try {
        const hash = new Uint8Array(await subtle.digest("SHA-256", bytes));
        if (hash.length !== 32) return null;
        return Array.from(hash, b => b.toString(16).padStart(2, "0")).join("");
    } catch { return null; }
}

export class DocumentMarkSession {
    constructor(pad) { this.pad = pad; this.digest = null; }
    reset() { this.digest = null; this.pad.clear(); }
    open(digest) {
        this.reset();
        this.digest = typeof digest === "string" && digest.length === 64 && documentDigestPattern.test(digest) ? digest : null;
    }
    get ready() { return this.digest !== null && this.pad.ready; }
    snapshot() {
        if (!this.ready) throw new Error("Open a hashed document and complete a mark first");
        return {schemaVersion: 1, documentSha256: this.digest, mark: this.pad.snapshot()};
    }
}

export function createDocumentSignaturePanel(get, onMarkChange = () => {}) {
    if (!get("document-signature")) return null;
    const canvas = get("document-mark-pad"), output = get("document-mark-json");
    let session, open = false, busy = false;
    function refresh() {
        const enabled = open && !busy && session.digest !== null;
        get("document-signature").hidden = !open;
        canvas.classList.toggle("document-mark-disabled", !enabled);
        get("document-mark-undo").disabled = !enabled;
        get("document-mark-clear").disabled = !enabled;
        get("document-mark-export").disabled = !enabled || !session.ready;
        get("document-mark-status").textContent = session.digest === null
            ? "Document fingerprint unavailable; capture disabled."
            : session.ready ? "Mark ready. Show the separate JSON record to export it."
            : "Draw a handwritten mark.";
        get("document-mark-digest").textContent = session.digest ?? "";
    }
    const pad = new globalThis.VibeSignaturePad(canvas, () => {
        output.value = "";
        refresh();
        onMarkChange();
    });
    session = new DocumentMarkSession(pad);
    get("document-mark-undo").onclick = () => { if (!busy && open) pad.undo(); };
    get("document-mark-clear").onclick = () => { if (!busy && open) pad.clear(); };
    get("document-mark-export").onclick = () => {
        if (busy || !open || !session.ready) return;
        output.value = JSON.stringify(session.snapshot(), null, 2);
    };
    return {
        get ready() { return session.ready; },
        snapshot() { return session.snapshot(); },
        reset() { open = false; session.reset(); output.value = ""; refresh(); },
        setDigest(digest) { session.open(digest); refresh(); },
        refresh(documentOpen, rendering) { open = documentOpen; busy = rendering; refresh(); }
    };
}
