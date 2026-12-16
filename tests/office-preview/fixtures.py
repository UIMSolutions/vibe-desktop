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
def odf(body):
    return '<office:document-content xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0"><office:body>'+body+'</office:body></office:document-content>'
fixtures = {
    "odt": archive({"content.xml":odf('<office:text><text:h text:outline-level="2">Heading</text:h><text:p>Grüße</text:p></office:text>')}),
    "ods": archive({"content.xml":odf('<office:spreadsheet><table:table table:name="Inventory"><table:table-row table:number-rows-repeated="2"><table:table-cell table:number-columns-repeated="2" office:value="12"/></table:table-row></table:table></office:spreadsheet>')}),
    "odp": archive({"content.xml":odf('<office:presentation><draw:page draw:name="One"><text:p>First</text:p></draw:page><draw:page draw:name="Two"><text:p>Second</text:p></draw:page></office:presentation>')}),
    "ods_expansion": archive({"content.xml":odf('<office:spreadsheet><table:table><table:table-row table:number-rows-repeated="100001"><table:table-cell office:value="1"/></table:table-row></table:table></office:spreadsheet>')}),
    "word": archive(word),
    "formatted": archive({"word/document.xml": '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body><w:p><w:pPr><w:pStyle w:val="Heading1"/></w:pPr><w:r><w:rPr><w:b/></w:rPr><w:t>Heading</w:t></w:r></w:p><w:tbl><w:tr><w:tc><w:p><w:r><w:t>Cell</w:t></w:r></w:p></w:tc></w:tr></w:tbl></w:body></w:document>'}),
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
