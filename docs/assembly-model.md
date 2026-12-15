# Assembly Model Framework (initial API)

The D domain model is independent of Three.js and HTTP. Occurrence IDs are unique in one rooted tree; part numbers can recur. Each occurrence has a positive integer quantity, parent reference, name, optional material and model-resource reference, and local translation, XYZ Euler rotation in radians and positive scale. The model accepts arbitrary tree depth within a 100,000-node limit. It rejects duplicate IDs, missing parents, multiple roots, disconnected cycles, invalid transforms and leaves without part numbers.

The leaf BOM multiplies quantities along the root-to-leaf path, aggregates by part number, checks unsigned 64-bit overflow and sorts by part number. It intentionally excludes intermediate assemblies. Fractional quantities, units of measure, revisions, effectivity and alternate components are not modeled. Model-resource strings are metadata, not trusted file paths or permission grants. World transforms and model loading are not implemented.

The assembly-viewer sample maps its existing two-level embedded JSON into the D model and serves its computed BOM through authenticated GET /api/bom. Quantities are decimal strings in JSON to preserve 64-bit precision in JavaScript. The frontend keeps the existing demonstration geometry and consumes the authoritative BOM. It does not yet render arbitrary-depth trees or use domain transforms for mesh placement. No persistence or PLM integration is implemented.

D unit tests cover nested quantities, repeated part numbers, input order, defensive copies, invalid parents, duplicate IDs, cycles and overflow. Full CI is required before merge.
