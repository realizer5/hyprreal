#!/usr/bin/env bash
set -euo pipefail

# Resolve repo paths even when this script is run directly (not via install.sh).
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd)"
CONFIGS_DIR="${CONFIGS_DIR:-$REPO_DIR/configs}"
SCRIPTS_DIR="${SCRIPTS_DIR:-$REPO_DIR/scripts}"

# ---------- ui ----------
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  C_RESET=$'\033[0m' C_BOLD=$'\033[1m' C_DIM=$'\033[2m'
  C_PINK=$'\033[38;5;205m' C_TEAL=$'\033[38;5;37m' C_GREEN=$'\033[38;5;114m'
  C_YELLOW=$'\033[38;5;221m' C_RED=$'\033[38;5;203m'
else
  C_RESET='' C_BOLD='' C_DIM='' C_PINK='' C_TEAL='' C_GREEN='' C_YELLOW='' C_RED=''
fi

info()  { printf '\n%s==>%s %s%s%s\n' "$C_TEAL" "$C_RESET" "$C_BOLD" "$*" "$C_RESET"; }
ok()    { printf '%s[ok]%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
warn()  { printf '%s[warn]%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2; }
err()   { printf '%s[error]%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; }
die()   { err "$*"; exit 1; }

confirm() {
  # confirm "Question" "y|n" (default)
  local prompt="$1" default="${2:-y}" reply hint
  if [[ "$default" == "y" ]]; then hint="[Y/n]"; else hint="[y/N]"; fi
  if [[ "${YES:-0}" == "1" ]]; then
    [[ "$default" == "y" ]] && return 0 || return 1
  fi
  while true; do
    read -r -p "$(printf '%s?%s %s %s ' "$C_PINK" "$C_RESET" "$prompt" "$hint")" reply || true
    reply="${reply:-$default}"
    case "${reply,,}" in
      y|yes) return 0 ;;
      n|no)  return 1 ;;
      *) echo "  please answer y or n" ;;
    esac
  done
}

choose() {
  # choose "Prompt" default opt1 opt2 ...
  local prompt="$1" default="$2"; shift 2
  local opts=("$@") reply
  if [[ "${YES:-0}" == "1" ]]; then
    echo "$default"
    return 0
  fi
  printf '\n%s?%s %s\n' "$C_PINK" "$C_RESET" "$prompt" >&2
  local i=1
  for o in "${opts[@]}"; do
    local mark=" "
    [[ "$o" == "$default" ]] && mark="*"
    printf '  %s%s)%s %s %s\n' "$C_BOLD" "$i" "$C_RESET" "$o" \
      "$([[ "$mark" == "*" ]] && printf '%s(default)%s' "$C_DIM" "$C_RESET")" >&2
    ((i++))
  done
  while true; do
    read -r -p "$(printf '  choose [1-%s, default=%s]: ' "${#opts[@]}" "$default")" reply || true
    reply="${reply:-$default}"
    # allow number or name
    if [[ "$reply" =~ ^[0-9]+$ ]] && (( reply >= 1 && reply <= ${#opts[@]} )); then
      echo "${opts[$((reply-1))]}"
      return 0
    fi
    for o in "${opts[@]}"; do
      if [[ "${reply,,}" == "${o,,}" ]]; then
        echo "$o"
        return 0
      fi
    done
    echo "  invalid choice" >&2
  done
}

banner() {
  printf '%s%s' "$C_PINK" "$C_BOLD"
  cat <<'ART'
   __                                        __
  / /_  __  ______  ______________  ____ _   / /
 / __ \/ / / / __ \/ ___/ ___/ _ \/ __ `/  / /
/ / / / /_/ / /_/ / /  / /  /  __/ /_/ /  / /
/_/ /_/\__, / .___/_/  /_/   \___/\__,_/  /_/
      /____/_/
ART
  printf '%s\n' "$C_RESET"
  printf '%sHyprland + Quickshell dots%s  %s(Solarized Pink Pulsar)%s\n' \
    "$C_BOLD" "$C_RESET" "$C_DIM" "$C_RESET"
}

# ---------- helpers ----------
arch_check() {
  [[ -e /etc/arch-release ]] || die "This installer is for Arch Linux."
}

pacman_check() {
  if [[ -f /var/lib/pacman/db.lck ]]; then
    die "pacman is locked (/var/lib/pacman/db.lck). If no package manager is running, remove it."
  fi
}

need_cmd() { command -v "$1" >/dev/null 2>&1; }

read_pkg_list() {
  # reads a package list file into the global PKGS array (skips comments/blank)
  local list="$1"
  PKGS=()
  [[ -f "$list" ]] || return 0
  local line
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%%#*}"
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [[ -n "$line" ]] && PKGS+=("$line")
  done < "$list"
}

install_pkg_list() {
  local list="$1" label="$2"
  read_pkg_list "$list"
  if ((${#PKGS[@]} == 0)); then
    warn "No packages in $list; skipping."
    return 0
  fi

  info "Installing $label (${#PKGS[@]} packages)"
  printf '%s%s%s\n' "$C_DIM" "  ${PKGS[*]}" "$C_RESET"

  # Split into repo vs AUR (best-effort).
  local -a repo_pkgs=() aur_pkgs=()
  local pkg
  for pkg in "${PKGS[@]}"; do
    if pacman -Si "$pkg" &>/dev/null; then
      repo_pkgs+=("$pkg")
    elif pacman -Si "${pkg%-bin}" &>/dev/null; then
      repo_pkgs+=("${pkg%-bin}")
    else
      aur_pkgs+=("$pkg")
    fi
  done

  if ((${#repo_pkgs[@]} > 0)); then
    info "pacman: installing repo packages"
    sudo pacman -S --needed --noconfirm "${repo_pkgs[@]}"
  fi

  if ((${#aur_pkgs[@]} > 0)); then
    if [[ -n "${AUR_HELPER:-}" ]] && need_cmd "$AUR_HELPER"; then
      info "$AUR_HELPER: installing AUR packages"
      "$AUR_HELPER" -S --needed --noconfirm "${aur_pkgs[@]}"
    elif need_cmd yay; then
      info "yay: installing AUR packages"
      yay -S --needed --noconfirm "${aur_pkgs[@]}"
    elif need_cmd paru; then
      info "paru: installing AUR packages"
      paru -S --needed --noconfirm "${aur_pkgs[@]}"
    else
      warn "No AUR helper found. Skipping AUR packages:"
      printf '  %s\n' "${aur_pkgs[@]}" >&2
      warn "Install yay/paru, then re-run, or install them manually."
    fi
  fi
  ok "$label done"
}

ensure_aur_helper() {
  # sets AUR_HELPER to yay/paru/none
  if need_cmd yay; then AUR_HELPER="yay"; return 0; fi
  if need_cmd paru; then AUR_HELPER="paru"; return 0; fi

  local choice
  choice="$(choose "No AUR helper found. Install one? (needed for AUR apps like zen/helium/vesktop-bin)" \
    "yay" "yay" "paru" "skip")"
  case "$choice" in
    yay)
      install_yay
      AUR_HELPER="yay"
      ;;
    paru)
      install_paru
      AUR_HELPER="paru"
      ;;
    skip)
      AUR_HELPER="none"
      warn "Skipping AUR helper. AUR packages will be skipped."
      ;;
  esac
}

install_yay() {
  info "Installing yay (AUR helper)"
  sudo pacman -S --needed --noconfirm git base-devel
  local tmp
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN
  git clone --depth=1 https://aur.archlinux.org/yay.git "$tmp/yay"
  (cd "$tmp/yay" && makepkg -si --noconfirm)
  rm -rf "$tmp"
  trap - RETURN
  ok "yay installed"
}

install_paru() {
  info "Installing paru (AUR helper)"
  sudo pacman -S --needed --noconfirm git base-devel
  local tmp
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN
  git clone --depth=1 https://aur.archlinux.org/paru.git "$tmp/paru"
  (cd "$tmp/paru" && makepkg -si --noconfirm)
  rm -rf "$tmp"
  trap - RETURN
  ok "paru installed"
}

sync_configs() {
  info "Installing config files to ~/.config"
  mkdir -p "$HOME/.config" "$HOME/.local/bin" "$HOME/.local/state/pulsar_shell"

  # Back up existing quickshell/hypr config if present (small, safe)
  local ts
  ts="$(date +%Y%m%d-%H%M%S)"
  if [[ -d "$HOME/.config/quickshell" ]]; then
    local bak="$HOME/.config/quickshell.bak.$ts"
    cp -r "$HOME/.config/quickshell" "$bak"
    ok "Backed up existing quickshell config to $bak"
  fi

  # Copy repo configs into ~/.config
  cp -r "$CONFIGS_DIR"/. "$HOME/.config/"

  # Make helper scripts executable
  chmod +x "$HOME/.config/quickshell/scripts/bt-action.sh" 2>/dev/null || true

  ok "Configs synced to ~/.config"
}

install_vm_stack() {
  info "Installing QEMU/KVM + virt-manager stack"
  read_pkg_list "$SCRIPTS_DIR/vm.lst"
  if ((${#PKGS[@]} == 0)); then
    warn "scripts/vm.lst is empty/missing; skipping VM stack."
    return 0
  fi
  sudo pacman -S --needed --noconfirm "${PKGS[@]}"

  info "Enabling libvirtd"
  sudo systemctl enable --now libvirtd.service || warn "Could not enable libvirtd (you can do it manually)."

  # Add user to libvirt/kvm groups
  local user
  user="${SUDO_USER:-$USER}"
  if id "$user" &>/dev/null; then
    sudo usermod -aG libvirt,kvm "$user" || true
    ok "Added $user to libvirt,kvm groups (log out/in to take effect)"
  fi

  # Use nftables-friendly network backend note (we already ship nftables config)
  ok "VM stack installed"
  warn "If you use the default libvirt NAT network, run: sudo virsh net-autostart default && sudo virsh net-start default"
}

install_nftables() {
  info "Installing nftables config"
  local src="$CONFIGS_DIR/system/nftables.conf"
  [[ -f "$src" ]] || { warn "No nftables.conf found in repo; skipping."; return 0; }

  if [[ -f /etc/nftables.conf ]]; then
    local bak="/etc/nftables.conf.bak.$(date +%Y%m%d-%H%M%S)"
    sudo cp /etc/nftables.conf "$bak"
    ok "Backed up /etc/nftables.conf to $bak"
  fi
  sudo install -m 644 "$src" /etc/nftables.conf
  sudo systemctl enable --now nftables.service || warn "Could not enable nftables (check config manually)."
  ok "nftables config installed and service enabled"
}

print_summary() {
  printf '\n%s%sDone.%s\n' "$C_GREEN" "$C_BOLD" "$C_RESET"
  cat <<'SUM'

What got set up (depending on choices):
  - Packages from scripts/package.lst (repo + AUR via yay/paru)
  - Configs copied to ~/.config (Hyprland, Quickshell, foot, fastfetch, pipewire, gtk, ...)
  - Optional: QEMU/KVM + virt-manager + libvirt
  - Optional: nftables firewall config (/etc/nftables.conf)

Next steps:
  1. Log out and back in (or reboot) so group changes/session apply.
  2. Start Hyprland (config: ~/.config/hypr/hyprland.lua).
  3. Keybinds: Super+R launcher, Super+Alt+B toggle bar, Super+Ctrl+H/J/K/L resize.
  4. Bluetooth: use the bar BT flyout (click Connect / Pair & connect).

Notes:
  - This script does NOT auto-install a bootloader/kernel/firmware or GPU drivers.
  - Review scripts/package.lst before running on a new machine.
SUM
}

# ---------- main ----------
main() {
  banner
  arch_check
  pacman_check

  local do_packages do_configs do_vm do_nft
  do_packages="y"; do_configs="y"; do_vm="n"; do_nft="n"

  if [[ "${YES:-0}" != "1" ]]; then
    echo
    echo "This will install packages and copy configs into ~/.config."
    echo "It will ask before each major step."
    echo
  fi

  if confirm "Install packages from scripts/package.lst (recommended)?" "y"; then
    do_packages="y"
    # make sure we have an AUR helper if AUR pkgs exist
    ensure_aur_helper
  else
    do_packages="n"
  fi

  if confirm "Copy repo configs into ~/.config (backs up existing quickshell)?" "y"; then
    do_configs="y"
  else
    do_configs="n"
  fi

  if confirm "Install QEMU/KVM + virt-manager virtual machine stack? (optional)" "n"; then
    do_vm="y"
  else
    do_vm="n"
  fi

  if confirm "Install the repo nftables firewall config to /etc/nftables.conf? (optional)" "n"; then
    do_nft="y"
  else
    do_nft="n"
  fi

  # Execute
  if [[ "$do_packages" == "y" ]]; then
    install_pkg_list "$SCRIPTS_DIR/package.lst" "base desktop packages"
  else
    warn "Skipped package install."
  fi

  if [[ "$do_vm" == "y" ]]; then
    install_vm_stack
  else
    warn "Skipped VM stack."
  fi

  if [[ "$do_nft" == "y" ]]; then
    install_nftables
  else
    warn "Skipped nftables config."
  fi

  if [[ "$do_configs" == "y" ]]; then
    sync_configs
  else
    warn "Skipped config sync."
  fi

  print_summary
}

# Allow: ./scripts/startup.sh --yes  (non-interactive, defaults; does NOT install VM/nftables)
YES=0
for arg in "${@:-}"; do
  case "$arg" in
    --yes|-y) YES=1 ;;
    --help|-h)
      echo "Usage: ./scripts/startup.sh [--yes]"
      echo "  --yes  non-interactive; installs packages + configs (no VM, no nftables)"
      exit 0
      ;;
  esac
done

main "$@"
