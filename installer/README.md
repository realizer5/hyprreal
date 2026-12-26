# hyprreal-install

This is the bare-minimum Arch Linux installer for this repository. It is a
small Rust binary with no third-party crates, so the installer itself uses
little RAM.

Run it from an Arch ISO booted in UEFI mode as root:

```sh
cd installer
cargo build --release
./target/release/hyprreal-install
```

The panel is limited to 80 columns. It checks the live system, shows disks and
the available disks, then requires typing `ERASE` before partitioning. The selected disk
gets a 1 GiB EFI system partition and a Btrfs root partition. Btrfs subvolumes
are `@`, `@home`, `@log`, `@cache`, and `@snapshots`, mounted with
`compress=zstd` and `noatime`.

The base install includes Linux firmware, CPU microcode, Btrfs tools,
NetworkManager, sudo, and documentation.
The optional desktop profile adds only packages needed by the current
Hyprland/Quickshell setup; it does not install an AUR helper or unrelated
applications. The locale is always `en_IN.UTF-8`.

Development choices are independent and optional: Go, npm/pnpm/bun, common
CLI development tools, and Neovim. When Neovim cloning is selected, the
installer asks for your GitHub (or other Git) URL and clones it to
`~/.config/nvim`.

Review `src/main.rs` before using it on real hardware. Disk installation is
destructive.

