# Nix Configuration

This repository contains the setup of my personal devices through dendritic
Nix, including:

- 🍎 MacBook Pro M4 Pro (nix-darwin)
- 🖥️ Framework Desktop (NixOS)

## Highlights

- ❄️ Dendritic Nix: flake-parts + `import-tree` auto-discover `modules/` and `hosts/`
- 🏠 [home-manager](https://github.com/nix-community/home-manager) manages user
  dotfiles and packages
- 🍺 [nix-homebrew](https://github.com/zhaofengli-wip/nix-homebrew) manages
  Homebrew taps, casks, and formulae on macOS
- 🤫 [sops-nix](https://github.com/Mic92/sops-nix) manages encrypted secrets
- 🔑 TPM2-based LUKS unlock with `systemd-cryptenroll`
- 🚀 Remote deployment via [deploy-rs](https://github.com/serokell/deploy-rs) and
  [nixos-anywhere](https://github.com/nix-community/nixos-anywhere)
- 💾 Automatic [restic](https://restic.readthedocs.io/) backups to Backblaze
  B2 via a systemd service
- 🧩 Self-hosted services: Traefik, Immich, Pi-hole, Home Assistant,
  Prometheus, Glance, and more
- 🤖 AI agents wired via llama-cpp, stable-diffusion, llama-swap, Hermes, and [llm-agents](https://github.com/numtide/llm-agents.nix)

## Repository layout

- `modules/hosts/` — host-specific configuration (framework-desktop,
  macbook-pro)
- `modules/features/` — cross-host feature modules (home-manager, llm-registry)
- `modules/programs/` — shared programs and shell config
- `modules/services/` — self-hosted service modules
- `secrets/` — sops-encrypted secrets

## NixOS

### Installation

In case you need to generate the hardware configuration:

```sh
nix run github:nix-community/nixos-anywhere -- --generate-hardware-config nixos-generate-config ./modules/hosts/framework-desktop/hardware-configuration.nix --flake .#neos --target-host nixos@192.168.1.89
```

In case you want to use the existing hardware configuration

```sh
nix run github:nix-community/nixos-anywhere -- --flake .#neos --target-host nixos@192.168.1.89
```

### Deployment

Use `deploy-rs` to deploy changes remotely:

```sh
deploy .#neos
```

`deploy-rs` runs the flake checks (`flake.checks`) before activating; add
`--skip-checks` only when they are known to be slow or broken for the target.

### LUKS + TPM2

Enrollment is manual on every NixOS host (neos, atlas): the configuration only
declares the LUKS partition, and the systemd initrd tries the TPM2 token by
itself once it exists.

```sh
sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=0 /dev/nvme0n1p2
```

The key is sealed to PCR 0, the firmware measurement, so a BIOS update makes
the next boot ask for the passphrase ("TPM policy does not match current
system state"). Once booted into the new BIOS, re-seal it:

```sh
sudo systemd-cryptenroll --wipe-slot=tpm2 --tpm2-device=auto --tpm2-pcrs=0 /dev/nvme0n1p2
```

## MacOS

### Install Nix

It is recommended to install Nix using the [Determinate installer](https://github.com/DeterminateSystems/nix-installer?tab=readme-ov-file#determinate-nix-installer).

From the official documentation:

> It installs either Nix or Determinate Nix (with flakes enabled by default), it offers support for seamlessly uninstalling Nix, it enables Nix to survive macOS upgrades, and much more.

### Build the system

Run the following command to apply changes to the system:

```sh
cd /etc/nix-darwin/
sudo darwin-rebuild switch
```

### Update Nix Flake

Run the following command to update the `flake.lock` with the latest available software packages.

```sh
cd /etc/nix-darwin/
nix flake update
```

### Clean up unused resources

Particularly useful to free some space in the disk

```sh
nix-collect-garbage -d
```

### Project folder

When initializing a new project using nix flakes, use the following command to start with a template.

```sh
nix flake new -t github:nix-community/nix-direnv .
```

## Secrets

```sh
nix-shell -p sops --run "sops secrets/neos-secrets.yaml"
```

## Backup

Execute a backup:

```sh
sudo systemctl start restic-backups-backblaze.service
```

Check snapshots:

```sh
sudo restic-backblaze snapshots
```

To restore the last backup into the restore-backup directory we run:

```sh
sudo restic-backblaze restore latest --target restore-backup
```

## References

- https://github.com/Doc-Steve/dendritic-design-with-flake-parts
- https://nixos.org/manual/nixos/stable/#sec-installation-manual
- https://github.com/nix-community/nixos-anywhere
- https://github.com/serokell/deploy-rs
- https://discourse.nixos.org/t/full-disk-encryption-tpm2/29454/2
- [Install from the Apple App Store](https://github.com/mas-cli/mas)
