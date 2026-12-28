title: Install on Windows
desc: Install AtyaDB Sight on Windows with Docker Desktop and the PowerShell installer.

## Prerequisites

Before you run the installer, make sure:

- **Docker Desktop is installed _and running_.** AtyaDB Sight runs as a container, so [Docker Desktop](https://docs.docker.com/desktop/setup/install/windows-install/) must be installed and started — its tray icon showing **Running** — with Linux containers (the default). "Installed but not started" is the most common cause of a failed install; the installer now stops with a clear message if the engine is not running.
- **Host port 8080 is free.** That is the default. If another program already uses it — including a legacy `dbpulse-hub` container from before the rename — the installer stops and names what holds the port. Free it, or choose another port with `-Port <N>`.
- **You run PowerShell from the folder where you downloaded `install.ps1`** (for example your Downloads folder), not `C:\Windows\System32`. Otherwise `.\install.ps1` is "not recognized".

## Use the installer script

```powershell
Invoke-WebRequest https://atyadb.com/dl/install.ps1 -OutFile install.ps1
notepad install.ps1        # read it before you run it
powershell -ExecutionPolicy Bypass -File .\install.ps1 install
```

The script pulls the image, starts the hub, waits until it is healthy, then prints the address and the setup token.

| Option | Meaning | Default |
|---|---|---|
| `-Port N` | Port on the host | 8080 |
| `-Tag T` | Image version | 6.8.0 |
| `-Name N` | Container name | `atyadb-sight` |
| `-Registry R` | Pull from your own registry | `atyadb` on Docker Hub |
| `-Offline FILE` | Load the image from a [bundle](install-offline.html) | |

If port 8080 is taken, choose another: `.\install.ps1 install -Port 9000`. The installer tells you which container or process holds a busy port; a leftover `dbpulse-hub` container from before the rename can be removed with `docker rm -f dbpulse-hub` (its data volume is kept).

## Use Docker directly

```powershell
docker run -d --name atyadb-sight -p 8080:8080 -v atyadb-sight-data:/data --restart unless-stopped atyadb/atyadb-sight:6.8.0
docker exec atyadb-sight cat /data/first-admin-token.txt
```

## Good to know

- To monitor a database on the same Windows machine, enter `host.docker.internal` as its host.
- Docker Desktop normally starts when you sign in to Windows. For a hub that must always run, use a Linux server.

## Remove the hub

```powershell
.\install.ps1 uninstall
```

The data volume is kept. `docker volume rm atyadb-sight-data` deletes it for good.
