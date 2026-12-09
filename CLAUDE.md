# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

This is a personal dotfiles repository using a symlink-based installation system. Files with the `.symlink` extension are automatically linked to `$HOME` as dotfiles (e.g., `zshrc.symlink` → `~/.zshrc`).

The system is cross-platform compatible and works on both macOS and Ubuntu/Linux.

## Installation and Setup

### Initial Installation
```bash
bash install.sh
```

The install script:
- Initializes the `oh-my-zsh` submodule and attempts to initialize the private `history` submodule (requires SSH access)
- Finds all `*.symlink` files and creates symlinks in `$HOME`
- Handles conflicts interactively (skip, overwrite, or backup)
- Removes broken symlinks
- Configures global gitignore
- Symlinks files from `claude/` into `~/.claude/`
- Links each skill in `agents.symlink/skills/` into `~/.claude/skills/`
- Links `terminal/ghostty/config` to `~/.config/ghostty/config` and moves the unused macOS Ghostty template aside
- Links each `zed/*.json` file to where Zed reads it (see `commands/zed-config-path`); existing files are moved to `*.backup`
- Adds an `Include` for the generated history hosts to `~/.ssh/config` and schedules `history-hosts` weekly
- Runs `brew bundle install` from the Brewfile (macOS only, runs last so a failure doesn't abort the install)

### Migrating a Machine from the Old Repo
`new-repo-setup.sh` moves a machine from the pre-December-2026 repo (now `nshontz/dotfiles-archive`) to this one: it backs up history and local-only files, moves the old checkout to `~/dotfiles-archive`, clones fresh, merges the machine's history into the new `dotfiles-history` repo, and runs `install.sh`. Old checkouts can't pull this repo, so download it directly:
```bash
curl -fsSL https://raw.githubusercontent.com/nshontz/dotfiles/master/new-repo-setup.sh -o /tmp/new-repo-setup.sh && bash /tmp/new-repo-setup.sh
```
On an already-migrated machine it pulls and re-runs `install.sh`.

### After Making Changes
Re-run `install.sh` to update symlinks if you add new `.symlink` files.

## Repository Architecture

### Core Concept: `.symlink` Files
Files ending in `.symlink` are automatically symlinked to the home directory with a dot prefix:
- `gitconfig.symlink` → `~/.gitconfig`
- `zshrc.symlink` → `~/.zshrc`
- `oh-my-zsh.symlink/` → `~/.oh-my-zsh/`

### `claude/` Directory
Files placed in `claude/` are symlinked one level into `~/.claude/` (not to `~/.*`). This is for Claude Code configuration files that live inside the `~/.claude/` directory rather than directly in `$HOME`. Currently tracks:
- `claude/CLAUDE.md` → `~/.claude/CLAUDE.md` (global Claude instructions)

Add future files here (e.g., `settings.json`) using the same pattern; `install.sh` handles the directory automatically.

### `agents.symlink/` Directory (Shared Agent Skills)
Symlinked to `~/.agents`, the shared skills directory used by the `npx skills` CLI (vercel-labs/skills) and read directly by Codex, Cursor, Gemini CLI, and other agents.
- `agents.symlink/skills/<name>/` - Installed skills (committed so every machine matches)
- `agents.symlink/.skill-lock.json` - Source repo and commit for each skill

Because `~/.agents` points into this repo, `npx skills add <repo>` and `npx skills update` write directly here; commit the result. Claude Code reads `~/.claude/skills` instead, so `install.sh` creates `~/.claude/skills/<name> -> ../../.agents/skills/<name>` for each skill. Re-run `install.sh` on other machines after pulling new skills.

### Directory Structure

```
dotfiles/
├── install.sh              # Installation script
├── new-repo-setup.sh       # One-time migration from the old repo layout
├── macos.sh                # macOS system preferences script
├── Brewfile                # Homebrew package manifest (brew bundle install)
├── shell/                  # zshrc, aliases, bashrc, inputrc, zshrc.local.example
├── git/                    # gitconfig, gitignore_global, git-score.php, gitconfig.local.example
├── ssh/                    # config.example (SSH config template)
├── terminal/               # tmux.conf, Xresources, xsession, ghostty/config
├── zed/                    # Zed settings, tasks, debug configs (linked by install.sh)
├── jetbrains/              # XML settings exports, codestyles, _mac laf
├── claude/                 # Files symlinked into ~/.claude/
├── agents.symlink/         # Shared agent skills (~/.agents)
├── commands/               # Custom executables added to PATH
├── documentation/          # Setup guides and decision records
├── history/                # Shell history files per hostname (private submodule: nshontz/dotfiles-history)
├── sunsetted/              # Retired scripts kept for reference
└── oh-my-zsh.symlink/      # Git submodule for oh-my-zsh framework
```

### Key Configuration Files

**Zed (`zed/`):**
- `settings.json` - Editor settings, aligned with PhpStorm (JetBrains keymap, Islands theme, JetBrains Mono, Copilot). `auto_install_extensions` lists the extensions every machine installs; Zed does not add to it when you install from its UI.
- `tasks.json` - Global tasks (`ychapi: debug`, `start`, `run`, `test`).
- `debug.json` - Global debug configs. `.NET: attach to process` attaches netcoredbg (from the `csharp` extension) to a picked PID.
- Only individual files are linked, so Zed's local state (prompts database, etc.) stays out of the repo. `commands/zed-config-path` maps each file to its destination: `~/.config/zed/`, except `debug.json`, which is `~/Library/Application Support/Zed/` on macOS. Add `keymap.json` here and re-run `install.sh` to track keybindings. `dotfiles-check` warns if Zed replaces a link with a plain file.

**Shell (`shell/`):**
- `zshrc.symlink` - Primary zsh config (uses "gallifrey" theme, vi mode, plugins: git, compleat, laravel)
- `bashrc.symlink` - Bash shell configuration
- `aliases.symlink` - Common shell aliases (sourced by zshrc): `ll`, `q`, `ducks`, `gitMirrorBranch`
- `inputrc.symlink` - Readline configuration (vi mode)

**Terminal (`terminal/`):**
- `tmux.conf.symlink` - Tmux config (vi mode, Ctrl+s prefix, custom pane splits)
- `Xresources.symlink` - X11 terminal colors and fonts
- `xsession.symlink` - X11 session initialization
- `ghostty/config` - Ghostty config, linked to `~/.config/ghostty/config` by `install.sh` (common settings listed as comments; Ghostty has no end-of-line comments)

**Git (`git/`):**
- `gitconfig.symlink` - Git aliases and settings
- `gitignore_global.symlink` - Global gitignore patterns
- `git-score.php` - Commit contribution analyzer (called by `git score` alias)

**IDE Settings (`jetbrains/`):**
- XML settings exports (colors, terminal, find, vcs, debugger, etc.) — reference only, synced via JetBrains Settings Sync
- `_mac/laf.xml` - macOS-specific look-and-feel settings
- `codestyles/Default.xml` - Code formatting standards

### Custom Commands

Located in `commands/` (added to PATH in zshrc):

**`pulse2branch`**
Creates git branches from Jira/Pulse issue IDs:
```bash
pulse2branch 1234567890 "Feature title"
# Creates branch: 1234567890-Feature-title
```
Validates: 9-10 digit IDs or ticket format (e.g., `JIRA-123`)

**`spin_image`** (macOS only)
Creates rotating animation frames from an image:
```bash
spin_image imageBase extension spinIncrement width
```
Uses macOS `sips` tool to rotate and crop images. The script will error with a helpful message if run on Linux.

**`ychapi`**
Build, run, debug and test the YCH APIv3 Azure Functions app from any directory:
```bash
ychapi debug   # build, start the host with the .NET worker paused until a debugger attaches
ychapi pid     # PID of the running worker
ychapi help    # all subcommands
```
Uses the git checkout you are in (including worktrees), then `$YCHAPI_ROOT`, then `~/Code/ych-dotnet/APIv3/apiv3`. To debug in Zed, run `ychapi debug`, then the `.NET: attach to process` debug config, and pick `YchApiFunctions.dll` within about 60 seconds.

**`zed-config-path`**
Prints where Zed reads a given config file; used by `install.sh` and `dotfiles-check`.

**`whatismmyip`**
Prints all local interface IPs and the public IP:
```bash
whatismmyip
```

**`dotfiles-check`**
Health check for the local machine state:
```bash
dotfiles-check
```
Checks: broken symlinks, presence of `~/.zshrc.local` / `~/.gitconfig.local` / `~/.ssh/config`, Brewfile drift (installed but untracked packages), and repo sync status with origin.

**`history-hosts`**
Extracts SSH and database hosts from every machine's synced history into the private history repo:
```bash
history-hosts            # pull, regenerate hosts/, commit and push
history-hosts --no-push  # regenerate and commit locally only
```
Writes `history/hosts/ssh_config` (Host blocks with the most recent User/Port/IdentityFile, included at the end of `~/.ssh/config` after `Match all`, so hand-written entries win), `history/hosts/databases.md`, and `history/hosts/hosts.json` (merged state; hosts are never removed). Passwords are stripped from example commands. `install.sh` schedules it weekly (launchd on macOS, cron on Linux); output goes to `~/.cache/history-hosts.log`, and a failed run leaves `~/.cache/history-hosts.failed`, which new shells print.

### Shell History Syncing

The zshrc automatically syncs shell history to the private `history` submodule:
- History stored in `history/$(hostname)_history` (inside the private submodule)
- On shell exit (`zshexit` hook), the sync function `cd`s into `~/dotfiles/history` and commits/pushes directly to the submodule repo
- Skips the commit if nothing changed (no empty commits)
- Enables history sharing across multiple machines
- History capped at 100,000 lines; duplicates suppressed (`HIST_IGNORE_ALL_DUPS`)
- Commits before 2026-12-07 are in the private `nshontz/dotfiles-history-archive` repo

## Important Git Configuration

### Custom Aliases (from gitconfig.symlink)

**Visual logs:**
- `git ls` - Pretty graph log with relative dates
- `git la` - Same as ls, but --all branches
- `git ll` - Log with diffstat

**Shortcuts:**
- `git st` - Status short format
- `git cane` - Commit amend no-edit
- `git score` - Runs `~/dotfiles/git/git-score.php` (analyzes commit contributions)
- `git dr <sha>` - Show diff for a single commit (`sha^..sha`)

**Merge conflict resolution:**
- `git accept-ours [files]` - Accept current branch's changes
- `git accept-theirs [files]` - Accept incoming branch's changes

**History rewriting:**
- `git change-commits VAR OLD NEW [rev-range]` - Rewrite commit metadata (e.g., author email) via `filter-branch`. Use with caution on shared history.

### Git Behavior
- Push: `simple` with `autoSetupRemote` (creates remote branch automatically)
- Pull: `ff = no`, `rebase = false` (always create merge commit)
- Merge: `ff = no`, `commit = no` (no fast-forward, manual commit)
- Diff: `vimdiff` tool, `zebra` color for moved lines

## Development Environment

### Configured Tools
- **Shell:** zsh with oh-my-zsh framework
- **Theme:** gallifrey
- **Editor:** vim
- **Terminal:** tmux with custom bindings
- **Version managers:** NVM, RVM, Volta (for Node.js), pyenv (Python)
- **PHP:** Herd (manages PHP 8.0-8.4)
- **Android:** SDK configured with ANDROID_HOME

### PATH Additions (from zshrc.symlink:41)
Custom scripts in `~/dotfiles/commands` are automatically on PATH.

## Working with IDE Settings

The `.xml` files in the root are JetBrains IDE settings. These files:
- Are managed by IntelliJ/PHPStorm/etc.
- Should be versioned to sync IDE settings across machines
- Include: color schemes, terminal config, debugger settings, database connections

When modifying IDE settings through the GUI, the changes will appear in these XML files.

## Git Submodules

Two submodules (configured in `.gitmodules`):
1. `oh-my-zsh.symlink` - Shell framework (public, `ohmyzsh/ohmyzsh`)
2. `history` - Per-host shell history files (private: `nshontz/dotfiles-history`)

Update submodules:
```bash
git submodule update --init oh-my-zsh.symlink
git submodule update --init history  # requires SSH access to private repo
```

Upgrade oh-my-zsh to its latest commit (its own auto-updater is disabled in zshrc), then commit the new pointer:
```bash
git submodule update --remote oh-my-zsh.symlink
```

## Platform-Specific Notes

**Cross-platform compatibility:**
- `tmux.conf.symlink` automatically detects OS for clipboard operations (pbcopy/xclip)
- `aliases.symlink` detects whether to use `ack` or `ack-grep`
- `spin_image` command only works on macOS (requires `sips`)

**macOS-specific paths in zshrc:**
- Herd PHP manager configuration (PHP 8.0-8.4)
- Homebrew paths
- These won't cause errors on Linux; they're simply ignored if paths don't exist

**Linux-specific:**
- `Xresources.symlink` and `xsession.symlink` are X11-specific (not used on macOS)
- Requires `xclip` for tmux clipboard integration

## Notes on File Modifications

**When adding new dotfiles:**
1. Create file with `.symlink` extension in repository root
2. Run `install.sh` to create the symlink
3. The symlink will be `~/.<filename>` (without .symlink extension)

**When making cross-platform changes:**
- Use platform detection: `if [[ "$OSTYPE" == "darwin"* ]]` for macOS
- Or command detection: `if command -v pbcopy &> /dev/null`
