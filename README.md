# nixos
my nixos config files

This folder is the live configuration, so edit files here. `~/.config/home-manager` is
a link to it. `/etc/nixos` holds a copy of the system files, refreshed by
`update-nix-repo`; changes made there are overwritten.

| Task | Command |
|---|---|
| Apply system changes (`configuration.nix`) | `nixos-rebuild switch --sudo --flake ~/nixos` |
| Apply home changes (`home.nix`) | `home-manager switch` |
| Update all packages, then apply both | `nix flake update --flake ~/nixos` |
| Refresh `/etc/nixos`, see what changed and how to save it | `update-nix-repo` |

Run `git add` (or `update-nix-repo`) after creating a file: flakes ignore files that
git doesn't know about.

## Another machine

1. Copy its `/etc/nixos/hardware-configuration.nix` here under a new name.
2. Copy `configuration.nix` under a new name, import that hardware file in it, and
   check the bootloader, disks, hostname and user.
3. Add an entry to `nixosConfigurations` in `flake.nix`, named after its hostname.
