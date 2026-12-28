# Vault

My personal setup for all my machines, in one git repo.

One command turns a fresh machine into **my** machine: configs, packages, system settings and secrets.

```mermaid
flowchart LR
    V[("Vault<br/>this repo")] -->|chezmoi apply| L["Linux<br/>home_notebook · work_vm · work_wsl"]
    V -->|chezmoi apply| M["macOS<br/>work_mac · work_mac_vm"]
    V -->|chezmoi apply| T["Terminal only<br/>work_terminal · terminal_dev"]
```

- **One repo, many machines.** Each machine takes only what it needs.
- **Built on [chezmoi](https://www.chezmoi.io/)**, a dotfile manager.
- **Driven by features.** A machine is a list of on/off switches. The switches decide which configs, packages
  and scripts it gets.

## What it manages

| Area          | What                                                                              |
| ------------- | --------------------------------------------------------------------------------- |
| Dotfiles      | bash, git, tmux, Neovim (LazyVim), kitty, yazi, starship, VSCode, window managers |
| Packages      | nix (all machines) + apt (Debian/Ubuntu) or brew (macOS and other systems)        |
| System files  | Linux `/etc`: NAS automounts, Caps Lock remap, locale (done by *rootmoi*)         |
| OS settings   | macOS trackpad, Dock, keyboard shortcuts                                          |
| Secrets       | SSH keys, GPG-encrypted inside the repo                                           |
| Personal data | Desktop, `~/.ssh`, WireGuard, Firefox profile: packed into a tar, **not in git**  |

## Machines

| Machine         | OS                | Desktop     | Notes                                          |
| --------------- | ----------------- | ----------- | ---------------------------------------------- |
| `home_notebook` | Linux (Pop!_OS)   | COSMIC      | Home laptop, NAS shares over WireGuard         |
| `work_vm`       | Linux (Ubuntu VM) | i3          | VirtualBox guest                               |
| `work_wsl`      | Linux (WSL)       | i3 over VNC | Windows side: `machines/work_wsl/host_config/` |
| `work_mac`      | macOS             | AeroSpace   | Karabiner for keyboard                         |
| `work_mac_vm`   | macOS VM          | AeroSpace   | Shares scripts with `work_mac` (symlinks)      |
| `work_terminal` | Linux             | none        | Terminal only, works without apt (uses brew)   |
| `terminal_dev`  | Linux             | none        | Terminal only, generic                         |

## Quick start (new machine)

```bash
# 1. Install chezmoi to ~/.local/bin and clone the Vault
sh -c "$(curl -fsLS https://get.chezmoi.io/lb)" -- init https://github.com/HunterretnuH/Vault.git

# 2. Apply everything
~/.local/bin/chezmoi apply
```

`init` asks you:

1. **Machine type**: a folder name from `machines/`, for example `work_mac`.
2. **Decrypt secrets?**: say `false` to skip encrypted files.
3. **Passphrase**: only if you said yes.

After that:

- Restore personal data, if needed. See [Data backup](docs/concepts.md#data-backup-mydata).
- Log out and log in again (new shell, nix group).
- macOS: give permissions to AeroSpace, Karabiner and skhd when asked.

## Everyday use

| I want to...                            | Command                         |
| --------------------------------------- | ------------------------------- |
| See what would change                   | `chezmoi diff`                  |
| Apply changes                           | `chezmoi apply`                 |
| Apply, but skip system files (`/`)      | `NO_ROOTMOI=1 chezmoi apply`    |
| Edit a managed file                     | `chezmoi edit ~/.bashrc.common` |
| Save local changes back to the repo     | `chezmoi re-add`                |
| Start managing a new file               | `chezmoi add ~/.config/foo`     |
| Pull from git and apply                 | `chezmoi update`                |
| Open a shell in the repo                | `chezmoi cd`                    |
| Reload `features.yaml` after editing it | `chezmoi init`                  |

## Repo map

```text
.
├── home/       files for ~       (chezmoi source dir, set in .chezmoiroot)
├── root/       files for /       (Linux only, applied by "rootmoi")
├── machines/   one folder per machine: features.yaml + extra scripts
├── scripts/    install scripts, run when a feature needs them
├── data/       MyData.sh: backup and restore of personal data
├── archive/    old configs, kept for reference (never deployed)
├── dev/        notes: TODO list, test commands
└── docs/       documentation
```

## Documentation

Read in this order, from the big picture down to the details:

1. [Architecture](docs/architecture.md): how the pieces fit together.
2. [Concepts](docs/concepts.md): each building block explained, plus common tasks.

## Credits

- `rootmoi` and the scripts library come from [felipecrs/dotfiles](https://github.com/felipecrs/dotfiles).
