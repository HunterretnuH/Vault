# Architecture

This page starts with the big picture. Each level zooms in a bit more.

- [Level 1: The big picture](#level-1-the-big-picture)
- [Level 2: Building blocks](#level-2-building-blocks)
- [Level 3: What happens on init and apply](#level-3-what-happens-on-init-and-apply)
- [Level 4: How one feature works](#level-4-how-one-feature-works)
- [Linux vs macOS](#linux-vs-macos)

For details on each building block, see [Concepts](concepts.md).

---

## Level 1: The big picture

The Vault has two jobs:

1. **Configs**: set up a machine (dotfiles, packages, settings, secrets). Done by **chezmoi**. Stored in git.
2. **Data**: move personal files between machines. Done by **MyData.sh**. Stored as a tar, **not** in git.

```mermaid
flowchart LR
    subgraph Vault["Vault (git repo)"]
        C["Configs<br/>chezmoi"]
        D["Data<br/>MyData.sh"]
    end
    C -- "dotfiles · packages · settings · secrets" --> PC["Machine"]
    D -- "Desktop · ~/.ssh · Firefox (tar)" --> PC
```

Everything starts with one question: **"Which machine is this?"**

```mermaid
flowchart LR
    Q["Which machine?<br/>e.g. work_mac"] --> F["Its features<br/>kitty: true<br/>i3: false<br/>..."]
    F --> R["Configs + packages + scripts<br/>for this machine"]
```

- You answer it once, on the first `chezmoi init`.
- The answer selects a list of **features** (on/off switches).
- The features decide everything else.

---

## Level 2: Building blocks

### Folders

| Folder      | What is inside                                                | Where it goes      |
| ----------- | ------------------------------------------------------------- | ------------------ |
| `home/`     | User files: dotfiles, templates, chezmoi scripts              | `~`                |
| `root/`     | System files: `/etc`, systemd units                           | `/` (Linux only)   |
| `machines/` | One folder per machine: `features.yaml` + optional `scripts/` | read by chezmoi    |
| `scripts/`  | Install scripts that features can ask for                     | run by chezmoi     |
| `data/`     | Personal data backup tool                                     | you run it by hand |
| `archive/`  | Old configs                                                   | nowhere            |
| `dev/`      | Notes and TODO                                                | nowhere            |

### How they connect

```mermaid
flowchart TB
    subgraph repo["Vault repo"]
        MF["machines/NAME/features.yaml<br/><i>what this machine wants</i>"]
        PD["packages_definitions.yaml<br/><i>feature → packages</i>"]
        H["home/<br/><i>user files</i>"]
        S["scripts/ + machines/NAME/scripts/<br/><i>setup scripts</i>"]
        R["root/<br/><i>system files</i>"]
    end

    MF --> CZ(["chezmoi"])
    PD --> CZ
    H --> CZ
    S --> CZ
    CZ --> HOME["~<br/>home dir"]
    CZ --> PKG["Packages<br/>nix · apt · brew"]
    CZ --> RM(["rootmoi<br/>chezmoi as root"])
    R --> RM
    RM --> SYS["/<br/>system"]
```

`packages_definitions.yaml` lives in `home/dot_config/chezmoi/`.

### Tools

| Tool       | Job                                                                 |
| ---------- | ------------------------------------------------------------------- |
| chezmoi    | Copies files from the repo to `~`, fills in templates, runs scripts |
| rootmoi    | A second chezmoi, run as root, for files in `/`                     |
| nix        | Main package manager: the same packages on every OS                 |
| apt / brew | Packages that work better from the OS package manager               |
| gpg        | Encrypts secrets inside the repo                                    |
| MyData.sh  | Packs and unpacks personal data                                     |

---

## Level 3: What happens on init and apply

### Once per machine: `chezmoi init`

```mermaid
flowchart LR
    I["chezmoi init"] --> A["Ask:<br/>machine?<br/>decrypt secrets?<br/>passphrase?"]
    A --> T["Fill in home/.chezmoi.yaml.tmpl<br/>+ copy in machines/NAME/features.yaml"]
    T --> C["Save<br/>~/.config/chezmoi/chezmoi.yaml"]
```

The saved config holds the machine name, its features and the secrets settings.
All later steps read from it.

> [!NOTE]
>
> - chezmoi asks the questions only once. To answer them again: `chezmoi init --prompt`.
> - Features are **copied** into the config. After you edit `features.yaml`, run `chezmoi init` again.

### Every time: `chezmoi apply`

```mermaid
flowchart TD
    A["chezmoi apply"] --> B["1 · Write files to ~<br/>fill in templates · skip ignored files · decrypt secrets"]
    B --> C["2 · Hook ~/.bashrc (only once)"]
    C --> D["3 · rootmoi: write system files to /<br/>(Linux only)"]
    D --> E["4 · Install packages<br/>apt → brew → nix"]
    E --> F["5 · Run feature scripts<br/>scripts/"]
    F --> G["6 · Run machine scripts<br/>machines/NAME/scripts/"]
    G --> H["7 · Apply macOS settings<br/>(macOS only)"]
```

Steps 2-7 are scripts in `home/.chezmoiscripts/`. The number in the name sets the order.

| Step | Script                                          | Runs        | Does                                        |
| ---- | ----------------------------------------------- | ----------- | ------------------------------------------- |
| 2    | `run_once_20-modify_bashrc`                     | once        | Adds `source ~/.bashrc.config` to `.bashrc` |
| 3    | `run_after_10-run-rootmoi`                      | every apply | Applies `root/` to `/` (Linux only)         |
| 4    | `run_onchange_after_20_install_apt`             | on change   | `apt-get install` from the apt list         |
| 4    | `run_onchange_after_21_install_brew`            | on change   | Installs brew if missing, `brew install`    |
| 4    | `run_onchange_after_22_install_nix`             | on change   | Installs nix if missing, `nix profile add`  |
| 5    | `run_onchange_after_23_install_scripts`         | on change   | Runs `scripts/*` asked for by features      |
| 6    | `run_onchange_after_30_install_machine_scripts` | on change   | Runs all of `machines/NAME/scripts/`        |
| 7    | `run_onchange_after_31_configure_macos`         | on change   | `defaults write` + keyboard shortcuts       |

- **once**: runs one time per machine.
- **every apply**: runs on each `chezmoi apply`.
- **on change**: runs again only when its input changes. Details: [Concepts → Scripts](concepts.md#scripts).

---

## Level 4: How one feature works

Example: `kitty: true` in `machines/work_mac/features.yaml`.

```mermaid
flowchart LR
    F["features.yaml<br/>kitty: true"]
    F --> P["packages_definitions.yaml<br/>kitty → nix: kitty"]
    P --> L["~/.config/nix/packages.nix<br/>pkgs.kitty"]
    L --> I["nix profile add<br/>kitty installed"]
    F --> G["home/dot_config/kitty/.chezmoiignore<br/>kitty is on → keep files"]
    G --> K["~/.config/kitty/<br/>config deployed"]
    F --> W["home/dot_local/bin/.chezmoiignore<br/>kitty is on → keep wrapper"]
    W --> KW["~/.local/bin/kitty<br/>wrapper deployed"]
```

So one feature can control three things:

1. **Packages**: what to install.
2. **Config files**: which folders and files get deployed.
3. **Template content**: lines inside a file that show up only when the feature is on.
   Example: with `vm: true`, the kitty wrapper turns on software rendering.

### From features to installed packages

```mermaid
flowchart LR
    F["Enabled features"] --> D["packages_definitions.yaml"]
    D --> A["packages_apt.txt"] --> A2["apt-get install"]
    D --> B["packages_brew.txt"] --> B2["brew install"]
    D --> N["packages.nix"] --> N2["nix profile add"]
    D --> S["packages_script.txt"] --> S2["run scripts/*"]
```

| List   | Filled when                               |
| ------ | ----------------------------------------- |
| apt    | `apt` exists (Debian, Ubuntu, Pop!_OS)    |
| brew   | `apt` does not exist (macOS, other Linux) |
| nix    | always                                    |
| script | always                                    |

---

## Linux vs macOS

| Topic                 | Linux                                  | macOS                                             |
| --------------------- | -------------------------------------- | ------------------------------------------------- |
| OS packages           | apt (brew if there is no apt)          | brew                                              |
| Cross-OS packages     | nix                                    | nix                                               |
| System files          | rootmoi → `/etc`, systemd              | not used (rootmoi is off)                         |
| OS settings           | files in `root/etc/`                   | `defaults write` script (step 7)                  |
| Window manager        | COSMIC, i3                             | AeroSpace (+ skhd on `work_mac_vm`)               |
| Caps Lock: Esc / Ctrl | interception-tools                     | Karabiner                                         |
| NAS shares            | systemd automount (needs WireGuard up) | mount scripts in `~/.local/scripts/` (`work_mac`) |
| Login shell           | bash                                   | bash from brew (`set_shell_to_bash`)              |

**WSL** (`work_wsl`): the Linux side works like Linux above.
The Windows side (AutoHotkey, PulseAudio, TurboVNC) is set up by hand, see `machines/work_wsl/host_config/`.
