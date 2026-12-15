# Persistent Measurement Management

The assembly-viewer sample stores its versioned JSON measurement protocol in a local SQLite database. The graphics library itself remains independent of SQLite.

Default location: ~/.local/share/vibe-webview/assembly-viewer/measurements.sqlite (or under XDG_DATA_HOME when set). The store uses parameterized SQL and an atomic single-statement upsert per assembly. Save and delete operations prepare a candidate registry, persist it, and only then replace the live registry. Startup restores records, recalculates values from stored anchors and preserves IDs and the next-ID counter.

The protocol contains a nextId field in addition to the prior schema fields. The current restore API expects this field. Prior session-only protocols are not automatically imported. Storage is bounded to 500 records and 8 MiB per snapshot. SQLite round-trip tests use a temporary on-disk database and check persistence, deletion, assembly separation and ID continuity.

SQLite is linked by the sample, not the general graphics package. Data is local and unencrypted; this is not a classified-data storage or certified measurement solution. Run only one writer instance per database; concurrent processes could overwrite each other's snapshots. The file is not synchronized or backed up automatically. Revision tracking, CSV export, tolerances, import UI and actual GPU interaction tests remain future work.
