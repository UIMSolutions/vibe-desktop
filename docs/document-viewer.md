# General Document Viewer

Run on Linux: `cd examples/document-viewer && dub run --compiler=ldc2`. Uses the shared PDF viewer build assets. The D module `vibe.webview.document_viewer` exposes documentKind, documentViewerMarkup and documentViewerPage. One viewer per page; register the example adapter and its local dependencies with ResourceRegistry. The file picker reads selected local files in the WebView, not on the server.

PDF: page navigation, zoom, rotation. Raster images (PNG, JPEG, WebP, GIF, BMP): static preview, zoom and rotation, subject to WebKit decoding support. UTF-8 text, Markdown, CSV, JSON, XML, HTML and logs: inert source text, never executable markup. SVG and macro-enabled Office formats are deliberately unsupported. DOCX, XLSX and PPTX have restricted content previews. Files are limited to 50 MiB, text to 2 MiB, rendered canvas to 16 million pixels. Image decoding occurs before the dimension check; hostile files can still exhaust resources. No network upload, no arbitrary backend filesystem access, no changes to inherited CSP. Runtime validation, format-specific rendering, search, multi-instance support and programmatic document loading remain future work.

The PDF viewer dependency is integrated in main.

## Office content previews

DOCX shows paragraph text from word/document.xml; XLSX shows worksheet cell coordinates and cached values (including shared and inline strings); PPTX shows slide text in numeric filename order. This does not reproduce Office layout, worksheet titles, relationship-defined ordering, charts, embedded images or formula results beyond stored values. No macros, links, or external relationships are executed or followed. ZIP entries are read in memory, with central directory and local header checks, entry count and expansion limits. ZIP64, encryption and unsupported compression are rejected for selected content. XML DTD/entity declarations are rejected; text is inserted using textContent. Selected ZIP entries are checked against their CRC32 and local header metadata. Deflate requires browser DecompressionStream('deflate-raw'); WebKit compatibility is checked by tests/office-preview/test_runner.py using synthetic ZIP/XML fixtures; full file picker and rendering tests remain outstanding. This is not a security certification or general-purpose ZIP library.

Run the native Office parser regression suite with `python3 tests/office-preview/test_runner.py` on Linux. It covers stored and deflated Word content, cached spreadsheet values, slide order, malformed XML, DTD rejection, excessive declared expansion, truncated ZIP and CRC corruption. Fixtures are minimal parser inputs rather than complete Office packages.

## Structured Word preview

`wordPreview(buffer)` returns bounded paragraph and table blocks with direct bold, italic and underline formatting and conventional Heading1–Heading6 styles. The UI creates only fixed DOM elements and text nodes. This is not a layout engine: lists, nested tables, hyperlinks, images, style inheritance, pagination and other unsupported constructs are not reconstructed. Native parser regression assertions cover a heading, bold text and a table cell. Full UI tests remain outstanding.

## Structured spreadsheet preview

The XLSX renderer now supports a structured workbook model via officePreview(buffer, 'xlsx', true). The original text API remains available. The viewer presents cached cell values in a read-only Tabler table, with column labels, row labels, worksheet selection and case-insensitive row filtering. It renders up to 200 matching rows and 100 populated columns, with explicit counts. Parsing is bounded to 100,000 cells and 2 MiB of accumulated cell/address text, in addition to the existing archive limits. Worksheet names are internal filenames, not workbook display names. Empty rows/columns, formulas, number/date formats, merged cells and charts are not reconstructed. All visible cell contents use textContent. Structured model regression assertions run in native WebKit; full table UI automation is still outstanding.

## Presentation navigation

PPTX uses the structured slide model and the separate presentation.mjs renderer. It provides previous/next buttons and direct slide selection. Slide order is numeric filename order; layouts, graphics, animations and relationship-defined order are not reproduced. The native regression suite exercises the model and next-slide interaction. This branch reconciles the spreadsheet changes from PR #43 with Word in main.

## OpenDocument preview

ODT, ODS and ODP reuse the Word, spreadsheet and presentation panels via namespace-aware content.xml parsing. ODT supports direct headings, paragraphs and basic tables; ODS supports direct rows, repeated nonempty cells and cached values, with empty repeated cells skipped; ODP supports page text in document order. Styles, images, list/group structures, merged cells, formulas, animations, encryption and complete document layout are not supported. Archive limits and CRC checks are reused; ODS expansion is separately bounded to 100,000 populated cells and spreadsheet coordinate limits. Synthetic native tests cover each model and rejection of excessive repeats. Full packages and file-picker/UI tests remain outstanding.
