# Technical Measurement Services

The renderer-independent D API provides Euclidean point distance, three-point angle (ABC, radians), point-cloud axis-aligned bounding boxes (AABB), dimensions, diagonal, box volume, union, and affine transformation of a local AABB into a conservative world-space AABB.

Coordinates must be finite and in a common coordinate frame. The module does not infer a unit system: distances and dimensions use the input length unit, volume uses its cube. Coincident angle endpoints, empty bounds, non-affine transforms and nonfinite/overflowed results are rejected. Zero-volume bounds are valid. Bounding-box volume is not solid/material volume; transformed boxes can overestimate the true transformed mesh extent.

```d
import vibe.webview.graphics;
auto distance = distance3D([0.0,0,0], [3.0,4,0]); // 5 model units
Bounds3D bounds;
bounds.includePoint([-1.0,-2,-3]);
bounds.includePoint([1.0,2,3]);
auto dimensions = bounds.dimensions(); // [2,4,6]
auto worldBounds = bounds.transformed(Matrix4.init);
```

The functions require no graphics context or network access. Unit tests cover distances, right and straight angles, degenerate input, nonfinite coordinates, empty boxes, dimensions, volume, rotated/translated bounds and overflow.

This is the mathematical foundation, not a calibrated metrology system. Interactive mesh picking, coordinate conversion to engineering units, GLB vertex extraction, uncertainty, tolerances, annotations and UI integration remain future work. The initial branch is intentionally independent of the pending model registry PR; reconcile the graphics package exports when both are integrated.
