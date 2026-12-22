import importlib.util
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("compiler", Path(__file__).with_name("resource-compiler.py"))
compiler = importlib.util.module_from_spec(spec)
spec.loader.exec_module(compiler)


class ResourceCompilerTests(unittest.TestCase):
    def test_bundle(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            (root / "index.html").write_text("hello")
            (root / "icons").mkdir()
            (root / "icons" / "test.png").write_bytes(b"\x00\xff")
            source, manifest = compiler.compile_resources(root, "embedded_assets")
            self.assertEqual((source, manifest), compiler.compile_resources(root, "embedded_assets"))
            self.assertIn('import("icons/test.png")', source)
            mixin, mixin_manifest = compiler.compile_resources(root, "embedded_assets", mixin=True)
            self.assertNotIn("module embedded_assets;", mixin)
            self.assertIn("void registerEmbeddedResources", mixin)
            self.assertEqual(manifest, mixin_manifest)
            rows = json.loads(manifest)
            self.assertEqual([r["path"] for r in rows], ["/icons/test.png", "/"])
            self.assertEqual(rows[0]["size"], 2)
            self.assertEqual(rows[1]["sha256"], "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824")
            with self.assertRaises(ValueError):
                compiler.compile_resources(root, "bad;name")
            (root / "link").symlink_to(root / "index.html")
            with self.assertRaises(ValueError):
                compiler.compile_resources(root, "embedded_assets")

    def test_chunked_binary_and_empty_assets(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            data = bytes(range(256)) * 600
            (root / "large.bin").write_bytes(data)
            (root / "empty.bin").touch()
            # Generation must not fall back to whole-file reads.
            with patch.object(Path, "read_bytes", side_effect=AssertionError):
                source, manifest = compiler.compile_resources(root, "assets")
            rows = json.loads(manifest)
            self.assertEqual(rows[0]["size"], 0)
            self.assertEqual(rows[0]["sha256"], hashlib.sha256(b"").hexdigest())
            self.assertEqual(rows[1]["size"], len(data))
            self.assertEqual(rows[1]["sha256"], hashlib.sha256(data).hexdigest())
            self.assertIn('import("large.bin")', source)

    def test_exact_bundle_limit_and_overflow(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            (root / "a").write_bytes(b"1234")
            (root / "b").write_bytes(b"5678")
            with patch.object(compiler, "MAX_BYTES", 8):
                _, manifest = compiler.compile_resources(root, "assets")
                self.assertEqual(sum(r["size"] for r in json.loads(manifest)), 8)
                (root / "b").write_bytes(b"56789")
                with self.assertRaisesRegex(ValueError, "exceeds"):
                    compiler.compile_resources(root, "assets")

    def test_fingerprint_detects_size_changes(self):
        with tempfile.TemporaryDirectory() as work:
            asset = Path(work) / "asset"
            asset.write_bytes(b"abc")
            for expected_size in (2, 4):
                with self.assertRaisesRegex(ValueError, "changed"):
                    compiler.fingerprint(asset, expected_size)

    def test_invalid_names(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            (root / ".secret").write_text("do not embed")
            with self.assertRaises(ValueError):
                compiler.compile_resources(root, "embedded_assets")


if __name__ == "__main__":
    unittest.main()
