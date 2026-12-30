# Web export and multiplayer

Install Godot 4.8 with matching Web export templates and Python 3.9 or newer. The launcher uses only the Python standard library. Python exports the project through Godot, starts the room and serves static files; Godot runs the game rules.

## Windows and Linux

| Platform | This computer | Trusted private network |
| --- | --- | --- |
| Windows | `python start-local.py` | `python start-local.py --lan` |
| Linux | `python3 start-local.py` | `python3 start-local.py --lan` |

Run from the project root or pass the absolute path to the Python script from any directory. The launcher checks `GODOT`, then `godot4` and `godot` on PATH, then the original Windows installation. Pass `--godot` with the editor executable to override discovery. Use the native editor and templates for each OS. The Windows shortcuts `.\start-local.ps1` and `.\start-local.ps1 -Lan` still work and forward `-Godot` and `-Python` overrides.

Choose the printed LAN address on the same subnet as the phone, not a VPN or virtual adapter. Keep the terminal open; Ctrl+C stops both services.

The two-terminal Windows commands below are an alternative, not an extra step.

## Terminal 1: export and serve

```powershell
$godot = 'C:\Godot\Godot_v4.8-stable_win64_console.exe'
New-Item -ItemType Directory -Force build\web | Out-Null
& $godot --headless --export-release Web build\web\index.html
if ($LASTEXITCODE -ne 0) { throw 'Web export failed' }
& C:\Python314\python.exe -m http.server 8186 --bind 127.0.0.1 --directory build\web
```

## Terminal 2: start the authoritative room

```powershell
& C:\Godot\Godot_v4.8-stable_win64_console.exe --headless --script res://server/server.gd
```

Open <http://127.0.0.1:8186/> in two windows. Do not open the HTML file directly. The single-threaded Web build needs WebGL 2 but not cross-origin isolation. For solo practice only Terminal 1 is needed. Stop each service with Ctrl+C. Re-export after modifying the client; restart the room after modifying shared rules.

## Phone on a trusted Wi-Fi network

Replace the HTTP bind address with `0.0.0.0` and append `-- --lan` to the Godot server command. Open `http://<PC-LAN-IP>:8186/` on the phone in landscape mode. Use the PC's IPv4 address, not localhost. Allow TCP 8186 and 9080 only on the trusted private network if required. The client connects to the page hostname on port 9080. Do not expose these development services to the Internet.

## Remote deployment plan

**Design only.** No image recipe, pipeline or cloud resources are provisioned by this guide. Local development stays native: Godot and Python only. Do not install Docker, Podman or a VM on a restricted workstation. Build and test Linux images only on an approved remote runner with permission to access the project and registry.

### What runs where

| Component | Responsibility |
| --- | --- |
| Approved Linux runner | Use Godot and [Podman](https://podman.io/) in rootless mode to build and test the release. Neither Docker Desktop nor a Docker daemon is required. |
| Private OCI registry | Store the Linux server image by immutable digest. The runner can publish; the runtime needs pull access only. |
| Azure Static Web Apps | Serve the contents of `build/web` over HTTPS, including `.wasm` as `application/wasm`. It does not run the simulation. |
| Azure Container Apps | Run the [headless room](../server/README.md) behind HTTPS ingress with WebSocket support. No user-managed VM is required. |

Godot, Python and Podman are open-source software. OCI is an open image standard. Azure hosting is a managed commercial service, not free software or a guarantee of zero cost. The same image can run under Podman on an approved Linux host with a WebSocket-capable reverse proxy instead.

### Resolve these before deploying

1. **Route the browser to the room.** The current [client](../scripts/main.gd) connects to `ws://<page-hostname>:9080` on HTTP and `wss://<page-host>/race` on HTTPS. Publishing the client and room to two unrelated hostnames does not connect them. For separate Azure endpoints, first add a deployment-configured public `wss://<room-host>/race` URL to the client and preserve local HTTP behavior. Alternatively, keep the client unchanged and put a WebSocket-capable gateway in front of both origins: route `/race` to the room and all other paths to the static site. Do not rewrite `/race` to `index.html`.
2. **Separate health checks from players.** The room has no health endpoint. Add a separate internal health listener that reports readiness after the course loads and the game socket binds. Configure startup, readiness and liveness probes explicitly against that listener. Check the deployed revision: the portal can add default TCP probes on the ingress target port. Connecting a probe to 9080 can reset a waiting room.
3. **Restrict access.** Use an approved private test audience and network restrictions. The prototype does not authenticate players. Do not enable unrestricted public access until admission controls, traffic limits and room isolation are in place.

### Release sequence on the approved runner

1. Select a single commit for both artifacts. Use the Linux Godot 4.8 editor and matching Web templates. Run `godot --headless --import`, `godot --headless --script res://tools/verify_race.gd`, then create `build/web` and run `godot --headless --export-release Web build/web/index.html`. Stop if any step fails.
2. Prepare a Linux image with a verified Godot binary, its runtime libraries and license notices. Keep the project root as the working directory. Preserve `project.godot`, `server/server.gd`, `scripts/race.gd` and `scenes/sunset_quay.tres` with their relative paths, plus any new runtime dependencies. Do not use the Web export as the server: its preset excludes `server/`. Run as a non-root user with a writable Godot user-data directory.
3. Use `godot --headless --script res://server/server.gd -- --lan` as the process command. Build an OCI image with Podman for the target Linux architecture. Test it with two real WebSocket clients before pushing. Record the commit, Web artifact and server digest together. Keep credentials out of the image and browser files.
4. Deploy the digest to Container Apps with external **HTTP** ingress, TLS termination, target port **9080** and the separate health probes above. Clients connect on **443** using WSS. Use one active revision, minimum **1** and maximum **1** replica for the prototype. A warm replica incurs costs. Multiple independent replicas can split the two players into different rooms; session affinity alone does not pair them.
5. Publish the matching Web artifact to Static Web Apps with the selected routing arrangement. Schedule updates between races: replacing a process loses its in-memory room.

### Acceptance and rollback

- Open the HTTPS site on two devices. Check that the WebAssembly loads, and that each browser's WebSocket request returns **101 Switching Protocols** rather than HTML. Leave the first browser active and waiting through several health checks before joining the second.
- Confirm both pilots see the same countdown, leader and result. Disconnect one during a second race; both slots should become available again. Check the [room logs](../server/README.md#operations).
- If verification fails, pause new joins, restore the previous server digest or revision **and** its matching static artifact and endpoint configuration, then repeat the two-device test. A rollback cannot restore an interrupted race.

References: [Container Apps ingress and WebSockets](https://learn.microsoft.com/en-us/azure/container-apps/ingress-overview) and [health probe defaults](https://learn.microsoft.com/en-us/azure/container-apps/health-probes).
