#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_USER="${SUDO_USER:-$USER}"

echo "Installing /usr/local/bin/omen-ctl and passwordless sudoers rule for $TARGET_USER..."
sudo install -o root -g root -m 755 "$SCRIPT_DIR/omen-ctl" /usr/local/bin/omen-ctl
printf '%s ALL=(root) NOPASSWD: /usr/local/bin/omen-ctl\n' "$TARGET_USER" | sudo tee /etc/sudoers.d/omen-ctl >/dev/null
sudo chmod 440 /etc/sudoers.d/omen-ctl
sudo visudo -cf /etc/sudoers.d/omen-ctl
echo "Done! Fan mode and Dynamic Boost toggles in OMEN Control are now passwordless."
