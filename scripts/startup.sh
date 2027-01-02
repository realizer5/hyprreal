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
 _   _ _   _ ____  ____  _____    _    _
| | | | \ | |  _ \|  _ \| ____|  / \  | |_
| |_| |  \| | |_) | |_) |  _|   / _ \ | __|
|  _  | |\  |  __/|  _ <| |___ / ___ \| |_
|_| |_|_| \_|_|   |_| \_\_____/_/   \_\\__|
ART
  printf '%s\n' "$C_RESET"
  printf '%sHYPRREAL art — Hyprland + Quickshell%s  %s(HYPRREAL theme)%s\n' \
    "$C_BOLD" "$C_RESET" "$C_DIM" "$C_RESET"
}

# ---------- helpers ----------
arch_check() {
  [[ -e /etc/arch-release ]] || die "This installer is for Arch Linux."
}

system_check() {
  local root_fs
  root_fs="$(findmnt -no FSTYPE / 2>/dev/null || true)"
  info "System check"
  printf '  OS: Arch Linux\n'
  printf '  Root filesystem: %s\n' "${root_fs:-unknown}"
  if [[ "$root_fs" == "btrfs" ]]; then
    ok "Root filesystem is btrfs"
  else
    warn "Root filesystem is ${root_fs:-unknown}; this installer does not copy, format, or modify filesystems."
  fi
  need_cmd sudo || die "sudo is required."
  need_cmd findmnt || warn "findmnt is unavailable; filesystem check skipped."
  need_cmd systemctl || warn "systemctl is unavailable; service setup may be skipped."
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
  if [[ "${AUR_HELPER:-}" == "yay" || "${AUR_HELPER:-}" == "paru" ]]; then
    if need_cmd "$AUR_HELPER"; then return 0; fi
    "install_$AUR_HELPER"
    return 0
  fi
  if need_cmd yay; then AUR_HELPER="yay"; return 0; fi
  if need_cmd paru; then AUR_HELPER="paru"; return 0; fi

  local choice
  choice="$(choose "Install an AUR helper for optional packages?" \
    "skip" "yay" "paru" "skip")"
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
  info "Installing yay-bin (AUR helper, prebuilt)"
  sudo pacman -S --needed --noconfirm git base-devel
  local tmp
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN
  git clone --depth=1 https://aur.archlinux.org/yay-bin.git "$tmp/yay-bin"
  (cd "$tmp/yay-bin" && makepkg -si --noconfirm)
  rm -rf "$tmp"
  trap - RETURN
  ok "yay-bin installed"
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

install_mic() {
  info "Installing optional denoised virtual microphone"
  if pacman -Si noise-suppression-for-voice &>/dev/null; then
    sudo pacman -S --needed --noconfirm noise-suppression-for-voice
  else
    ensure_aur_helper
    [[ "${AUR_HELPER:-none}" != "none" ]] ||
      die "The denoised microphone package is not in the repositories and no AUR helper was selected."
    "$AUR_HELPER" -S --needed --noconfirm noise-suppression-for-voice
  fi
  ok "Denoised microphone package installed"
}

sync_configs() {
  info "Installing config files to ~/.config"
  mkdir -p "$HOME/.config" "$HOME/.local/bin" "$HOME/.local/state/hyprreal_shell"

  # Back up existing quickshell/hypr config if present (small, safe)
  local ts
  ts="$(date +%Y%m%d-%H%M%S)"
  if [[ -d "$HOME/.config/quickshell" ]]; then
    local bak="$HOME/.config/quickshell.bak.$ts"
    cp -r "$HOME/.config/quickshell" "$bak"
    ok "Backed up existing quickshell config to $bak"
  fi

  # Copy desktop configs only. This deliberately does not copy the filesystem,
  # home directory, boot files, or firewall rules.
  local config
  for config in "$CONFIGS_DIR"/*; do
    [[ -e "$config" ]] || continue
    case "$(basename "$config")" in
      pipewire|system) continue ;;
    esac
    cp -r "$config" "$HOME/.config/"
  done

  if [[ "${DO_MIC:-n}" == "y" ]]; then
    mkdir -p "$HOME/.config/pipewire"
    cp -r "$CONFIGS_DIR/pipewire"/. "$HOME/.config/pipewire/"
  fi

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

  ok "VM stack installed"
  warn "If you use the default libvirt NAT network, run: sudo virsh net-autostart default && sudo virsh net-start default"
}

check_firewall() {
  info "Checking the existing nftables firewall"
  sudo pacman -S --needed --noconfirm nftables
  if [[ ! -f /etc/nftables.conf ]]; then
    warn "No /etc/nftables.conf exists. No firewall rules were written."
    return 0
  fi
  sudo nft -c -f /etc/nftables.conf ||
    die "The existing /etc/nftables.conf failed validation; it was not changed."
  sudo systemctl enable --now nftables.service || warn "Could not enable nftables (check config manually)."
  ok "Existing nftables config validated and service enabled"
}

install_grub_theme() {
  info "Installing the optional Sekiro GRUB theme"
  bash "$SCRIPTS_DIR/install-grub-theme.sh"
}

print_summary() {
  printf '\n%s%sDone.%s\n' "$C_GREEN" "$C_BOLD" "$C_RESET"
  cat <<'SUM'

What got set up (depending on choices):
  - Essential packages from scripts/package.lst
  - Desktop configs copied to ~/.config (never a filesystem copy)
  - Optional: denoised PipeWire virtual microphone
  - Optional: QEMU/KVM + virt-manager + libvirt
  - Optional: existing nftables firewall checked and enabled (never overwritten)
  - Optional: Sekiro GRUB theme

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
  system_check

  local do_packages do_configs do_vm do_nft do_grub
  do_packages="${DO_PACKAGES:-y}"; do_configs="${DO_CONFIGS:-y}"
  do_vm="${DO_VM:-n}"; do_nft="${DO_NFT:-n}"; do_grub="${DO_GRUB:-n}"
  DO_MIC="${DO_MIC:-n}"

  if [[ "${YES:-0}" != "1" ]]; then
    echo
    echo "This installs essential packages and selected configs into ~/.config."
    echo "It never copies, formats, or changes your filesystem."
    echo "It will ask before each major step."
    echo
  fi

  if [[ "${PACKAGES_CHOICE_SET:-0}" != "1" ]]; then
    if confirm "Install packages from scripts/package.lst (recommended)?" "y"; then
      do_packages="y"
      if [[ -z "${AUR_HELPER:-}" ]]; then
        ensure_aur_helper
      fi
    else
      do_packages="n"
    fi
  fi

  if [[ "${MIC_CHOICE_SET:-0}" != "1" ]]; then
    if confirm "Install denoised rnnoise virtual microphone? (optional)" "n"; then
      DO_MIC="y"
    fi
  fi

  if [[ "${CONFIGS_CHOICE_SET:-0}" != "1" ]]; then
    if confirm "Copy repo configs into ~/.config (backs up existing quickshell)?" "y"; then
      do_configs="y"
    else
      do_configs="n"
    fi
  fi

  if [[ "${VM_CHOICE_SET:-0}" != "1" ]]; then
    if confirm "Install QEMU/KVM + virt-manager virtual machine stack? (optional)" "n"; then
      do_vm="y"
    else
      do_vm="n"
    fi
  fi

  if [[ "${NFT_CHOICE_SET:-0}" != "1" ]]; then
    if confirm "Check and enable your existing nftables firewall? (optional; no rules are written)" "n"; then
      do_nft="y"
    else
      do_nft="n"
    fi
  fi

  if [[ "${GRUB_CHOICE_SET:-0}" != "1" ]]; then
    if confirm "Install the Sekiro GRUB theme? (backs up GRUB config)" "n"; then
      do_grub="y"
    else
      do_grub="n"
    fi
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

  if [[ "$DO_MIC" == "y" ]]; then
    install_mic
  else
    warn "Skipped denoised virtual microphone."
  fi

  if [[ "$do_nft" == "y" ]]; then
    check_firewall
  else
    warn "Skipped firewall check."
  fi

  if [[ "$do_grub" == "y" ]]; then
    install_grub_theme
  else
    warn "Skipped GRUB theme."
  fi

  if [[ "$do_configs" == "y" ]]; then
    sync_configs
  else
    warn "Skipped config sync."
  fi

  print_summary
}

# Allow explicit optional features for unattended reinstalls.
YES=0
for arg in "${@:-}"; do
  case "$arg" in
    --yes|-y) YES=1 ;;
    --vm) DO_VM=y; VM_CHOICE_SET=1 ;;
    --no-vm) DO_VM=n; VM_CHOICE_SET=1 ;;
    --firewall|--nftables) DO_NFT=y; NFT_CHOICE_SET=1 ;;
    --no-firewall|--no-nftables) DO_NFT=n; NFT_CHOICE_SET=1 ;;
    --grub-theme) DO_GRUB=y; GRUB_CHOICE_SET=1 ;;
    --no-grub-theme) DO_GRUB=n; GRUB_CHOICE_SET=1 ;;
    --mic|--denoised-mic) DO_MIC=y; MIC_CHOICE_SET=1 ;;
    --no-mic) DO_MIC=n; MIC_CHOICE_SET=1 ;;
    --no-packages) DO_PACKAGES=n; PACKAGES_CHOICE_SET=1 ;;
    --no-configs) DO_CONFIGS=n; CONFIGS_CHOICE_SET=1 ;;
    --aur-helper=yay|--aur-helper=paru|--aur-helper=none) AUR_HELPER="${arg#*=}" ;;
    --no-aur-helper) AUR_HELPER=none ;;
    --help|-h)
      echo "Usage: ./install.sh [--yes] [--vm] [--firewall] [--mic] [--grub-theme] [--aur-helper=yay|paru]"
      echo "  --yes                 non-interactive; optional features remain off"
      echo "  --vm                  install and enable QEMU/KVM/libvirt"
      echo "  --firewall            check/enable existing nftables rules; never writes rules"
      echo "  --mic                 install the rnnoise denoised virtual microphone"
      echo "  --grub-theme          install the Sekiro GRUB theme and regenerate grub.cfg"
      echo "  --aur-helper=yay|paru install/select an AUR helper"
      echo "  --no-packages         skip package installation"
      echo "  --no-configs          skip config installation"
      exit 0
      ;;
  esac
done

main "$@"
