from pathlib import Path
import zipfile
import io
import json
import base64

out = Path(__file__).parent / ".dub" / "fixtures"
out.mkdir(parents=True, exist_ok=True)
def archive(parts, method=zipfile.ZIP_DEFLATED):
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w", compression=method) as z:
        for name, text in parts.items():
            z.writestr(name, text)
    return buf.getvalue()

word = {"word/document.xml": '<document xmlns="urn:test"><p><t>Grüße &amp; Neko</t></p></document>'}
fixtures = {
    "word": archive(word),
    "stored": archive(word, zipfile.ZIP_STORED),
    "sheet": archive({"xl/sharedStrings.xml": '<sst><si><t>Notebook</t></si></sst>', "xl/worksheets/sheet1.xml": '<worksheet><row><c r="A1" t="s"><v>0</v></c><c r="B1"><v>12</v></c></row></worksheet>'}),
    "slides": archive({"ppt/slides/slide2.xml": '<slide><p><t>Second</t></p></slide>', "ppt/slides/slide1.xml": '<slide><p><t>First</t></p></slide>'}),
    "malformed": archive({"word/document.xml": "<document>"}),
    "entity": archive({"word/document.xml": '<!DOCTYPE x [<!ENTITY e SYSTEM "http://127.0.0.1:9/no">]><x>&e;</x>'}),
    "oversized": archive({"word/document.xml": "x" * (8*1024*1024+1)}),
    "truncated": archive(word)[:-10],
}
bad = bytearray(fixtures["stored"])
offset = bad.index(b"Gr")
bad[offset] = ord("X")
fixtures["crc"] = bytes(bad)
(out / "fixtures.json").write_text(json.dumps({k:base64.b64encode(v).decode() for k,v in fixtures.items()}), encoding="utf-8")
