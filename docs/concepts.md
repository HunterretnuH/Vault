# Concepts

Each building block, explained in short. Read [Architecture](architecture.md) first for the big picture.

- [Machine](#machine)
- [Feature](#feature)
- [Package definitions](#package-definitions)
- [Templates and partials](#templates-and-partials)
- [File name prefixes](#file-name-prefixes)
- [Ignore rules](#ignore-rules)
- [Scripts](#scripts)
- [Secrets](#secrets)
- [Rootmoi: system files](#rootmoi-system-files)
- [Hooks: saving app settings](#hooks-saving-app-settings)
- [Bash config layers](#bash-config-layers)
- [Nix](#nix)
- [Data backup (MyData)](#data-backup-mydata)
- [Archive and dev](#archive-and-dev)
- [Common tasks](#common-tasks)

---

## Machine

A **machine** is a named profile, for example `work_mac`.

- **Lives in:** `machines/NAME/`
- **Chosen:** once, at `chezmoi init`
- **Saved in:** `~/.config/chezmoi/chezmoi.yaml` as `machine: work_mac`

```text
machines/work_mac/
├── features.yaml   required: which features are on
└── scripts/        optional: setup scripts only for this machine
```

Templates can use the name as `.machine`. Example from `home/dot_gitconfig.tmpl`:

```gotemplate
{{- if eq .machine "home_notebook" -}}
{{-     include ".gitconfig.home" -}}
{{- end -}}
```

> [!TIP]
> To share scripts between machines, use symlinks. `machines/work_mac_vm/scripts/*` point to `work_mac`.

---

## Feature

A **feature** is an on/off switch for one thing: a tool, an app, a script or a NAS share.

```yaml
# machines/work_mac/features.yaml
kitty     : true
i3        : false
aerospace : true
```

One feature can control three things:

```mermaid
flowchart LR
    F["feature"] --> P["Packages to install<br/>packages_definitions.yaml"]
    F --> C["Config files to deploy<br/>.chezmoiignore"]
    F --> T["Lines inside templates<br/>*.tmpl"]
```

Groups inside `features.yaml`:

| Group                         | Examples                     | Meaning                              |
| ----------------------------- | ---------------------------- | ------------------------------------ |
| Main                          | `nix`, `i3`, `terminal_base` | Core tools and desktops              |
| GUI programs                  | `kitty`, `keepassxc`         | Apps                                 |
| Included in compound features | `git`, `nvim`, `yazi`        | Parts of a bigger feature, see below |
| Scripts                       | `fonts`, `vscode`            | Mostly one-time setup scripts        |
| Samba shares                  | `smb_share_nas_*`            | NAS mounts (Linux)                   |
| Custom machine packages       | `home_notebook`, `work_mac`  | Extra packages for one machine       |

**Compound features:** `terminal_base` already installs neovim, yazi, starship and more.
The small switches (`nvim`, `yazi`, ...) still decide if their config files are deployed.

Rules:

- A feature that is **missing** from `features.yaml` counts as **off**.
- Keep the same list of keys in every `features.yaml`. It makes machines easy to compare.

---

## Package definitions

**File:** `home/dot_config/chezmoi/packages_definitions.yaml`

It maps each feature to packages, per package manager.

```yaml
kitty:
    nix: [ kitty ]
python:
    apt:  [ python3, python3-pip, python3-venv ]
    brew: [ python3 ]
vscode:
    brew:   [ --cask visual-studio-code ]
    script: [ install_vscode.sh ]
```

| Key      | Value                         | Used when          |
| -------- | ----------------------------- | ------------------ |
| `nix`    | nixpkgs name                  | always             |
| `apt`    | apt package                   | `apt` is found     |
| `brew`   | brew formula, or `--cask app` | `apt` is not found |
| `script` | file name in `scripts/`       | always             |

chezmoi turns these into lists on the machine (duplicates removed):

| List on the machine                     | Made from template                                 |
| --------------------------------------- | -------------------------------------------------- |
| `~/.config/chezmoi/packages_apt.txt`    | `home/dot_config/chezmoi/packages_apt.txt.tmpl`    |
| `~/.config/chezmoi/packages_brew.txt`   | `home/dot_config/chezmoi/packages_brew.txt.tmpl`   |
| `~/.config/chezmoi/packages_script.txt` | `home/dot_config/chezmoi/packages_script.txt.tmpl` |
| `~/.config/nix/packages.nix`            | `home/dot_config/nix/packages.nix.tmpl`            |

> [!TIP]
> To see what a machine will install, open these files, or run `chezmoi cat ~/.config/nix/packages.nix`.

---

## Templates and partials

**Template** = a file whose name ends in `.tmpl`. chezmoi fills it in before writing it.
It uses [Go templates](https://www.chezmoi.io/user-guide/templating/).

Data you can use:

| Variable                                      | Example           | Comes from      |
| --------------------------------------------- | ----------------- | --------------- |
| `.machine`                                    | `work_mac`        | `chezmoi init`  |
| `index .features "kitty"`                     | `true`            | `features.yaml` |
| `.chezmoi.os`                                 | `linux`, `darwin` | chezmoi         |
| `.chezmoi.homeDir`, `.chezmoi.sourceDir`, ... | `/home/me`        | chezmoi         |

**Partial** = a file in `home/` whose name starts with `.`, for example `.bashrc.config.work`.

- chezmoi does **not** deploy it.
- Templates pull it in with `include`.

```text
home/dot_gitconfig.tmpl            → becomes ~/.gitconfig
  ├─ include ".gitconfig.home"       home_notebook
  ├─ include ".gitconfig.work"       work_vm, work_wsl
  └─ include ".gitconfig.work_mac"   work_mac, work_mac_vm
```

Shared code for templates lives in `home/.chezmoitemplates/`.
Example: `scripts-library.sh` has log helpers and a `sudo` wrapper.

> [!TIP]
> Test a template: `chezmoi execute-template < some_file.tmpl`, or see the result: `chezmoi cat ~/.gitconfig`.

---

## File name prefixes

chezmoi stores file settings in the file name:

| In the repo                     | On the machine                                    |
| ------------------------------- | ------------------------------------------------- |
| `dot_bashrc.common`             | `~/.bashrc.common`                                |
| `private_dot_ssh/`              | `~/.ssh/`, only the owner can read it             |
| `executable_rootmoi.tmpl`       | `~/.local/bin/rootmoi`, executable, from template |
| `encrypted_private_..._key.asc` | the decrypted file                                |
| `empty_dot_hushlogin`           | `~/.hushlogin`, kept even though it is empty      |
| `readonly_flavor.toml`          | a read-only file                                  |

Full list: [chezmoi source state attributes](https://www.chezmoi.io/reference/source-state-attributes/).

---

## Ignore rules

Config files are deployed only when their feature is on.
Each config folder has its own `.chezmoiignore`. Example, `home/dot_config/kitty/.chezmoiignore`:

```gotemplate
{{ if not (index .features "kitty") }}
**
{{ end }}
```

It means: "if kitty is off, ignore everything in this folder".

- Single files are gated in `home/.chezmoiignore`. Example: `.bash_profile` only on macOS.
- Some rules check the OS instead: `{{ if not (eq .chezmoi.os "darwin") }}`.
- `root/` uses the same idea, for example `root/etc/systemd/system/.chezmoiignore`.

---

## Scripts

There are three places for scripts:

| Where                    | Who runs it                                | Use it for                            |
| ------------------------ | ------------------------------------------ | ------------------------------------- |
| `home/.chezmoiscripts/`  | chezmoi itself                             | The main apply steps ([order][apply]) |
| `scripts/`               | step 5, if a feature lists it in `script:` | Feature setup: fonts, VSCode, daemons |
| `machines/NAME/scripts/` | step 6, all files, A → Z                   | Setup for one machine only            |

[apply]: architecture.md#every-time-chezmoi-apply

Script types, set by the name prefix:

| Prefix          | Runs                                         |
| --------------- | -------------------------------------------- |
| `run_once_`     | once per machine                             |
| `run_onchange_` | again only when the script's content changes |
| `run_after_`    | after all files are written                  |

**The "on change" trick:** the script writes a hash of its input list into a comment.
When the list changes, the hash changes, so the script content changes and chezmoi runs it again.

```bash
# Manifest Hash: {{ includeTemplate "dot_config/chezmoi/packages_apt.txt.tmpl" . | sha256sum }}
```

Rules for scripts in `scripts/` and `machines/*/scripts/`:

- They must be **safe to run again**. They can run more than once.
- `.tmpl` scripts are filled in first (`chezmoi execute-template`).
- Each one runs in its own subshell. If it fails, you get a warning and apply goes on.
- Start a name with `z_` to make it run last.

---

## Secrets

- Encrypted with **GPG, symmetric**: one passphrase, no key pair.
- Stored in the repo as `encrypted_*.asc`. Today: the GitHub SSH key in `home/private_dot_ssh/`.
- `chezmoi init` asks **"Decrypt secrets?"**:

```mermaid
flowchart LR
    Q{"Decrypt secrets?"} -->|no| N["Encrypted files are skipped<br/>apply.exclude: encrypted"]
    Q -->|yes| Y["Ask passphrase<br/>save it in ~/.config/chezmoi/chezmoi.yaml"]
    Y --> D["Encrypted files are decrypted on apply"]
```

- Add a new secret: `chezmoi add --encrypt ~/.ssh/my_key`. This needs "Decrypt secrets" set to yes.

> [!NOTE]
> The passphrase is saved as plain text in the local chezmoi config, on that machine only.

---

## Rootmoi: system files

chezmoi manages `~`. For files in `/` (like `/etc`) there is **rootmoi**:
a second chezmoi, run as root, with its own config and state. **Linux only.**

```mermaid
flowchart LR
    A["chezmoi apply"] --> S["run_after_10-run-rootmoi"]
    S --> W["~/.local/bin/rootmoi"]
    W -->|sudo| C["chezmoi<br/>--config rootmoi.yaml"]
    C -->|"source: root/"| D["/"]
```

- **Config:** `~/.config/chezmoi/rootmoi.yaml`, made from `home/dot_config/chezmoi/rootmoi.yaml.tmpl`.
  Source is `root/`, target is `/`.
- **Same data** as the normal chezmoi (machine, features), so the same template and ignore rules work.
- **Own state:** `~/.config/chezmoi/rootmoistate.boltdb`.
- After apply, a root script gives the config and cache files back to your user.
- `root/.chezmoitemplates` and `root/.hooks_helpers` are symlinks to the `home/` ones.

| Command                      | Does                       |
| ---------------------------- | -------------------------- |
| `NO_ROOTMOI=1 chezmoi apply` | Apply without system files |
| `rootmoi diff`               | Show system file changes   |
| `rootmoi apply`              | Apply only system files    |

What is in `root/`:

| Path                                    | What                                         | Gated by      |
| --------------------------------------- | -------------------------------------------- | ------------- |
| `etc/systemd/system/mnt-Remote-NAS-*`   | NAS automounts, need the WireGuard interface | `smb_share_*` |
| `etc/interception/` + `udevmon.service` | Caps Lock: tap = Esc, hold = Ctrl            | always        |
| `etc/locale.conf`                       | English language, Polish formats             | always        |
| `etc/wsl.conf`                          | WSL boot settings                            | `work_wsl`    |

---

## Hooks: saving app settings

Some settings live inside apps, not in plain files.
A hook exports them to files **before every `chezmoi diff`**. Entry point: `home/.hooks/diff/pre/hooks.sh`.

| What              | Exported to                          | Imported back by                 |
| ----------------- | ------------------------------------ | -------------------------------- |
| VSCode extensions | `~/.config/Code/User/extensions.txt` | `scripts/install_vscode.sh`      |
| macOS shortcuts   | `~/.config/macos_preferences/`       | step 7, `configure_macos` script |

```mermaid
flowchart LR
    APP["App settings<br/>machine A"] -->|"chezmoi diff<br/>(hook exports)"| FILE["File in ~"]
    FILE -->|"chezmoi re-add"| REPO["Repo"]
    REPO -->|"chezmoi apply"| FILE2["File in ~<br/>machine B"]
    FILE2 -->|"install script"| APP2["App settings<br/>machine B"]
```

---

## Bash config layers

```mermaid
flowchart TD
    P["~/.bash_profile<br/>macOS only"] --> B
    B["~/.bashrc<br/>OS default + 1 added line"] --> C["~/.bashrc.config<br/>paths and variables: home / work / default"]
    C --> M["~/.bashrc.common<br/>shared: aliases, functions, starship, fzf"]
    C --> U["~/.bashrc.custom<br/>this machine only"]
```

- `~/.bashrc` is **not** managed. A `run_once` script adds one line to it: `source ~/.bashrc.config`.
- `~/.bashrc.config` and `~/.bashrc.custom` are templates. Each one picks a partial by machine name:

| File               | Partials in `home/`                                   | Fallback                 |
| ------------------ | ----------------------------------------------------- | ------------------------ |
| `~/.bashrc.config` | `.bashrc.config.home`, `.bashrc.config.work`          | `.bashrc.config.default` |
| `~/.bashrc.custom` | `.bashrc.custom.home`, `.bashrc.custom.work_mac`, ... | a comment only           |

---

## Nix

- **Flake:** `~/.config/nix/flake.nix`. Inputs: `nixpkgs-unstable` + `nixGL`.
- **Package list:** `~/.config/nix/packages.nix`, made from features.
- **Install:** all packages go in as one profile entry: `nix profile add ~/.config/nix#default`.
- **Nix itself** is installed by step 4 if it is missing. On Linux it asks: multi-user, single-user or skip.
- **nixGL** lets GL apps from nix (like kitty) run on Linux that is not NixOS.
  The `~/.local/bin/kitty` wrapper uses it.

---

## Data backup (MyData)

Some things must not go into git: big files, private keys, browser profiles.
`data/MyData.sh` packs them into one tar file.

```mermaid
flowchart LR
    OLD["Old machine<br/>~"] -->|"./MyData.sh -i NAME"| TAR["data/machines/NAME/data.tar<br/>(git-ignored)"]
    TAR -->|"copy by hand<br/>USB · NAS"| TAR2["data.tar<br/>new machine"]
    TAR2 -->|"./MyData.sh -e NAME"| NEW["New machine<br/>~"]
```

- `-i` = **import into the Vault**: pack files from `~`.
- `-e` = **export out of the Vault**: unpack files into `~`.
- Run it from the `data/` folder: `cd ~/.local/share/chezmoi/data`.

What to pack is set in `data/machines/NAME/conf.sh`:

```bash
XDG_DESKTOP_DIR=TRUE   # ~/Desktop
SSH=TRUE               # ~/.ssh
SMB=TRUE               # ~/.smb-credentials
WIREGUARD=TRUE         # ~/.wg
FIREFOX=TRUE           # ~/.mozilla
FIREFOX_SNAP=TRUE      # ~/snap/firefox/common/.mozilla
```

> [!WARNING]
> To turn an item off, **delete its line**. Any value, even `FALSE`, counts as on.

For a new machine name, `conf.sh` is created from `data/conf.sh.template`.

---

## Archive and dev

- `archive/`: old configs (i3, sway and Hyprland desktops, the old Neovim config).
  It is outside `home/`, so it is never deployed.
- `dev/todo.md`: the TODO list.
- `dev/podman_containers_test_commands.md`: how to test the Vault in a clean Fedora or Ubuntu container.

---

## Common tasks

### Add a new machine

1. Copy the closest machine: `cp -r machines/terminal_dev machines/my_new`.
2. Edit `machines/my_new/features.yaml`.
3. Optional: add scripts in `machines/my_new/scripts/`.
4. Check the templates that switch on the machine name: `grep -rl '\.machine' home/`.
   Some have a default branch, some don't.
5. Add the new name to the prompt text in `home/.chezmoi.yaml.tmpl`.
6. On the machine: `chezmoi init`, then type `my_new`.

### Add a new tool (feature)

1. Add it to `home/dot_config/chezmoi/packages_definitions.yaml`:

   ```yaml
   foo:
       nix: [ foo ]
   ```

2. Add `foo : true` or `foo : false` to every `machines/*/features.yaml`.
3. If it has config files: `chezmoi add ~/.config/foo`, then create `home/dot_config/foo/.chezmoiignore`:

   ```gotemplate
   {{ if not (index .features "foo") }}
   **
   {{ end }}
   ```

4. Run `chezmoi init` (reload features), then `chezmoi apply`.

### Add a package to an existing feature

1. Edit `packages_definitions.yaml`.
2. Run `chezmoi apply`. The install script sees that its list changed and runs again.

### Add a system file (Linux)

1. Put it under `root/` with its real path: `root/etc/foo.conf` → `/etc/foo.conf`.
2. Optional: gate it with a feature in a `.chezmoiignore` next to it.
3. Run `chezmoi apply` (or only `rootmoi apply`).

### Add a secret

Run `chezmoi add --encrypt ~/.ssh/my_key`.

### Test on a clean system

Follow `dev/podman_containers_test_commands.md`.
