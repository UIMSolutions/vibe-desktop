# Interactive measurement tools

The Assembly Viewer supports selecting two visible surface points for distance or three points for angle ABC. The points are stored in the selected component wrapper's local frame and projected into current world coordinates whenever the explosion or visibility state changes. Yellow markers and connecting lines show the active measurement. Hiding a measured component hides the measurement; clearing or changing mode discards it. Only one measurement is active at a time.

The protected POST /api/measure accepts form fields kind, a, b and optionally c. Coordinates are JSON arrays of three numbers. The backend calls distance3D or angle3D and returns a numeric value and model-unit/rad designation. Invalid measurements return HTTP 400. The frontend converts radians to degrees and distances to millimeters using the explicit user-entered scale. The default scale is illustrative, not verified engineering calibration. Exploded views measure the currently displayed configuration, not the assembled state.

No persistent measurement registry, export, snapping, tolerance, uncertainty or certified metrology is implemented. Measurements are on the rendered demonstration geometry (including any fallback boxes), not necessarily actual CAD surfaces. No external service or CSP changes are required.

The existing CI compiles the example and checks bundled JavaScript syntax; mouse interaction and GPU rendering need separate runtime verification.
