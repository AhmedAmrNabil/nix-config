# GitHub Copilot Commit Message Guidelines

You are an expert Git commit assistant for this NixOS Flake & Home Manager dotfiles repository. When generating commit messages, strictly follow the Conventional Commits specification tailored for this repository.

---

## 1. Format Specification

```text
<type>(<scope>): <imperative summary>

[optional body explaining why, what changed, or non-obvious details]
```

### Formatting Rules
- **Header Length**: Maximum 72 characters.
- **Letter Case**: All lowercase for `<type>` and `<scope>`. Summary starts with a lowercase letter or proper noun.
- **Mood**: Use imperative, present tense: `"add"`, `"update"`, `"fix"`, `"remove"`, `"refactor"` (never `"added"`, `"updates"`, or `"fixing"`).
- **No Punctuation**: Do not end the header line with a period (`.`).
- **Body**: Use bullet points if multiple distinct files/actions are involved.

---

## 2. Commit Types

| Type | Purpose | Example |
| :--- | :--- | :--- |
| `feat` | New packages, modules, hosts, hardware configs, or user features | `feat(edge): add custom flags policy module` |
| `fix` | Bug fixes, hash mismatches, broken options, or driver workarounds | `fix(iso): use linuxPackages_latest to avoid eol kernel` |
| `refactor` | Structural reorganization, file consolidation, or deduplication | `refactor(desktop): merge configuration into default and hardware` |
| `chore` | Flake input updates, general maintenance, cleanup, dead code removal | `chore(flake): update flake.lock inputs` |
| `perf` | Boot optimizations, cache improvements, or performance tweaks | `perf(system): disable modemmanager to speed up boot` |
| `style` | Formatting, indentation, comments, or purely cosmetic changes | `style(zsh): align syntax highlighting colors with catppuccin` |
| `docs` | Documentation, README, or internal notes | `docs: document cachix binary cache usage` |

---

## 3. Scope Resolution Rules

Always select the most specific scope matching the changed files:

### A. Host Scope
Use when changes are confined to a specific machine under `modules/hosts/<host>/`:
- `desktop`: `modules/hosts/desktop/`
- `laptop`: `modules/hosts/laptop/`
- `wsl`: `modules/hosts/wsl/`
- `daedalus`: `modules/hosts/daedalus/`
- `iso`: `modules/hosts/iso/`
- `hosts`: Multiple hosts simultaneously or `modules/systems.nix`

### B. Module & App Scope
Use when changes target a module under `modules/apps/`, `modules/services/`, `modules/system/`, or `modules/de/`:
- **Apps**: `edge`, `vscode`, `zsh`, `fish`, `bash`, `foot`, `alacritty`, `yazi`, `rofi`, `spotify`, `nh`, `distrobox`, `scrcpy`, `obs`, `starship`, `git`, `micro`, `eza`, `btop`
- **Services**: `docker`, `podman`, `tailscale`, `virt-manager`, `v4l2loopback`
- **System**: `boot`, `kernel`, `audio`, `fonts`, `nix`, `nix-ld`, `nvidia`, `users`, `ddcci`
- **Desktop Environments**: `kde`, `hyprland`

### C. Custom Packages Scope
Use when editing derivations under `packages/<package>/`:
- `pkg/<name>` or `<package-name>`: e.g., `obsidian`, `claude-desktop`, `a52sxq-kernel`, `prismlauncher`, `packet-tracer`, `notion-app`, `freetoken`, `lito`

### D. Repository Infrastructure Scope
- `flake`: Changes to `flake.nix`, `flake.lock`, or top-level inputs
- `overlay`: Changes to `overlays/` or `modules/overlays.nix`

---

## 4. Multi-File & Ambiguity Rules

1. **Host-Specific vs Component Module**:
   - If editing `modules/apps/microsoft-edge/default.nix` → use `(edge)`.
   - If importing Edge into `modules/hosts/desktop/default.nix` → use `(desktop)`.
2. **Reorganizing Multiple Hosts**:
   - Use `refactor(hosts): ...` or `feat(hosts): ...`.
3. **Flake Updates with Nixpkgs Alignment**:
   - Use `chore(flake): align nixpkgs-unstable to follow nixpkgs`.

---

## 5. Examples

```text
feat(desktop): add notion-app to home packages
fix(iso): switch to linuxPackages_latest to resolve eol kernel error
refactor(hosts): consolidate host configs into default.nix and hardware.nix
feat(edge): create dual system and home manager module
feat(boot): add reboot-to-windows desktop shortcut and alias
chore(flake): lock plasma-manager home-manager to follows
style(zsh): add catppuccin syntax highlighting palette
fix(overlays): compose overlays sequentially with lib.composeManyExtensions
chore(desktop): remove duplicate edge package from home.packages
feat(laptop): enable create_ap wifi hotspot service   
```
