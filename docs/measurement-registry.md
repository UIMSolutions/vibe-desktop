# Measurement Registry

The D registry stores up to 500 named measurement snapshots per assembly in memory. Each record includes a monotonic session ID, measurement kind, component-local and captured world points, explosion factor, user-entered scale, calculated value and unit. IDs are decimal strings in JSON. Distances are calculated in millimeters using the supplied scale; angles are calculated in degrees. The backend validates finite coordinates, anchor counts and scale limits and computes the result rather than accepting a client-supplied result. Records are returned by defensive copy.

The Assembly Viewer exposes authenticated GET and POST /api/measurements and POST /api/measurements/remove. The frontend captures a completed measurement, lets the user name it, lists saved session records and displays the versioned JSON protocol for copying. Component IDs are checked against the assembly. World coordinates and local anchors are supplied by the frontend and are not independently verified against mesh geometry or scene transformations. Captures reflect the displayed exploded configuration, not necessarily the assembled state.

Records are lost on application restart. No durable storage, file export, import, editing, timestamps, revision binding, measurement certification or persistent graphical overlays are implemented yet. The user-entered scale is illustrative. Existing protected-mode rules remain unchanged.

Unit tests exercise quantity calculation, defensive copies, invalid inputs, removal and monotonic IDs. Existing CI compiles the example and checks JavaScript syntax; interactive GPU and endpoint behavior remain to be tested.
