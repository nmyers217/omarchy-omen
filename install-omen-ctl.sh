#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_USER="${SUDO_USER:-$(id -un)}"

if ! id -u "$TARGET_USER" >/dev/null 2>&1 || [[ ! "$TARGET_USER" =~ ^[a-z_][a-z0-9_-]*\$?$ ]]; then
  echo "Invalid target user: $TARGET_USER" >&2
  exit 1
fi

TMP_SUDOERS="$(mktemp)"
trap 'rm -f "$TMP_SUDOERS"' EXIT

printf '%s ALL=(root) NOPASSWD: /usr/local/bin/omen-ctl\n' "$TARGET_USER" > "$TMP_SUDOERS"
chmod 440 "$TMP_SUDOERS"

echo "Installing /usr/local/bin/omen-ctl and passwordless sudoers rule for $TARGET_USER..."
sudo visudo -cf "$TMP_SUDOERS"
sudo install -o root -g root -m 755 "$SCRIPT_DIR/omen-ctl" /usr/local/bin/omen-ctl
sudo install -o root -g root -m 440 "$TMP_SUDOERS" /etc/sudoers.d/omen-ctl
echo "Done! Fan mode and Dynamic Boost toggles in OMEN Control are now passwordless."
