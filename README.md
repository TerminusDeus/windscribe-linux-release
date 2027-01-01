<h1 align="center">
  <img align="top" width="44" src="https://raw.githubusercontent.com/TerminusDeus/windscribe-linux-release/refs/heads/main/assets/logo44.png">
  <span>Windscribe AnyLinux AppImage</span>
</h1>


<p align="center">
  <a href="https://github.com/TerminusDeus/windscribe-linux-release/releases" target="_blank"><img alt="release" src="https://img.shields.io/github/release/TerminusDeus/windscribe-linux-release?include_prereleases&label=release&labelColor=%231e1e2e&color=%2300D4AA"></a>
  <span> </span>
  <a href="https://github.com/TerminusDeus/windscribe-linux-release/actions/workflows/release.yml" target="_blank"><img alt="build" src="https://img.shields.io/github/actions/workflow/status/TerminusDeus/windscribe-linux-release/release.yml?branch=main&labelColor=%231e1e2e&color=%2300D4AA"></a>
  <span> </span>
  <a href="https://pkgforge-dev.github.io/Anylinux-AppImages/" target="_blank"><img alt="AnyLinux" src="https://img.shields.io/badge/AnyLinux-compatible-green?logo=linux&logoColor=white"></a>
</p>

## Overview

GitHub Action to fetch the latest **Windscribe Desktop** release from [`Windscribe/Desktop-App`](https://github.com/Windscribe/Desktop-App) (pre-releases included), extract the full payload from the official Linux `x86_64` `.deb` package, and package it as an **AnyLinux AppImage** with [`quick-sharun`](https://github.com/pkgforge-dev/Anylinux-AppImages) and `uruntime`.

## Why?

Windscribe Desktop on Linux:
- ❌ Ships as a `.deb`/`.rpm`/`.pkg.tar.zst` package instead of a portable AppImage
- ❌ Does not provide a fixed, predictable AppImage download URL
- ✅ Publishes signed releases (including pre-releases) with a Linux `x86_64` `.deb` asset on `api.github.com`
- ✅ Has a well-documented payload layout with a privileged helper service

This action solves that by:
- Detecting the latest version from `api.github.com/repos/Windscribe/Desktop-App/releases` (the list endpoint, so pre-releases like `2.26.8` beta are included)
- Checking `gh release view "v<VERSION>"` and `gh release view "<VERSION>"` first so an existing release is never downloaded or rebuilt
- Extracting the full payload from the `.deb` package (client, helper daemon, VPN protocol helpers, libraries, and scripts)
- Bundling the `Windscribe` UI and the privileged `helper` daemon with `quick-sharun` (`DEPLOY_OPENGL=1`)
- Bundling the `windscribe-helper.service` unit, the service helper script, and an AppRun hook so the first UI launch can install and enable the system service automatically
- Generating SHA256 checksums and publishing the AppImage and checksum in a GitHub release

## Available Downloads

Each release includes:
- **x86_64 AnyLinux AppImage**: `Windscribe-<VERSION>-x86_64.AppImage`
- **AppImage SHA256 checksum**: `Windscribe-<VERSION>-x86_64.AppImage.sha256`

> Only Linux `x86_64` is supported. ARM64 and 32-bit builds are not published.

Verify a download with:

```bash
sha256sum -c Windscribe-<VERSION>-x86_64.AppImage.sha256
```

## Install and Update

The AppImage can be installed and kept up to date with several tools. Because this
repository publishes **pre-releases** (for example `2.26.8` beta), note which tools follow
pre-releases and which follow only stable releases.

### Pre-releases with `eget` and Gear Lever

[`eget`](https://github.com/inherelab/eget) downloads the newest release **including
pre-releases** (`--prerelease`), and [Gear Lever](https://github.com/mijorus/gearlever) can track
this repository as a GitHub update source with pre-releases allowed — including one-click
desktop/system integration.

#### With `eget`

```bash
# Install eget (inherelab fork)
curl -fsSL https://raw.githubusercontent.com/inherelab/eget/master/.github/install.sh | sh

# Install the newest release, pre-releases included, and record it as a
# managed package named windscribe.appimage
eget install --asset "AppImage" --name windscribe.appimage --add --prerelease \
  TerminusDeus/windscribe-linux-release

# Later, update it (eget re-resolves the newest pre-release)
eget update windscribe.appimage
```

> `--asset "AppImage"` selects the AppImage asset, `--name windscribe.appimage`
> installs it under that name, `--add` records it as a managed package, and
> `--prerelease` makes `eget` consider pre-releases. `eget update windscribe.appimage`
> then re-resolves the newest release (including pre-releases) whenever you run it.

#### With Gear Lever (GUI + system integration)

Add the AppImage in [Gear Lever](https://github.com/mijorus/gearlever) and point it at this
repository as the update source. In the GitHub update settings use:

```text
Repo:                TerminusDeus/windscribe-linux-release
Release file name:   Windscribe-*-x86_64.AppImage
Allow pre-releases:  ON
```

With **Allow pre-releases** enabled, Gear Lever resolves the newest GitHub release (including
pre-releases) and offers updates automatically. Integrating the AppImage adds it to your
application menu and keeps it organized; Gear Lever replaces old versions with the latest
release on update.

You can also set the update source from the command line (Gear Lever 4.2+):

```bash
alias gearlever='flatpak run it.mijorus.gearlever'

gearlever --set-update-source ./Windscribe-*-x86_64.AppImage \
  --manager GithubUpdater \
  repo=TerminusDeus/windscribe-linux-release \
  repo_filename='Windscribe-*-x86_64.AppImage' \
  allow_prereleases=1
```

### Stable releases with `bin`

[`bin`](https://github.com/marcosnils/bin) installs and updates the AppImage as a managed
binary. By default `bin` follows the **latest stable (non-prerelease)** release:

```bash
# Install bin
curl -fsSL https://marcosnils.github.io/bin/install.sh | sh

# Install Windscribe (bin stores it as ~/.local/bin/windscribe.appimage)
bin install -a https://github.com/TerminusDeus/windscribe-linux-release

# Update Windscribe
bin update windscribe.appimage
```

To install a specific **pre-release**, pass its release-page URL instead of the repo:

```bash
bin install -a https://github.com/TerminusDeus/windscribe-linux-release/releases/tag/v2.26.8
```

### Manual install

Download the latest AppImage from the [releases page](https://github.com/TerminusDeus/windscribe-linux-release/releases/latest), verify its checksum, make it executable, and run it:

```bash
chmod +x Windscribe-<VERSION>-x86_64.AppImage
./Windscribe-<VERSION>-x86_64.AppImage
```

## Windscribe Helper Service Notes

- The AppImage launches the **UI** (`Windscribe`) in your user session. The privileged VPN component is `helper`, which is also bundled inside the AppImage together with the protocol helpers it needs (`windscribeopenvpn`, `windscribewstunnel`, `windscribectrld`, `windscribeamneziawg`, `libwsnet.so`, `libcrypto.so.4`, `libssl.so.4`).
- `helper` requires **root**: it manages VPN interfaces, nftables firewall rules, and DNS configuration. The UI connects to its local IPC socket (`/var/run/windscribe/helper.sock`) as your normal user.
- On the first UI launch, the AppImage installs and enables `windscribe-helper.service` (using `pkexec`, `lxqt-sudo`, or `run0` for authorization) and then launches the UI. The service runs `/opt/windscribe/helper`.
- The AppImage-managed installation owns:
  - `/opt/windscribe/` — `helper` plus all protocol helpers, libraries, and scripts
  - `/usr/lib/systemd/system/windscribe-helper.service`
  - `/var/lib/windscribe/.windscribe-appimage-version` — version marker for safe upgrades

  User configuration lives under `~/.config/Windscribe/` and `~/.local/share/Windscribe/` and is not overwritten or removed by the AppImage.
- If an existing Windscribe service from a `.deb`/`.rpm`/AUR package (or a custom `/etc/systemd/system/windscribe-helper.service`) is present, the AppImage refuses to install a second managed copy. Remove the distribution package first if you want the AppImage to manage the service.
- When the AppImage version changes, the next launch prompts for authorization again and synchronizes the bundled service files. A newer service already installed by Windscribe itself is not downgraded by an older AppImage.
- Service management is also available explicitly:

  ```bash
  ./Windscribe-<VERSION>-x86_64.AppImage --install-service
  ./Windscribe-<VERSION>-x86_64.AppImage --service-status
  ./Windscribe-<VERSION>-x86_64.AppImage --uninstall-service
  ./Windscribe-<VERSION>-x86_64.AppImage --purge
  ```

  `--uninstall-service` removes the AppImage-managed binaries, unit file, and marker while keeping service data in `/var/lib/windscribe`.

  `--purge` removes the AppImage-managed service and all files the AppImage created: `/opt/windscribe`, `/var/lib/windscribe`, the systemd unit, the AppImage cache under `~/.cache/AppImage-Cache/Windscribe`, and the generated desktop entry and icon under `~/.local/share`. Your Windscribe configuration and account data (e.g. `~/.config/Windscribe`, `~/.local/share/Windscribe` created by the native/distro package) are never touched. It does not delete the AppImage file itself. It can be run instead of or after `--uninstall-service`.

  If your AppImage is saved as `windscribe.appimage`, run the purge command from the directory containing it as your normal user:

  ```bash
  ./windscribe.appimage --purge
  ```

  You can also use its full path, for example `/path/to/windscribe.appimage --purge`. The AppImage first prints a warning listing the existing files that will be permanently deleted, then asks `Purge these Windscribe leftovers? [y/N]`. Nothing is removed unless you answer `y` or `yes`. After confirmation it prompts for authorization (`pkexec`, `lxqt-sudo`, or `run0`) to remove the system files, then removes the AppImage-created user files. Make sure you are using the latest release, which includes the `--purge` option.
- To skip automatic service integration (for example in a container or CI), set `WINDSCRIBE_APPIMAGE_SKIP_INTEGRATION=1`.
- To run the bundled service manually with sufficient privileges (for debugging):

  ```bash
  sudo /opt/windscribe/helper
  ```

## Linux Runtime Notes

- The AppImage is built with [`quick-sharun`](https://github.com/pkgforge-dev/Anylinux-AppImages) and uses the zero-dependency **`uruntime`** runtime.
- Required libraries (including OpenGL/Mesa and the dependencies of both `Windscribe` and `helper`) are bundled in the AppImage, so you do not need to install Windscribe's dependencies on your distribution.
- The Windscribe binary has statically-linked Qt 6.12.1 with XCB and Wayland support built-in, so no external Qt plugins are needed.
- `uruntime` supports both FUSE mounting and an extract-and-run fallback, so the AppImage works even in environments without FUSE.
- The AppImage is `x86_64` only; ARM64 and 32-bit builds are not supported.

## 📅 Release Status
- **⏳ Last Released On**: 2027-01-01 01:24:16 UTC
- **🔄 Last Run**: 2027-01-01 01:24:16 UTC
