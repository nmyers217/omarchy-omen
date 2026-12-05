#!/usr/bin/bash
set -euo pipefail
export PATH="/usr/sbin:/usr/bin:/sbin:/bin"
umask 077

EXPECTED_OMEN_CTL_SHA256="ed467e5a549ac49615977e05fea3e2c75c231ace7d3776445a66f6440886c39a"

if [ "$EUID" -ne 0 ]; then
  echo "Please run as root: sudo $0" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_USER="${1:-${SUDO_USER:-}}"

if [ -z "$TARGET_USER" ] || [ "$TARGET_USER" = "root" ] || ! id -u "$TARGET_USER" >/dev/null 2>&1 || [[ ! "$TARGET_USER" =~ ^[a-z_][a-z0-9_-]*\$?$ ]]; then
  echo "Invalid or missing non-root target user: ${TARGET_USER:-<empty>}" >&2
  echo "Usage: sudo $0 [username]" >&2
  exit 1
fi

TMP_BIN=""
TMP_SUDOERS=""
cleanup() {
  rm -f "${TMP_BIN:-}" "${TMP_SUDOERS:-}"
}
trap cleanup EXIT

# Stage omen-ctl inside root-owned /usr/local/bin, verify exact bytes, then atomically rename.
TMP_BIN="$(mktemp /usr/local/bin/.omen-ctl.XXXXXX)"
install -o root -g root -m 755 "$SCRIPT_DIR/omen-ctl" "$TMP_BIN"

ACTUAL_SHA256="$(sha256sum "$TMP_BIN" | awk '{print $1}')"
if [ "$ACTUAL_SHA256" != "$EXPECTED_OMEN_CTL_SHA256" ]; then
  echo "Checksum mismatch for omen-ctl:" >&2
  echo "  expected: $EXPECTED_OMEN_CTL_SHA256" >&2
  echo "  actual:   $ACTUAL_SHA256" >&2
  exit 1
fi

# Stage sudoers rule inside root-owned /etc/sudoers.d (dotfiles ignored by sudo),
# pinned to the exact 4 subcommands and the verified SHA-256 digest of omen-ctl.
TMP_SUDOERS="$(mktemp /etc/sudoers.d/.omen-ctl.XXXXXX)"
chown root:root "$TMP_SUDOERS"
chmod 440 "$TMP_SUDOERS"

printf '%s ALL=(root) NOPASSWD: sha256:%s /usr/local/bin/omen-ctl fan-auto, sha256:%s /usr/local/bin/omen-ctl fan-max, sha256:%s /usr/local/bin/omen-ctl powerd-on, sha256:%s /usr/local/bin/omen-ctl powerd-off\n' \
  "$TARGET_USER" \
  "$EXPECTED_OMEN_CTL_SHA256" \
  "$EXPECTED_OMEN_CTL_SHA256" \
  "$EXPECTED_OMEN_CTL_SHA256" \
  "$EXPECTED_OMEN_CTL_SHA256" > "$TMP_SUDOERS"

visudo -cf "$TMP_SUDOERS"

mv -f "$TMP_BIN" /usr/local/bin/omen-ctl
TMP_BIN=""
mv -f "$TMP_SUDOERS" /etc/sudoers.d/omen-ctl
TMP_SUDOERS=""

echo "Installed /usr/local/bin/omen-ctl (sha256:$EXPECTED_OMEN_CTL_SHA256)"
echo "Installed /etc/sudoers.d/omen-ctl for $TARGET_USER (restricted to fan-auto, fan-max, powerd-on, powerd-off)."
