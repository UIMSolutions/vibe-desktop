# Vibe Desktop migration

The new public `vibe.desktop` namespace re-exports the existing implementation under `vibe.webview`. Both namespaces refer to the same types; no duplicated runtime or native library is introduced. Existing imports remain supported. Internal native, queue and security modules are not re-exported as new public entry points.

```d
import vibe.desktop;
import vibe.desktop.widgets;
import vibe.desktop.chartbuilder;
import vibe.desktop.graphics;
import vibe.desktop.resources.registry : ResourceRegistry;
import vibe.desktop.resources.router : mountResources;
```

During this compatibility stage the DUB dependency remains `vibe-webview`. The GitHub repository rename and DUB package rename are separate operations. The GitHub repository is now `UIMSolutions/vibe-desktop`. The DUB package rename is a separate future compatibility step; coordinate DUB metadata, example and test manifests, workflow references and dependent repositories before undertaking it. Keep the existing namespace until a documented deprecation policy and downstream migration are complete. Native C ABI names remain stable. Capture widgets are developed separately in PR #48.
