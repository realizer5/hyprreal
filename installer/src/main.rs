//! A dependency-free Arch Linux installer intended to run from an Arch ISO.

use std::{
    fs,
    io::{self, IsTerminal, Read, Write},
    path::Path,
    process::{Command, Stdio},
};

const LOCALE: &str = "en_IN.UTF-8";

#[derive(Clone)]
struct Config {
    disk: String,
    hostname: String,
    user: String,
    timezone: String,
    desktop: bool,
    microcode: String,
    golang: bool,
    javascript: bool,
    dev_tools: bool,
    nvim_repo: Option<String>,
}

fn main() {
    if let Err(e) = run() {
        eprintln!("\nerror: {e}");
        std::process::exit(1);
    }
}

fn run() -> Result<(), String> {
    banner();
    preflight()?;
    system_report();
    let mut config = choose_config()?;
    config.disk = choose_disk()?;
    review(&config)?;
    install(&config)
}

fn banner() {
    println!("\x1b[1;36mhyprreal-install\x1b[0m");
    println!("minimal Arch Linux installer | selection panel: 80 columns\n");
}

fn preflight() -> Result<(), String> {
    if !Path::new("/etc/arch-release").exists() {
        return Err("this installer must be run from an Arch Linux ISO".into());
    }
    if output("id", &["-u"]).trim() != "0" {
        return Err("run this installer as root".into());
    }
    for command in [
        "lsblk", "findmnt", "sgdisk", "mkfs.fat", "mkfs.btrfs", "mount",
        "umount", "pacstrap", "arch-chroot", "genfstab", "cp", "chown",
    ] {
        if !has_command(command) {
            return Err(format!("required command is missing: {command}"));
        }
    }
    if !Path::new("/sys/firmware/efi").exists() {
        return Err("UEFI firmware was not detected; this installer uses systemd-boot".into());
    }
    Ok(())
}

fn has_command(name: &str) -> bool {
    Command::new("sh")
        .args(["-c", &format!("command -v {name}")])
        .stdout(Stdio::null()).stderr(Stdio::null()).status()
        .map(|s| s.success()).unwrap_or(false)
}

fn output(program: &str, args: &[&str]) -> String {
    Command::new(program).args(args).output()
        .map(|o| String::from_utf8_lossy(&o.stdout).into_owned())
        .unwrap_or_default()
}

fn system_report() {
    println!("\x1b[1mCurrent system\x1b[0m");
    println!("  firmware : UEFI");
    println!("  root fs  : {}", output("findmnt", &["-no", "FSTYPE", "/"]).trim());
    println!("  cpu      : {}", output("sh", &["-c", "grep -m1 vendor_id /proc/cpuinfo | cut -d: -f2"]).trim());
    println!("  memory   : {}", output("sh", &["-c", "awk '/MemTotal/ {printf \"%.1f GiB\", $2/1048576}' /proc/meminfo"]).trim());
    println!("\nAvailable disks:");
    print!("{}", output("lsblk", &["-dpno", "NAME,SIZE,TYPE,MODEL"]));
}

fn choose_config() -> Result<Config, String> {
    let hostname = ask("Hostname", "hyprreal")?;
    let user = ask("Username", "user")?;
    let timezone = ask("Timezone", "Asia/Kolkata")?;
    let desktop = menu("Install the minimal hyprreal Hyprland desktop?", &["yes", "no"], 0)? == 0;
    let vendor = output("sh", &["-c", "grep -m1 vendor_id /proc/cpuinfo | awk '{print $3}'"]);
    let detected = if vendor.contains("AuthenticAMD") { "amd-ucode" } else { "intel-ucode" };
    let choices = ["auto", "intel-ucode", "amd-ucode"];
    let selected = menu("CPU microcode", &choices, 0)?;
    let microcode = if selected == 0 { detected.to_string() } else { choices[selected].to_string() };
    let golang = menu("Install Go?", &["no", "yes"], 0)? == 1;
    let javascript = menu("Install npm, pnpm and bun?", &["no", "yes"], 0)? == 1;
    let dev_tools = menu("Install common development tools?", &["no", "yes"], 0)? == 1;
    let nvim_repo = if menu("Install Neovim and clone a config repository?", &["no", "yes"], 0)? == 1 {
        let url = ask("Neovim config Git URL", "")?;
        if url.is_empty() { return Err("a Neovim config URL is required when cloning is enabled".into()); }
        Some(url)
    } else {
        None
    };
    Ok(Config { disk: String::new(), hostname, user, timezone, desktop, microcode,
        golang, javascript, dev_tools, nvim_repo })
}

fn choose_disk() -> Result<String, String> {
    let disks = output("lsblk", &["-dpno", "NAME,TYPE"]).lines().filter_map(|line| {
        let mut parts = line.split_whitespace();
        let name = parts.next()?.to_string();
        (parts.next()? == "disk").then_some(name)
    }).collect::<Vec<_>>();
    if disks.is_empty() { return Err("no installable disks found".into()); }
    let labels = disks.iter().map(|d| {
        format!("{d} {}", output("lsblk", &["-dno", "SIZE,MODEL", d]).trim())
    }).collect::<Vec<_>>();
    let refs = labels.iter().map(String::as_str).collect::<Vec<_>>();
    Ok(disks[menu("Select the disk to ERASE", &refs, 0)?].clone())
}

fn ask(label: &str, default: &str) -> Result<String, String> {
    print!("{label} [{default}]: ");
    io::stdout().flush().map_err(|e| e.to_string())?;
    let mut value = String::new();
    io::stdin().read_line(&mut value).map_err(|e| e.to_string())?;
    let value = value.trim();
    Ok(if value.is_empty() { default.to_string() } else { value.to_string() })
}

fn menu(title: &str, items: &[&str], default: usize) -> Result<usize, String> {
    if !io::stdin().is_terminal() { return Ok(default); }
    let mut selected = default;
    loop {
        print!("\x1b[2J\x1b[H\x1b[1m{}\x1b[0m\n", clip(title, 78));
        for (index, item) in items.iter().enumerate() {
            println!("  {} {} {}", if index == selected { ">" } else { " " },
                index + 1, clip(item, 72));
        }
        println!("\nUse ↑/↓ and Enter (or press 1-{}). q cancels.", items.len());
        io::stdout().flush().map_err(|e| e.to_string())?;
        let mut byte = [0u8; 1];
        io::stdin().read_exact(&mut byte).map_err(|e| e.to_string())?;
        match byte[0] {
            b'\n' | b'\r' => return Ok(selected),
            b'q' | b'Q' => return Err("cancelled".into()),
            b'1'..=b'9' => {
                let n = (byte[0] - b'1') as usize;
                if n < items.len() { return Ok(n); }
            }
            27 => {
                let mut sequence = [0u8; 2];
                io::stdin().read_exact(&mut sequence).map_err(|e| e.to_string())?;
                if sequence == [91, 65] { selected = selected.saturating_sub(1); }
                if sequence == [91, 66] { selected = (selected + 1).min(items.len() - 1); }
            }
            _ => {}
        }
    }
}

fn clip(value: &str, max: usize) -> String {
    let chars = value.chars().collect::<Vec<_>>();
    if chars.len() <= max { value.to_string() }
    else { format!("{}…", chars[..max.saturating_sub(1)].iter().collect::<String>()) }
}

fn partition(disk: &str, number: u8) -> String {
    if disk.chars().last().is_some_and(|c| c.is_ascii_digit()) {
        format!("{disk}p{number}")
    } else {
        format!("{disk}{number}")
    }
}

fn review(c: &Config) -> Result<(), String> {
    println!("\n\x1b[1;31mFINAL REVIEW\x1b[0m");
    println!("  disk      : {} (WILL BE ERASED)", c.disk);
    println!("  filesystem: Btrfs with @, @home, @log, @cache, @snapshots");
    println!("  locale    : {LOCALE}");
    println!("  timezone  : {}", c.timezone);
    println!("  user      : {}", c.user);
    println!("  desktop   : {}", if c.desktop { "minimal hyprreal" } else { "base system only" });
    println!("  dev tools : {}", if c.golang || c.javascript || c.dev_tools { "selected" } else { "none" });
    println!("  Neovim    : {}", c.nvim_repo.as_deref().unwrap_or("not selected"));
    if ask("Type ERASE to continue", "")? != "ERASE" {
        return Err("installation cancelled".into());
    }
    Ok(())
}

fn install(c: &Config) -> Result<(), String> {
    let esp = partition(&c.disk, 1);
    let root = partition(&c.disk, 2);
    run("sgdisk", &["--zap-all", &c.disk])?;
    run("sgdisk", &["-n", "1:0:+1G", "-t", "1:ef00", "-c", "1:EFI",
        "-n", "2:0:0", "-t", "2:8304", "-c", "2:Arch", &c.disk])?;
    run("mkfs.fat", &["-F32", &esp])?;
    run("mkfs.btrfs", &["-f", &root])?;
    run("mount", &[&root, "/mnt"])?;
    for subvol in ["@", "@home", "@log", "@cache", "@snapshots"] {
        run("btrfs", &["subvolume", "create", &format!("/mnt/{subvol}")])?;
    }
    run("umount", &["/mnt"])?;
    run("mount", &["-o", "noatime,compress=zstd,subvol=@", &root, "/mnt"])?;
    for (path, subvol) in [("home", "@home"), ("var/log", "@log"), ("var/cache", "@cache"), (".snapshots", "@snapshots")] {
        fs::create_dir_all(format!("/mnt/{path}")).map_err(|e| e.to_string())?;
        run("mount", &["-o", &format!("noatime,compress=zstd,subvol={subvol}"), &root, &format!("/mnt/{path}")])?;
    }
    fs::create_dir_all("/mnt/boot").map_err(|e| e.to_string())?;
    run("mount", &[&esp, "/mnt/boot"])?;

    let mut packages = vec![
        "base", "linux", "linux-firmware", "btrfs-progs", "networkmanager", "sudo",
        "vim", "man-db", "man-pages", "texinfo",
    ];
    if c.microcode != "none" { packages.push(&c.microcode); }
    if c.desktop {
        packages.extend(["hyprland", "quickshell", "xdg-desktop-portal-hyprland",
            "hyprpolkitagent", "qt6-wayland", "pipewire", "pipewire-pulse",
            "wireplumber", "foot", "network-manager-applet", "bluez",
            "bluez-utils", "wl-clipboard", "polkit", "starship", "fastfetch",
            "btop", "playerctl", "brightnessctl", "grim", "slurp", "swaybg",
            "ttf-jetbrains-mono-nerd", "noto-fonts-emoji"]);
    }
    if c.golang { packages.push("go"); }
    if c.javascript { packages.extend(["npm", "pnpm", "bun"]); }
    if c.dev_tools {
        packages.extend(["base-devel", "git", "curl", "wget", "ripgrep", "fd", "fzf", "jq"]);
    }
    if c.nvim_repo.is_some() {
        packages.extend(["neovim", "git"]);
    }
    let mut args = vec!["/mnt"];
    args.extend(packages);
    run("pacstrap", &args)?;
    let fstab_command = Command::new("genfstab").args(["-U", "/mnt"]).output()
        .map_err(|e| format!("genfstab: {e}"))?;
    if !fstab_command.status.success() {
        return Err("genfstab failed; the installation was stopped".into());
    }
    fs::write("/mnt/etc/fstab", fstab_command.stdout).map_err(|e| e.to_string())?;
    write_postinstall(c, &root)?;
    run("arch-chroot", &["/mnt", "/root/hyprreal-postinstall"])?;
    fs::remove_file("/mnt/root/hyprreal-postinstall").ok();
    sync_configs(c)?;
    install_nvim_config(c)?;
    println!("\n\x1b[1;32mInstallation complete. Remove the ISO and reboot.\x1b[0m");
    Ok(())
}

fn install_nvim_config(c: &Config) -> Result<(), String> {
    let Some(url) = &c.nvim_repo else { return Ok(()); };
    fs::create_dir_all(format!("/mnt/home/{}/.config", c.user)).map_err(|e| e.to_string())?;
    let destination = format!("/home/{}/.config/nvim", c.user);
    run("arch-chroot", &[
        "/mnt", "runuser", "-u", &c.user, "--", "git", "clone", "--depth=1", url, &destination,
    ])
}

fn sync_configs(c: &Config) -> Result<(), String> {
    if !c.desktop || !Path::new("../configs").is_dir() {
        return Ok(());
    }
    let destination = format!("/mnt/home/{}/.config", c.user);
    fs::create_dir_all(&destination).map_err(|e| e.to_string())?;
    run("cp", &["-a", "../configs/.", &destination])?;
    let inside_destination = format!("/home/{}/.config", c.user);
    run("arch-chroot", &[
        "/mnt", "chown", "-R", &format!("{}:{}", c.user, c.user), &inside_destination,
    ])
}

fn write_postinstall(c: &Config, root: &str) -> Result<(), String> {
    let microcode = match c.microcode.as_str() {
        "amd-ucode" => "amd-ucode.img",
        _ => "intel-ucode.img",
    };
    let script = format!(r#"#!/bin/bash
set -e
ln -sf /usr/share/zoneinfo/{tz} /etc/localtime
hwclock --systohc
sed -i 's/^#\({locale} UTF-8\)/\1/' /etc/locale.gen
grep -q '^{locale} UTF-8' /etc/locale.gen || echo '{locale} UTF-8' >> /etc/locale.gen
locale-gen
echo 'LANG={locale}' > /etc/locale.conf
echo '{hostname}' > /etc/hostname
systemctl enable NetworkManager
if command -v bluetoothd >/dev/null 2>&1; then systemctl enable bluetooth; fi
bootctl install
mkdir -p /boot/loader/entries
printf 'default arch.conf\ntimeout 3\neditor no\n' > /boot/loader/loader.conf
ROOT_UUID=$(blkid -s UUID -o value {root})
cat > /boot/loader/entries/arch.conf <<EOF
title Arch Linux
linux /vmlinuz-linux
initrd /{microcode}
initrd /initramfs-linux.img
options root=UUID=$ROOT_UUID rootflags=subvol=@ rw
EOF
useradd -m -G wheel -s /bin/bash {user} || true
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/wheel
chmod 440 /etc/sudoers.d/wheel
echo 'Set the root password:'
passwd
echo 'Set the password for {user}:'
passwd {user}
"#, tz = shell_quote(&c.timezone), locale = LOCALE, hostname = shell_quote(&c.hostname),
        user = shell_quote(&c.user), root = shell_quote(root), microcode = microcode);
    fs::write("/mnt/root/hyprreal-postinstall", script).map_err(|e| e.to_string())?;
    run("chmod", &["+x", "/mnt/root/hyprreal-postinstall"])
}

fn shell_quote(value: &str) -> String {
    format!("'{}'", value.replace('\'', "'\\''"))
}

fn run(program: &str, args: &[&str]) -> Result<(), String> {
    println!("  \x1b[2m$ {program} {}\x1b[0m", args.join(" "));
    let status = Command::new(program).args(args).status()
        .map_err(|e| format!("{program}: {e}"))?;
    if status.success() { Ok(()) } else { Err(format!("{program} failed with {status}")) }
}
