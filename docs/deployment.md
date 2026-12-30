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

The [bootstrap template](../infra/main.bicep) provisions infrastructure only. It does not publish the Web build or a playable server. Local development stays native: Godot and Python only. Do not install Docker, Podman or a VM on a restricted workstation. Build and test Linux images only on an approved remote runner with permission to access the project and registry.

### Live deployment

The [browser game](https://white-sea-0facfc010.8.azurestaticapps.net/) connects to `wss://ca-overflux-prod.gentleriver-a5be7111.mexicocentral.azurecontainerapps.io/race`. The initial live client was published directly with the Azure Static Web Apps CLI from commit `45de3e33fbebf5319297111b00650fc09b020c0a` while GitHub runners were delayed.

The original room revision `ca-overflux-prod--0000001` predates lobby support. Do not pair it with a current browser build. New releases put the full Git commit in the `OVERFLUX_COMMIT` environment variable on the room and in the `overflux-commit` HTML meta tag on the site.

### First deployment only

Use a separate personal Azure CLI profile. From the project root in PowerShell:

```powershell
$env:AZURE_CONFIG_DIR = Join-Path $HOME '.azure-games'
az login
$sub = Read-Host 'Personal subscription ID'
$group = 'KulcanGames-RG'
az account show --subscription $sub --query '{subscription:name,id:id}' -o table
if ($LASTEXITCODE) { throw 'Cannot verify subscription' }
az resource show --subscription $sub -g $group --resource-type Microsoft.Web/staticSites -n swa-vet-ultrasound-sim-prod --query id -o tsv
if ($LASTEXITCODE) { throw 'Unexpected destination: existing game not found' }
az deployment group what-if --subscription $sub -g $group --mode Incremental --template-file infra\main.bicep
if ($LASTEXITCODE) { throw 'Preview failed' }
```

Stop unless the preview adds only `swa-overflux-prod` (Free, Central US), `cae-kulcan-games-prod` (Consumption, Mexico Central) and `ca-overflux-prod` (Mexico Central), with no changes or deletions. Static Web Apps does not offer Mexico Central in this subscription. Check subscription quotas and pricing first. Consumption, traffic and platform-managed resources can incur charges. Do not delete the shared group or environment to remove a single game.

After review and approval, in the same terminal:

```powershell
az deployment group create --subscription $sub -g $group --name overflux-bootstrap --mode Incremental --template-file infra\main.bicep --confirm-with-what-if
```

The temporary Microsoft sample image is internal only, port 80, zero to one replicas. No registry credentials, dedicated profile or logging workspace are provisioned. **Do not reapply this bootstrap unchanged after releasing the server**: it would replace the game with the sample. Update the template first with the approved image digest, registry access, game port, probes and routing described below.

### What runs where

| Component | Responsibility |
| --- | --- |
| Approved Linux runner | Use Godot and [Podman](https://podman.io/) in rootless mode to build and test the release. Neither Docker Desktop nor a Docker daemon is required. |
| GitHub Container Registry | Store `ghcr.io/izavala97/overflux-server` by immutable digest. Actions publishes with its temporary package token. Azure can pull the image directly once it is public. |
| Azure Static Web Apps | Serve the contents of `build/web` over HTTPS, including `.wasm` as `application/wasm`. It does not run the simulation. |
| Azure Container Apps | Run the [headless room](../server/README.md) behind HTTPS ingress with WebSocket support. No user-managed VM is required. |

Godot, Python and Podman are open-source software. OCI is an open image standard. Azure hosting is a managed commercial service, not free software or a guarantee of zero cost. The same image can run under Podman on an approved Linux host with a WebSocket-capable reverse proxy instead.

### Release from GitHub Actions

Every push to `main` starts one [Overflux workflow](../.github/workflows/ci.yml). No commit markers or manual release step are needed. **Actions > Overflux > Run workflow** on `main` also runs a release. Pull requests and manual runs on other branches have no publishing job. GitHub serializes releases for the same ref with `queue: max` (up to 100 pending runs), so a new push does not interrupt an active rollout. A server revision change can interrupt in-memory races.

1. **Test.** Run the track, control and gameplay checks and exercise private rooms, matchmaking and the health port. Only a passing run can enter the privileged publish job.
2. **Build.** Export the browser game and test the Linux [Containerfile](../server/Containerfile) on the hosted runner with Podman. Push the tested image to GHCR. No local container engine is needed.
3. **Prepare.** The [Azure login action](../.github/actions/azure/action.yml) uses Entra OIDC for this repository's `main` branch. Scope Container Apps Contributor to the room and the custom Static Site Publisher role (read plus listsecrets) to the site. The workflow fetches and masks the deployment key before modifying the server. Protect `main` and review workflow changes before merging.
4. **Server first.** [Release preparation](../tools/prepare_release.py) pins both artifacts to the push SHA and injects `globalThis.OVERFLUX_ROOM` into the Web export. Apply the [room settings](../server/release.json) to the existing Container App, keeping zero to one replica and probes on 9081. Wait for the new ready revision, then verify two players can join a private race over WSS. A failed server check stops Web publication.
5. **Web last.** Publish the export from the same checkout, then compare the live HTML, JavaScript, WebAssembly and game pack byte-for-byte with that export. A failed Web upload may leave the previous client online; check both commit markers before retrying.

**Package visibility.** New GHCR packages are private by default. If the image is private and the repository is public, the workflow reports a warning and runs the [source launcher](../server/run_from_source.py) in the pinned Python image. It drops privileges, downloads the public commit and Godot, and verifies the runtime file hashes and editor checksum on each cold start. This depends on GitHub availability. Keep the runtime file list in `tools/prepare_release.py` in sync with the Containerfile. For faster cold starts, the package owner can enable public reads under **Packages > overflux-server > Package settings**. The next release verifies anonymous access and uses the prebuilt image digest instead. No visibility is changed automatically. A private repository and a private image together require separate registry credentials and are not supported by this setup.

### Acceptance and rollback

- Open the HTTPS site on two devices. Check that the WebAssembly loads, and that each browser's WebSocket request returns **101 Switching Protocols** rather than HTML. Leave the first browser active and waiting through several health checks before joining the second.
- Create a room and use Join by code on the other device. Confirm both pilots see the same countdown, leader and result. Disconnect one during a second race; the invite should stop working without affecting other rooms. Check [close reasons](../server/README.md#operations).
- If verification fails, pause new joins, restore the previous server digest or revision **and** its matching static artifact and endpoint configuration, then repeat the two-device test. A rollback cannot restore an interrupted race.

References: [Container Apps ingress and WebSockets](https://learn.microsoft.com/en-us/azure/container-apps/ingress-overview) and [health probe defaults](https://learn.microsoft.com/en-us/azure/container-apps/health-probes).
