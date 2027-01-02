#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
ARCHIVE="$REPO_DIR/themes/Sekiro.tar.gz"
THEME_DIR="/usr/share/grub/themes/Sekiro"
GRUB_DEFAULT="/etc/default/grub"

die() {
  printf 'error: %s\n' "$*" >&2
  exit 1
}

if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
  echo "Usage: $0"
  echo "Install the Sekiro GRUB theme to /usr/share/grub/themes, back up GRUB settings, and regenerate grub.cfg."
  exit 0
fi

[[ -f "$ARCHIVE" ]] || die "Missing $ARCHIVE"
command -v sudo >/dev/null 2>&1 || die "sudo is required"
command -v tar >/dev/null 2>&1 || die "tar is required"
command -v grub-mkconfig >/dev/null 2>&1 || die "grub-mkconfig is not installed"
[[ -d /boot/grub ]] || die "/boot/grub does not exist; install/configure GRUB first"
[[ -f "$GRUB_DEFAULT" ]] || die "Missing $GRUB_DEFAULT"

sudo -v

# Refuse unsafe archive paths before extracting anything.
while IFS= read -r entry; do
  [[ "$entry" != /* && "$entry" != *"/../"* && "$entry" != ../* && "$entry" != *"/.." ]] ||
    die "Unsafe path in Sekiro archive: $entry"
done < <(tar -tzf "$ARCHIVE")

tar -tzf "$ARCHIVE" | grep -qx 'Sekiro/theme.txt' ||
  die "Sekiro archive does not contain Sekiro/theme.txt"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
tar -xzf "$ARCHIVE" -C "$tmp" --strip-components=1
[[ -f "$tmp/theme.txt" ]] || die "Extracted Sekiro theme.txt is missing"

stamp="$(date +%Y%m%d-%H%M%S)"
if sudo test -d "$THEME_DIR"; then
  sudo cp -a "$THEME_DIR" "${THEME_DIR}.bak.$stamp"
  printf 'Backed up existing theme to %s.bak.%s\n' "$THEME_DIR" "$stamp"
fi
sudo cp -a "$GRUB_DEFAULT" "${GRUB_DEFAULT}.bak.$stamp"

sudo install -d -m 755 "$THEME_DIR"
sudo cp -a "$tmp"/. "$THEME_DIR"/

grub_tmp="$tmp/grub.default"
awk '
  BEGIN { replaced = 0 }
  /^GRUB_THEME=/ {
    print "GRUB_THEME=\"/usr/share/grub/themes/Sekiro/theme.txt\""
    replaced = 1
    next
  }
  { print }
  END {
    if (!replaced) print "GRUB_THEME=\"/usr/share/grub/themes/Sekiro/theme.txt\""
  }
' "$GRUB_DEFAULT" > "$grub_tmp"
sudo install -m 644 "$grub_tmp" "$GRUB_DEFAULT"

sudo grub-mkconfig -o /boot/grub/grub.cfg
printf 'Sekiro GRUB theme installed to %s and GRUB configuration regenerated.\n' "$THEME_DIR"
