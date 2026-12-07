# Changelog

All notable changes to this project are documented in this file. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses
[Semantic Versioning](https://semver.org/).

## [1.0.0] - 2026-12-06

First stable release. Tested on Debian 13 and Fedora 45 with an AMD CPU and GPU.

### Added

- Shared Bash configuration (`bash/common.sh`) with a thin `.bashrc` for Debian, Fedora, WSL and Termux.
- fastfetch configurations for Debian, Fedora, WSL, Termux and Windows, a kitty configuration, and a PowerShell profile.
- `install.sh user` links the files into `$HOME` with timestamped backups, `--dry-run`, `--copy` and profile auto-detection.
- `install.sh system` applies GRUB and zram settings by editing individual keys instead of replacing whole files, after a backup and a confirmation. It reloads zram immediately on Debian and leaves a running Fedora zram device alone until the next boot.
- `install.ps1` installs the PowerShell profile and fastfetch configuration on Windows.
- ShellCheck and unit tests in CI, Dependabot for GitHub Actions, a security policy and issue and pull request templates.
