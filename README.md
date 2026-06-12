<p align="center">
  <img src="assets/icons/amper.png" alt="Amper" width="96">
</p>

<h1 align="center">Amper Linux Control Panel</h1>

<p align="center">
  <strong>Open-source desktop control panel for Apache, PHP, MySQL, Nginx, and systemd services on Linux.</strong>
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-orange?style=flat-square" alt="MIT License"></a>
  <a href="#"><img src="https://img.shields.io/badge/Version-1.0.0-blue?style=flat-square" alt="Version"></a>
  <a href="#"><img src="https://img.shields.io/badge/Python-3.10%2B-3776AB?style=flat-square&logo=python&logoColor=white" alt="Python"></a>
  <a href="#"><img src="https://img.shields.io/badge/Qt-PySide6-41CD52?style=flat-square&logo=qt&logoColor=white" alt="PySide6"></a>
  <a href="#"><img src="https://img.shields.io/badge/Platform-Linux-FCC624?style=flat-square&logo=linux&logoColor=black" alt="Linux"></a>
</p>

<p align="center">
  <a href="https://amper-linux-control-panel.netlify.app/">Website</a> ·
  <a href="https://snapcraft.io/amper">Snap Store</a> ·
  <a href="https://github.com/HaSh3003/Amper---Linux-Control-Panel">GitHub</a>
</p>

---

## Overview

**Amper** is a lightweight PySide6 desktop app that helps you manage a local Linux development stack from one place — similar to XAMPP or Laragon on Windows, but built natively for Linux with `systemd`, `polkit`, and your system package manager.

| | |
|---|---|
| **Start / Stop services** | Apache, Nginx, MySQL, MariaDB, PostgreSQL, Redis, MongoDB, PHP, phpMyAdmin |
| **Install / Remove** | Uses apt, dnf, yum, pacman, or zypper automatically |
| **Monitor ports** | Live port table with conflict detection |
| **Open configs & logs** | One click via `xdg-open` |
| **System tray** | Control services without keeping the window open |

> Visit the [Amper website](https://amper-linux-control-panel.netlify.app/) for screenshots, features, and install options.

---

## Table of contents

- [Requirements](#requirements)
- [Quick start](#quick-start)
- [One-time permissions](#one-time-permissions)
- [Supported services](#supported-services)
- [Project structure](#project-structure)
- [How it works](#how-it-works)
- [Install options](#install-options)
  - [From source](#from-source)
  - [Snap](#snap)
- [Build Snap package](#build-snap-package)
- [Contributing](#contributing)
- [License](#license)
- [Author](#author)

---

## Requirements

| Requirement | Why |
|---|---|
| **Python 3.10+** | Runtime |
| **systemd** | Service state and start/stop |
| **polkit (`pkexec`)** | Privileged actions when sudo is not configured |
| **libxcb-cursor0** | Required by PySide6 6.5+ on X11 |

```bash
# Ubuntu / Debian
sudo apt install libxcb-cursor0

# Fedora
sudo dnf install libxcb-cursor

# Arch
sudo pacman -S libxcb-cursor
```

---

## Quick start

```bash
git clone https://github.com/HaSh3003/Amper---Linux-Control-Panel.git
cd Amper---Linux-Control-Panel
python3 -m venv env
source env/bin/activate
pip install -r requirements.txt
python main.py
```

---

## One-time permissions

Without setup, every Start/Stop/Install action opens a polkit password dialog. Run once:

**In the app:** About → **Grant Permissions (once)**

**Or manually:**

```bash
pkexec bash setup_permissions.sh
newgrp amper
```

This creates the `amper` group and `/etc/sudoers.d/amper` so `systemctl` and package managers work with `sudo -n` (no password).

---

## Supported services

| Module | Detection |
|---|---|
| Apache | `apache2` / `httpd` systemd unit |
| Nginx | `nginx` unit |
| MySQL | `mysql` / `mysqld` unit |
| MariaDB | `mariadb` unit |
| PostgreSQL | `postgresql` unit |
| Redis | `redis` / `redis-server` unit |
| MongoDB | `mongod` / `mongodb` unit |
| PHP | Filesystem (`php` binary) |
| phpMyAdmin | Filesystem install path |

Services not present on your system appear as **Not installed** with an **Install** button.

---

## Project structure

```
Amper/
├── main.py                 # Entry point
├── ui_main.py              # All UI (window, tabs, tray, tables)
├── service_manager.py      # Service catalog + systemd discovery
├── port_scanner.py         # Port scan + conflict detection (psutil)
├── package_manager.py      # apt / dnf / yum / pacman / zypper commands
├── privileged.py           # sudo / pkexec wrapper
├── service_assets.py       # Config, log, and admin paths per service
├── apache_welcome.py       # Auto-deploy welcome page to Apache
├── platform_check.py       # libxcb-cursor pre-flight check
├── setup_permissions.sh    # One-time sudoers setup (root)
├── requirements.txt        # PySide6, psutil
├── Amper.desktop           # Desktop shortcut (local dev)
│
├── assets/
│   ├── icons/              # App icon + social SVGs
│   └── welcome/            # Apache welcome HTML
│
├── styles/
│   └── dark.qss            # Dark theme (Qt Style Sheet)
│
└── snap/                   # Snap Store packaging
    ├── snapcraft.yaml
    ├── gui/                # Desktop file + icon for snap
    └── local/              # build.sh, publish.sh, amper-launch
```

### Build artifacts (safe to delete)

These folders are **generated** by Snapcraft — not source code:

| Folder | Created by |
|---|---|
| `parts/` | Snapcraft — per-part build |
| `stage/` | Snapcraft — staged files |
| `prime/` | Snapcraft — final snap contents |
| `overlay/` | Snapcraft |
| `*.snap` | Output of `snapcraft pack` |

Clean snap build: `sudo snapcraft clean`

---

## How it works

```
main.py
  └── ui_main.py (MainWindow)
        ├── ModulesDashboard  → service_manager + package_manager
        ├── PortMonitorPanel  → port_scanner
        ├── AboutPanel
        ├── ActivityLogPanel
        └── SystemTrayManager

User clicks Start/Stop/Install
  └── privileged.py
        ├── sudo -n  (if permissions configured)
        └── pkexec     (fallback)
              └── systemctl / apt / dnf / ...
```

---

## Install options

### From source

Best for development and contributors.

```bash
python3 -m venv env && source env/bin/activate
pip install -r requirements.txt
python main.py
```

### Snap

```bash
sudo snap install amper --classic
amper
```

Classic confinement is required for host `systemctl` and package manager access.

---

## Build Snap package

```bash
sudo snapcraft pack --destructive-mode
# or: bash snap/local/build.sh

bash snap/local/publish.sh   # upload to Snap Store (after snapcraft login)
```

---

## Contributing

Contributions are welcome — bug reports, ideas, and pull requests.

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test with `python main.py`
5. Open a pull request

---

## License

This project is **open source** under the [MIT License](LICENSE).

Copyright © 2026 Hesham Yasser

---

## Author

**Hesham Yasser** — Software Engineer

| | |
|---|---|
| Website | [amper-linux-control-panel.netlify.app](https://amper-linux-control-panel.netlify.app/) |
| LinkedIn | [hesham-yasser](https://www.linkedin.com/in/hesham-yasser-78673831b/) |
| X | [@HaSh_Perfecto](https://x.com/HaSh_Perfecto) |
| GitHub | [HaSh3003](https://github.com/HaSh3003) |
