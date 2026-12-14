import importlib.util
import json
from pathlib import Path
import tempfile
import unittest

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

    def test_invalid_names(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            (root / ".secret").write_text("do not embed")
            with self.assertRaises(ValueError):
                compiler.compile_resources(root, "embedded_assets")


if __name__ == "__main__":
    unittest.main()
