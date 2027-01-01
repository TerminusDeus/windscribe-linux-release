#!/bin/sh

# Install, update, or remove the Windscribe system service using the files
# bundled in the AnyLinux AppImage. This script is executed as root (directly
# or through pkexec/lxqt-sudo/run0) from a temporary staging directory.
#
# The Windscribe helper (/opt/windscribe/helper) serves its local IPC socket
# to every local user, so no per-client authorization drop-in is needed.

set -eu
umask 022

marker=/var/lib/windscribe/.windscribe-appimage-version
unit_dir=/usr/lib/systemd/system
unit_file=$unit_dir/windscribe-helper.service
alt_unit_file=/etc/systemd/system/windscribe-helper.service
bin_dir=/opt/windscribe
data_dir=/var/lib/windscribe

# Files the service resolves relative to its own binary directory
# (applicationDirPath) or that the unit references directly. The helper
# has RUNPATH "/opt/windscribe/lib" and needs its libraries next to it
# because it runs outside the AppImage.
SERVICE_BINARIES="helper windscribeopenvpn windscribewstunnel windscribectrld windscribeamneziawg"
SERVICE_LIBS="libwsnet.so libcrypto.so.4 libssl.so.4"
SERVICE_SCRIPTS="cgroups-down cgroups-up gai-ipv4-priority update-network-manager update-resolv-conf update-systemd-resolved"

die() {
	printf 'Windscribe: %s\n' "$*" >&2
	exit 1
}

require_root() {
	[ "$(id -u)" = 0 ] || die "must be run as root"
}

has_foreign_service() {
	# Never overwrite an administrator or distribution package unit in /etc.
	[ -f "$alt_unit_file" ] && return 0
	# A unit in /usr/lib without our marker belongs to a distro package.
	[ -f "$unit_file" ] && [ ! -e "$marker" ] && return 0
	return 1
}

# Check if a foreign Windscribe installation exists (AUR, distro package, etc.)
# and print helpful instructions for the user.
check_foreign_installation() {
	if has_foreign_service; then
		cat >&2 <<EOF
Windscribe: A system-managed Windscribe installation was detected.

The AppImage cannot install its service alongside an existing distribution
or AUR package. Please choose one of the following options:

1. Remove the existing package and use the AppImage:
   - Arch Linux / AUR:  sudo pacman -Rns windscribe-git (or windscribe)
   - Debian/Ubuntu:     sudo apt remove windscribe
   - Fedora:            sudo dnf remove windscribe
   Then run this AppImage again to install the AppImage-managed service.

2. Keep the existing installation and skip AppImage integration:
   The AppImage GUI will use the existing /opt/windscribe/helper.

EOF
		return 0
	fi
	return 1
}

require_systemd() {
	command -v systemctl >/dev/null 2>&1 || die "systemctl is required to manage the Windscribe service"
	[ -d /run/systemd/system ] || die "systemd is not running on this system"
}

ensure_windscribe_user() {
	# Create the windscribe user and group if they do not exist.
	# The GUI binary is setgid windscribe to access the helper socket.
	if ! getent group windscribe >/dev/null 2>&1; then
		groupadd windscribe || die "failed to create windscribe group"
	fi
	if ! id -u windscribe >/dev/null 2>&1; then
		useradd -r -g windscribe -s /bin/false windscribe || die "failed to create windscribe user"
	fi
}

# Add the current user to the windscribe group so they can access the helper socket.
# The helper socket is 770 root:windscribe, so users need to be in the windscribe group.
ensure_user_in_group() {
	# Get the user who invoked the AppImage (SUDO_USER or current user).
	# Fall back through multiple sources since $USER may not be set in all environments.
	invoking_user="${SUDO_USER:-}"
	if [ -z "$invoking_user" ]; then
		invoking_user=$(logname 2>/dev/null || :)
	fi
	if [ -z "$invoking_user" ]; then
		invoking_user="${USER:-}"
	fi
	if [ -z "$invoking_user" ]; then
		# Last resort: try to get the user from the passwd database for the current UID.
		invoking_user=$(id -un 2>/dev/null || :)
	fi

	if [ -n "$invoking_user" ] && [ "$invoking_user" != "root" ]; then
		# Check if user is already in the windscribe group
		if ! id -nG "$invoking_user" 2>/dev/null | tr ' ' '\n' | grep -q '^windscribe$'; then
			echo "Adding user $invoking_user to the windscribe group..."
			usermod -aG windscribe "$invoking_user" || die "failed to add $invoking_user to windscribe group"
			echo "User $invoking_user added to windscribe group."
			echo "Please log out and log back in for the group change to take effect."
			echo "Or run: newgrp windscribe"
		else
			echo "User $invoking_user is already in the windscribe group."
		fi
	fi
}

cmd=${1:-}
src=${2:-}
version=${3:-}

case "$cmd" in
install)
	require_root
	[ -n "$src" ] && [ -d "$src" ] || die "missing payload staging directory"
	[ -n "$version" ] || die "missing version"

	case "$version" in
		*[!A-Za-z0-9._+-]*) die "invalid version: $version" ;;
	esac

	# Verify all required binaries are present.
	for f in $SERVICE_BINARIES; do
		[ -f "$src/$f" ] || die "missing bundled binary: $f"
	done

	# Verify all required libraries are present.
	for f in $SERVICE_LIBS; do
		[ -f "$src/lib/$f" ] || die "missing bundled library: lib/$f"
	done

	# Verify all required scripts are present.
	for f in $SERVICE_SCRIPTS; do
		[ -f "$src/scripts/$f" ] || die "missing bundled script: scripts/$f"
	done

	[ -f "$src/windscribe-helper.service" ] || die "missing bundled file: windscribe-helper.service"

	if has_foreign_service; then
		check_foreign_installation
		die "a Windscribe system service that was not installed by this AppImage already exists. Remove the distribution package or its unit before installing the AppImage-managed service."
	fi

	require_systemd

	# Stop any previous AppImage-managed service before replacing its files.
	systemctl stop windscribe-helper.service >/dev/null 2>&1 || :

	# Create windscribe user and group.
	ensure_windscribe_user

	# Add the invoking user to the windscribe group so they can access the helper socket.
	ensure_user_in_group

	# Install binaries to /opt/windscribe.
	install -d -m755 "$bin_dir"
	for f in $SERVICE_BINARIES; do
		install -m755 "$src/$f" "$bin_dir/$f"
	done

	# Install libraries to /opt/windscribe/lib.
	install -d -m755 "$bin_dir/lib"
	for f in $SERVICE_LIBS; do
		install -m644 "$src/lib/$f" "$bin_dir/lib/$f"
	done

	# Install scripts to /opt/windscribe/scripts.
	install -d -m755 "$bin_dir/scripts"
	for f in $SERVICE_SCRIPTS; do
		install -m755 "$src/scripts/$f" "$bin_dir/scripts/$f"
	done

	# Seed the service data directory without overwriting existing state.
	install -d -m755 "$data_dir"

	# Install systemd unit.
	install -d -m755 "$unit_dir"
	install -m644 "$src/windscribe-helper.service" "$unit_file"

	# Write version marker.
	printf '%s\n' "$version" > "$marker"
	chmod 644 "$marker"

	if ! systemctl daemon-reload; then
		rm -f "$marker" "$unit_file"
		die "failed to reload the systemd manager configuration"
	fi
	if ! systemctl enable windscribe-helper.service >/dev/null; then
		rm -f "$marker" "$unit_file"
		die "failed to enable windscribe-helper.service"
	fi

	if systemctl restart windscribe-helper.service >/dev/null 2>&1 || \
	   systemctl start windscribe-helper.service >/dev/null 2>&1; then
		echo "Windscribe ${version} system service installed and started."
	else
		echo "Windscribe ${version} system service installed, but it could not be started." >&2
		echo "Start it from the Windscribe client or inspect: systemctl status windscribe-helper.service" >&2
	fi
	;;

uninstall)
	if [ ! -f "$marker" ]; then
		echo "No AppImage-managed Windscribe system service installation was found."
		exit 0
	fi

	require_root
	require_systemd

	systemctl disable --now windscribe-helper.service >/dev/null 2>&1 || :
	rm -f "$unit_file"
	rm -rf -- "$bin_dir"
	rm -f "$marker"
	systemctl daemon-reload >/dev/null 2>&1 || :
	systemctl reset-failed windscribe-helper.service >/dev/null 2>&1 || :

	echo "Windscribe AppImage-managed system service removed."
	echo "Service data in $data_dir was kept."
	;;

purge)
	require_root

	# The hook already performed the foreign-service check. As root we have
	# full access to the marker, so re-check authoritatively:
	if [ -f "$alt_unit_file" ]; then
		die "a Windscribe service unit exists in /etc/systemd/system/ (admin-managed). Remove it manually before purging."
	fi
	if [ -f "$unit_file" ] && [ ! -e "$marker" ]; then
		die "a Windscribe system service that was not installed by this AppImage exists. Remove the distribution package or its unit before purging AppImage leftovers."
	fi

	if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
		systemctl disable --now windscribe-helper.service >/dev/null 2>&1 || :
	fi

	rm -f "$unit_file"
	rm -rf -- "$bin_dir" "$data_dir"

	if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
		systemctl daemon-reload >/dev/null 2>&1 || :
		systemctl reset-failed windscribe-helper.service >/dev/null 2>&1 || :
	fi

	echo "Removed all AppImage-managed Windscribe service files and data."
	;;

*)
	die "usage: $0 install <staging-dir> <version> | uninstall | purge"
	;;
esac
