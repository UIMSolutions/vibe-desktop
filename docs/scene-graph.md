# Hierarchical scene graph

The renderer-independent D API builds a parent-first snapshot from a validated AssemblyModel. Each occurrence produces one SceneNode with local and world matrices, parent ID and model resource metadata. Matrices use column-major storage and column vectors, compatible with Three.js Matrix4.fromArray. Local transforms are T * Rx * Ry * Rz * S, Euler XYZ in radians; world = parent world * local. Nonfinite computed values are rejected.

The Assembly Viewer imports sample positions into the domain model and exposes the matrices through authenticated GET /api/scene. Three.js creates nested Group objects using local matrices; meshes are attached to the corresponding group. Explosion offsets are applied to the illustrative mesh in its local frame, leaving the domain matrices unchanged.

The scene graph does not instantiate multiple physical meshes from a BOM quantity. Each occurrence has one graphic node; per-instance geometry, arbitrary-depth UI tree, GLB resource loading, editing, and engineering collision or measurement remain future work. D unit tests cover translation, parent rotation and scale, and parent-first ordering. Actual interactive GPU rendering remains unverified.
