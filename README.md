<div align="center">

# dotfiles

**Shell, terminal and system configuration for Debian, Fedora, WSL, Termux and Windows.**

One installer, symlinks with automatic backups, and a `--dry-run` for everything.

[![CI](https://github.com/GLAJK/dotfiles/actions/workflows/ci.yml/badge.svg)](https://github.com/GLAJK/dotfiles/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/GLAJK/dotfiles)](https://github.com/GLAJK/dotfiles/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

[Install](#install) · [What is included](#what-is-included) · [System settings](#system-settings) · [Windows](#windows) · [Troubleshooting](#troubleshooting) · [Changelog](CHANGELOG.md)

</div>

Designed to pair with the [debian](https://github.com/GLAJK/debian) and [fedora](https://github.com/GLAJK/fedora) setup repositories, but every file works on its own. Tested on Debian 13 and Fedora 45 with an AMD CPU and GPU.

## Preview

The shared prompt, with the `eza` and `bat` aliases when those tools are installed:

```text
╭──(user@host)─[~/dotfiles]
╰──$
```

## What is included

| Area | Files | Profiles |
| --- | --- | --- |
| Bash | [`bash/common.sh`](bash/common.sh) (prompt, history, aliases) plus a thin `.bashrc` per profile | Debian, Fedora, WSL, Termux |
| fastfetch | `fastfetch/<profile>/config.jsonc` | Debian, Fedora, WSL, Termux, Windows |
| kitty | [`kitty/kitty.conf`](kitty/kitty.conf) | Debian, Fedora |
| PowerShell | [`powershell/Microsoft.PowerShell_profile.ps1`](powershell/Microsoft.PowerShell_profile.ps1) | Windows |
| GRUB and zram | `system/<distro>/` (key overrides, not whole-file replacements) | Debian, Fedora |

## How it works

```mermaid
flowchart LR
    R(["dotfiles"])
    R -- "install.sh user" --> U["Home directory<br/>symlinks, with backups"]
    R -- "sudo install.sh system" --> S["GRUB and zram<br/>key overrides, with backups"]
    R -- "install.ps1" --> W["Windows<br/>PowerShell profile and fastfetch"]
```

## Requirements

The configs expect these tools. Each is optional, and the shell falls back to plain `ls` if `eza` is missing.

- [JetBrainsMono Nerd Font](https://www.nerdfonts.com/) for icons in kitty, fastfetch and `eza`
- `eza`, `bat`, `fastfetch`, `kitty`
- `zram-tools` (Debian) or `zram-generator` (Fedora) for the zram settings

The Debian and Fedora setup repositories install all of these.

## Install

On Linux, WSL or Termux:

```bash
git clone https://github.com/GLAJK/dotfiles.git
cd dotfiles
./install.sh user --dry-run   # preview
./install.sh user             # link the files into $HOME
```

The profile (`debian`, `fedora`, `wsl` or `termux`) is detected automatically; override it with `--profile NAME`. Run `./install.sh --help` for all options.

- Files are **symlinked**, so editing them in `$HOME` edits the repository. Use `--copy` for plain copies.
- Anything already in the way is moved to `<name>.bak.<timestamp>`, never deleted.
- Running it again is safe.

<details>
<summary><b>Where each file goes</b></summary>

<br>

| In this repository | Installed to |
| --- | --- |
| `bash/common.sh` | `~/.config/bash/common.sh` |
| `bash/<Profile>/.bashrc` | `~/.bashrc` |
| `fastfetch/<Profile>/config.jsonc` | `~/.config/fastfetch/config.jsonc` |
| `kitty/kitty.conf` (Debian and Fedora) | `~/.config/kitty/kitty.conf` |

</details>

<details>
<summary><b>Uninstalling</b></summary>

<br>

```bash
rm ~/.bashrc ~/.config/bash/common.sh ~/.config/fastfetch/config.jsonc
mv ~/.bashrc.bak.<timestamp> ~/.bashrc      # restore your previous file
```

</details>

## System settings

For Debian and Fedora:

```bash
sudo ./install.sh system --dry-run
sudo ./install.sh system
```

This changes only the keys listed in `system/<distro>/`, makes a timestamped backup of every file first, and asks before touching GRUB:

- **GRUB.** `GRUB_TIMEOUT=1` with `GRUB_TIMEOUT_STYLE=hidden`: the menu is skipped, but holding Shift or pressing Esc during boot still opens it. Your `GRUB_CMDLINE_LINUX` (including any disk-encryption arguments) is left alone. The script then regenerates the GRUB configuration (`update-grub` on Debian, `grub2-mkconfig` on Fedora).
- **zram.** Compressed swap using zstd at 50% of RAM. On Debian it edits `/etc/default/zramswap` and restarts the service. On Fedora it installs `/etc/systemd/zram-generator.conf`; a default zram device is already running there, so the new settings apply after a reboot.

For instant boot with no menu access, set `GRUB_TIMEOUT=0` in `system/<distro>/grub.conf`.

## Windows

From PowerShell:

```powershell
.\install.ps1 -DryRun
.\install.ps1
```

The profile is installed to `$PROFILE`. The fastfetch config goes to `C:\ProgramData\fastfetch` and needs an Administrator shell; it is skipped otherwise.

## Layout

```text
bash/         common.sh and one .bashrc per profile
fastfetch/    one config per profile
kitty/        kitty.conf
powershell/   Windows profile
system/       GRUB and zram overrides for Debian and Fedora
tests/        unit and integration tests
install.sh    Linux / WSL / Termux installer
install.ps1   Windows installer
```

## Troubleshooting

| Symptom | Likely cause and fix |
| --- | --- |
| Icons appear as empty boxes | A Nerd Font is not installed, or the terminal is not using it. Install JetBrainsMono Nerd Font and restart the terminal. |
| `Permission denied` when running `./install.sh` | The executable bit was lost, for example by downloading a ZIP. Run `chmod +x install.sh`. |
| `Could not detect a profile` | Pass it explicitly: `./install.sh user --profile debian`. |
| The GRUB menu no longer appears | By design. Hold Shift or press Esc during boot to open it, or set `GRUB_TIMEOUT` higher in `system/<distro>/grub.conf` and run `sudo ./install.sh system` again. |

Still stuck? [Open an issue](https://github.com/GLAJK/dotfiles/issues/new/choose).

## Development

```bash
shellcheck -S warning -x install.sh bash/common.sh bash/*/.bashrc tests/*.sh   # lint
bash tests/test.sh                                                              # tests, run against a temporary $HOME
```

CI runs both commands on every push. See [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request, and [SECURITY.md](SECURITY.md) to report a vulnerability.

## License

[MIT](LICENSE)
