import gzip
import tempfile
import unittest
from pathlib import Path

from web_boot_transport import BOOT_FETCH, FETCH, HTML_START, prepare_boot_transport


class BootTransportTest(unittest.TestCase):
    def test_custom_export_is_lossless_repeatable_and_keeps_old_sidecars(self):
        with tempfile.TemporaryDirectory() as scratch:
            folder = Path(scratch) / "a nested folder"
            folder.mkdir()
            html = folder / "play.html"
            html.write_text("<head></head><body></body>", encoding="utf-8")
            loader = folder / "Village.js"
            loader.write_text(FETCH, encoding="utf-8")
            wasm = folder / "Village.wasm"
            pack = folder / "Village.pck"
            wasm.write_bytes(b"\0asm0123456789")
            pack.write_bytes(b"GDPC0123456789")

            assets = prepare_boot_transport(html, "Village")
            for name, row in assets.items():
                original = folder.joinpath(name).read_bytes()
                self.assertEqual(row["size"], len(original))
                self.assertEqual(gzip.decompress(folder.joinpath(row["url"]).read_bytes()), original)
            self.assertEqual(assets["Village.wasm"]["mime"], "application/wasm")
            html_data = html.read_bytes()
            self.assertEqual(loader.read_text(encoding="utf-8").count(BOOT_FETCH), 1)
            self.assertEqual(html_data.count(HTML_START.encode()), 1)
            old_pack = folder / assets["Village.pck"]["url"]
            modified = old_pack.stat().st_mtime_ns
            self.assertEqual(prepare_boot_transport(html, "Village"), assets)
            self.assertEqual(html.read_bytes(), html_data)
            self.assertEqual(old_pack.stat().st_mtime_ns, modified)

            pack.write_bytes(b"GDPCnew000000")
            updated = prepare_boot_transport(html, "Village")
            self.assertNotEqual(updated["Village.pck"]["url"], assets["Village.pck"]["url"])
            self.assertEqual(gzip.decompress(old_pack.read_bytes()), b"GDPC0123456789")
            self.assertEqual(updated["Village.wasm"], assets["Village.wasm"])


if __name__ == "__main__":
    unittest.main()
