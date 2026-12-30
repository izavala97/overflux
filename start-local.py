"""Export Overflux and serve a local two-player room on Windows or Linux."""

import argparse
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from ipaddress import IPv4Address
import os
from pathlib import Path
import shutil
import socket
import subprocess
import sys
from tempfile import TemporaryDirectory
import time


ROOT = Path(__file__).resolve().parent
WEB = ROOT / "build" / "web"


def find_godot(requested):
    if requested:
        engine = shutil.which(requested)
    else:
        engine = shutil.which("godot4") or shutil.which("godot")
        if not engine and os.name == "nt":
            engine = shutil.which(r"C:\Godot\Godot_v4.8-stable_win64_console.exe")
    if not engine:
        raise FileNotFoundError("Godot not found. Set GODOT or pass --godot with the editor path.")
    return Path(engine).resolve()


def lan_addresses():
    try:
        hosts = socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET)
    except socket.gaierror as error:
        print(f"Hostname lookup failed; checking the default route: {error}", file=sys.stderr)
        hosts = []
    addresses = {IPv4Address(host[4][0]) for host in hosts}
    # Linux hostnames often resolve only to loopback. Ask the local routing
    # table for the default interface without sending a datagram.
    if not any(not ip.is_loopback for ip in addresses):
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as route:
            route.connect(("192.0.2.1", 80))
            addresses.add(IPv4Address(route.getsockname()[0]))
    return sorted(ip for ip in addresses if not ip.is_loopback and not ip.is_link_local)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lan", action="store_true", help="Allow devices on a trusted private network")
    parser.add_argument("--godot", default=os.getenv("GODOT"), help="Godot 4.8 editor executable")
    args = parser.parse_args()
    engine = find_godot(args.godot)
    bind = "0.0.0.0" if args.lan else "127.0.0.1"
    addresses = lan_addresses() if args.lan else []
    handler = partial(SimpleHTTPRequestHandler, directory=str(WEB))
    with TemporaryDirectory() as temp, ThreadingHTTPServer((bind, 8186), handler, bind_and_activate=False) as web:
        web.server_bind()
        WEB.mkdir(parents=True, exist_ok=True)
        subprocess.run([engine, "--headless", "--export-release", "Web", WEB / "index.html"],
                       cwd=ROOT, check=True)
        # Stop the actual engine, not its Windows console wrapper.
        if os.name == "nt" and engine.name.endswith("_console.exe"):
            engine = engine.with_name(engine.name.replace("_console.exe", ".exe"))
        log = Path(temp) / "room.log"
        command = [engine, "--headless", "--log-file", log, "--script", "res://server/server.gd"]
        if args.lan:
            command.extend(["--", "--lan"])
        room = subprocess.Popen(command, cwd=ROOT)
        try:
            deadline = time.monotonic() + 15
            while room.poll() is None:
                # Wait for actual game startup, without opening an extra peer.
                if log.exists() and "Overflux listening on" in log.read_text(encoding="utf-8"):
                    break
                if time.monotonic() >= deadline:
                    raise TimeoutError("Room did not open port 9080.")
                time.sleep(0.1)
            else:
                detail = log.read_text(encoding="utf-8") if log.exists() else "No engine log."
                raise RuntimeError(f"Room failed to start (exit {room.returncode}). {detail}")
            web.server_activate()
            print("PC: http://127.0.0.1:8186/")
            for ip in addresses:
                print(f"LAN: http://{ip}:8186/")
            print("Create a room and share its code, or choose Quick race on both devices. Ctrl+C stops both services.", flush=True)
            web.timeout = 0.5
            while room.poll() is None:
                web.handle_request()
            raise RuntimeError(f"Room stopped unexpectedly (exit {room.returncode}).")
        finally:
            if room.poll() is None:
                room.terminate()
                try:
                    room.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    room.kill()
                    room.wait()


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\nStopped.")
    except (OSError, RuntimeError, subprocess.CalledProcessError) as error:
        sys.exit(f"Overflux: {error}")
