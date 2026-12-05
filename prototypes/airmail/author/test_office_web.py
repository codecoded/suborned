"""Exercise download retention without rebuilding Godot or contacting a host."""
from concurrent.futures import ThreadPoolExecutor
import gzip
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest


PACKAGER = Path(__file__).with_name("office_web.py")
LOADER = ('return fetch(file).then(function (response) {});'
          'let link=document.getElementById("-gd-engine-icon");const old_icon=1;')
SHELL = ('<html><head><style></style></head><body><script src="index.js"></script><script>\n'
         'const GODOT_CONFIG = {"args": []};\nconst GODOT_THREADS_ENABLED = false;\n'
         'const engine = new Engine(GODOT_CONFIG);</script></body></html>')


class DownloadRetention(unittest.TestCase):
    def setUp(self):
        workspace = tempfile.TemporaryDirectory()
        self.addCleanup(workspace.cleanup)
        self.root = Path(workspace.name)
        self.site = self.root / "publish"
        (self.site / "mac").mkdir(parents=True)

    def prepare(self, name):
        source = self.root / name
        source.mkdir()
        (source / "index.js").write_text(LOADER)
        (source / "index.html").write_text(SHELL)
        (source / "index.wasm").write_bytes(b"engine")
        (source / "index.pck").write_bytes(name.encode())
        archive = self.root / (name + ".zip")
        archive.write_bytes(b"native-" + name.encode())
        return [sys.executable, str(PACKAGER), str(source), str(self.site), "--mac-archive", str(archive)]

    def listings(self):
        web = json.loads((self.site / "asset-map.json").read_text())["index.pck"]
        mac = json.loads((self.site / "mac.json").read_text())
        return web, mac

    def parts(self, names):
        return b"".join((self.site / name).read_bytes() for name in names)

    def test_rebuild_failure_retry_and_retention(self):
        artwork = [self.site / "reference.bin", self.site / "mac/reference.bin"]
        for path in artwork:
            path.write_bytes(b"keep")
        first, second, third = [self.prepare(name) for name in ("first", "second", "third")]
        subprocess.run(first, check=True)
        old_web, old_mac = self.listings()
        subprocess.run(second, check=True)
        current = self.listings()
        subprocess.run(second, check=True)
        self.assertEqual(self.listings(), current)
        old_shell = (self.site / "index.html").read_bytes()
        (self.root / "third/index.html").write_text("incompatible shell")
        self.assertNotEqual(subprocess.run(third, capture_output=True).returncode, 0)
        self.assertEqual(self.listings(), current)
        self.assertEqual((self.site / "index.html").read_bytes(), old_shell)
        (self.root / "third/index.html").write_text(SHELL)
        subprocess.run(third, check=True)
        web, mac = self.listings()
        self.assertEqual(web["previousFiles"], current[0]["files"])
        self.assertEqual(mac["previousParts"], current[1]["parts"])
        self.assertEqual(gzip.decompress(self.parts(web["previousFiles"])), b"second")
        self.assertEqual(self.parts(mac["previousParts"]), b"native-second")
        for name in old_web["files"] + old_mac["parts"]:
            self.assertFalse((self.site / name).exists())
        for path in artwork:
            self.assertEqual(path.read_bytes(), b"keep")

    def test_legacy_same_version_preserves_unlisted_rollback(self):
        subprocess.run(self.prepare("first"), check=True)
        old_web, old_mac = self.listings()
        fresh = self.prepare("second")
        subprocess.run(fresh, check=True)
        for name, field in (("asset-map.json", "previousFiles"), ("mac.json", "previousParts")):
            path = self.site / name
            data = json.loads(path.read_text())
            entry = data["index.pck"] if name == "asset-map.json" else data
            del entry[field]
            path.write_text(json.dumps(data))
        subprocess.run(fresh, check=True)
        self.assertEqual(gzip.decompress(self.parts(old_web["files"])), b"first")
        self.assertEqual(self.parts(old_mac["parts"]), b"native-first")

    def test_parallel_releases_keep_both_downloads(self):
        commands = [self.prepare(name) for name in ("east", "west")]
        with ThreadPoolExecutor(max_workers=2) as workers:
            jobs = [workers.submit(subprocess.run, cmd, check=True) for cmd in commands]
            for job in jobs:
                job.result()
        web, mac = self.listings()
        game = gzip.decompress(self.parts(web["files"]))
        earlier = gzip.decompress(self.parts(web["previousFiles"]))
        self.assertEqual({game, earlier}, {b"east", b"west"})
        self.assertEqual(self.parts(mac["parts"]), b"native-" + game)
        self.assertEqual(self.parts(mac["previousParts"]), b"native-" + earlier)
        self.assertEqual(hashlib.sha256(self.parts(mac["parts"])).hexdigest(), mac["sha256"])


if __name__ == "__main__":
    unittest.main()
