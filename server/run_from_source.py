"""Azure cold start for a public release while its prebuilt OCI image is private."""

import hashlib
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
from urllib.request import urlopen
from zipfile import ZipFile


def download(url, path):
    with urlopen(url, timeout=45) as response, path.open("wb") as output:
        shutil.copyfileobj(response, output)


def verify(path, digest):
    with path.open("rb") as source:
        if hashlib.file_digest(source, "sha256").hexdigest() != digest:
            raise ValueError(f"SHA-256 mismatch for {path}")


os.setgroups([])
os.setgid(65532)
os.setuid(65532)
os.environ["HOME"] = tempfile.mkdtemp()
os.chdir(os.environ["HOME"])
revision = os.environ["OVERFLUX_COMMIT"]
archive = Path("release.zip")
download(f"https://codeload.github.com/izavala97/overflux/zip/{revision}", archive)
with ZipFile(archive) as code:
    for name, sha in json.loads(sys.argv[1]).items():
        target = Path(name)
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(code.read(f"overflux-{revision}/{name}"))
        verify(target, sha)

binary = "Godot_v4.8-stable_linux.x86_64"
download(f"https://github.com/godotengine/godot-builds/releases/download/4.8-stable/{binary}.zip", archive)
verify(archive, "df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893")
with ZipFile(archive) as editor, editor.open(binary) as source, open("godot", "wb") as output:
    shutil.copyfileobj(source, output)
archive.unlink()
os.chmod("godot", 0o755)
os.execl("./godot", "godot", "--headless", "--script", "res://server/server.gd", "--", "--lan", "--health")
