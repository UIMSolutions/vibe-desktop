# npm dependency policy

Generated node_modules directories are not source code and must not be committed. The example applications bundle their pinned npm dependencies at build time and embed the resulting resources in the executable. No npm installation or internet connection is required at application runtime.

The cleanup removes 2,603 tracked files from the Assembly Viewer and Charts Dashboard installation directories (approximately 104.5 MB uncompressed). The previous tree is retained at commit ba52ad9c0185c78799b543142c300a46e03cb0ac and on archive/npm-vendor-snapshot-20261215. Several historical commits describe vendor modifications; their equivalence to upstream packages has not been established. They are preserved for review, not silently adopted as maintained framework code. The current isolated Charts Dashboard build already installs the declared upstream packages rather than those tracked copies.

Any intended local library modification should be reviewed against the exact upstream version, then maintained in a dedicated source/patch directory or a separately versioned fork, with license notices and reproducible build integration. Do not edit installed dependencies in place. The archive branch is a temporary review reference, not an active development branch.

CI rejects tracked node_modules paths. Existing package manifests and build scripts remain intact. Lockfiles and npm ci for every example are a separate reproducibility improvement; the current builds still resolve declared package versions at build time. The cleanup does not rewrite Git history or shrink its historical object database.
