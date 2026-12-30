"""Prepare a browser export and Azure Container Apps patch for the same revision."""

import argparse
import hashlib
import json
from pathlib import Path
import re


ROOT = Path(__file__).resolve().parents[1]
SERVER = ROOT / "server"
RUNTIME_FILES = (
    "project.godot",
    "scripts/race.gd",
    "scripts/protocol.gd",
    "scenes/sunset_quay.tres",
    "server/server.gd",
)


def room_patch(commit, image):
    patch = json.loads((SERVER / "release.json").read_text(encoding="utf-8"))
    container = patch["properties"]["template"]["containers"][0]
    container["env"] = [{"name": "OVERFLUX_COMMIT", "value": commit}]
    if image == "public-source":
        # A new GHCR package starts private, even for a public repository.
        manifest = {name: hashlib.sha256((ROOT / name).read_bytes()).hexdigest() for name in RUNTIME_FILES}
        container["image"] = "docker.io/library/python@sha256:139b4d7d7a59d354cc889099e972f4b3e1652b71ee03209024e74c76660d8ac7"
        container["command"] = ["python3"]
        container["args"] = ["-c", (SERVER / "run_from_source.py").read_text(encoding="utf-8"), json.dumps(manifest)]
        for probe in container["probes"]:
            if probe["type"] == "Startup":
                probe["failureThreshold"] = 60
    elif re.fullmatch(r"ghcr\.io/izavala97/overflux-server@sha256:[0-9a-f]{64}", image):
        container["image"] = image
    else:
        raise ValueError("Expected a pinned Overflux image or explicit public-source mode")
    return patch


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("commit")
    parser.add_argument("host")
    parser.add_argument("image")
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    if not re.fullmatch("[0-9a-f]{40}", args.commit):
        parser.error("Expected a full commit SHA")
    host = args.host.replace(".internal.", ".")
    if not re.fullmatch(r"ca-overflux-prod\.[a-z0-9.-]+\.azurecontainerapps\.io", host):
        parser.error("Unexpected room hostname")
    patch = room_patch(args.commit, args.image)
    index = ROOT / "build" / "web" / "index.html"
    html = index.read_text(encoding="utf-8")
    if html.count("</head>") != 1 or "globalThis.OVERFLUX_ROOM" in html:
        parser.error("Start from a fresh Godot Web export")
    config = (
        f'<meta name="overflux-commit" content="{args.commit}">\n'
        f"<script>globalThis.OVERFLUX_ROOM='wss://{host}/race'</script>\n"
    )
    index.write_text(html.replace("</head>", config + "</head>"), encoding="utf-8")
    args.output.write_text(json.dumps(patch), encoding="utf-8")


if __name__ == "__main__":
    main()
