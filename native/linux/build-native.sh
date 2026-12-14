#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
root=$(pwd)
out="$root/.dub/native-linux"
mkdir -p "$out"
# Serialize concurrent DUB invocations in the same package checkout.
exec 9>"$out/build.lock"
flock 9
for tool in git python3 g++ ar pkg-config; do
    command -v "$tool" >/dev/null || { echo "Missing native build tool: $tool" >&2; exit 1; }
done
pkg-config --exists gtk+-3.0 webkit2gtk-4.1 || {
    echo "Install GTK3 and WebKitGTK 4.1 development packages" >&2
    exit 1
}
upstream="$out/webview"
if [ ! -d "$upstream/.git" ]; then
    git clone --depth 1 --branch 0.12.0 https://github.com/webview/webview.git "$upstream"
fi
[ "$(git -C "$upstream" describe --tags --exact-match HEAD)" = 0.12.0 ] || {
    echo "Unexpected Webview version in $upstream" >&2; exit 1;
}
python3 - "$upstream/core/include/webview/webview.h" <<'PY'
import pathlib, sys
p = pathlib.Path(sys.argv[1])
s = p.read_text()
old = '      gtk_compat::window_set_max_size(GTK_WINDOW(m_window), width, height);\n    }\n    return error_info{WEBVIEW_ERROR_INVALID_ARGUMENT, "Invalid hint"};'
new = '      gtk_compat::window_set_max_size(GTK_WINDOW(m_window), width, height);\n    } else {\n      return error_info{WEBVIEW_ERROR_INVALID_ARGUMENT, "Invalid hint"};\n    }\n    return {};'
if s.count(old) == 1:
    p.write_text(s.replace(old, new))
elif s.count(new) != 1:
    raise SystemExit("Unexpected upstream GTK implementation")
PY
# Cache by source contents, compiler and platform dependency versions.
stamp=$( { sha256sum "$0" native/linux/navigation.cpp native/linux/clipboard.cpp "$upstream/core/include/webview/webview.h" "$upstream/core/src/webview.cc"; g++ --version; g++ -dumpmachine; pkg-config --modversion gtk+-3.0 webkit2gtk-4.1; } | sha256sum | cut -d ' ' -f1 )
if [ -f "$out/libvibe_webview_native.a" ] && [ -f "$out/stamp" ] && [ "$(cat "$out/stamp")" = "$stamp" ]; then
    exit 0
fi
tmp=$(mktemp -d "$out/build.XXXXXX")
trap 'rm -rf "$tmp"' EXIT HUP INT TERM
flags=$(pkg-config --cflags gtk+-3.0 webkit2gtk-4.1)
g++ -std=c++11 -O2 -fPIC -DWEBVIEW_BUILD_STATIC -I"$upstream/core/include" $flags -c "$upstream/core/src/webview.cc" -o "$tmp/webview.o"
g++ -std=c++11 -O2 -fPIC -I"$upstream/core/include" $flags -c native/linux/navigation.cpp -o "$tmp/navigation.o"
g++ -std=c++11 -O2 -fPIC $flags -c native/linux/clipboard.cpp -o "$tmp/clipboard.o"
ar rcs "$tmp/libvibe_webview_native.a" "$tmp/webview.o" "$tmp/navigation.o" "$tmp/clipboard.o"
mv "$tmp/libvibe_webview_native.a" "$out/"
printf '%s\n' "$stamp" > "$out/stamp"
