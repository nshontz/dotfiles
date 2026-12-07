# Dotfiles

Personal dotfiles for macOS (primary) and Ubuntu/Linux. Uses a symlink-based system to manage shell, git, terminal, and editor configuration.

## Installation

```bash
git clone git@github.com:nshontz/dotfiles.git ~/dotfiles
cd ~/dotfiles
bash install.sh
```

The script initializes git submodules, symlinks all `*.symlink` files into `$HOME`, symlinks files in `claude/` into `~/.claude/`, and runs `brew bundle install` automatically on macOS. It prompts interactively on conflicts (skip, overwrite, or backup). If brew fails, it prints the retry command and continues rather than aborting.

Set zsh as the default shell if needed:

```bash
chsh -s $(which zsh)
```

After installing, apply macOS system preferences:

```bash
bash ~/dotfiles/macos.sh
```

See `documentation/new-machine-setup.md` for the full new machine sequence including Herd/PHP setup.

## Repository Structure

```
dotfiles/
├── install.sh            # Symlink installer (also runs brew bundle)
├── macos.sh              # macOS system preferences
├── Brewfile              # Homebrew package manifest
├── shell/                # zshrc, bashrc, aliases, inputrc, zshrc.local.example
├── git/                  # gitconfig, gitignore_global, git-score.php, gitconfig.local.example
├── ssh/                  # config.example (SSH config template)
├── terminal/             # tmux.conf, Xresources, xsession
├── jetbrains/            # Settings exports (reference; synced via JetBrains Settings Sync)
├── claude/               # Files symlinked into ~/.claude/
├── commands/             # Custom executables on PATH
├── documentation/        # Setup guides and decision records
├── history/              # Per-hostname shell history (private submodule: nshontz/dotfiles-history)
├── sunsetted/            # Retired scripts kept for reference
└── oh-my-zsh.symlink/    # Git submodule
```

### Symlink convention

Files ending in `.symlink` are linked to `$HOME` with a dot prefix — `shell/zshrc.symlink` becomes `~/.zshrc`. The installer searches recursively, so `.symlink` files can live in any subdirectory.

Files in `claude/` are linked one level into `~/.claude/` instead of directly into `$HOME`.

## Shell

- **Theme:** gallifrey (oh-my-zsh)
- **Mode:** vi keybindings throughout (zsh, bash, readline, tmux)
- **Plugins:** git, compleat, laravel5

### History syncing

`HISTFILE` points to `history/$(hostname)_history`. On shell exit (`zshexit` hook), the history file is committed and pushed in a background process, keeping history synced across machines via git. Duplicate commands are suppressed (`HIST_IGNORE_ALL_DUPS`), and history is capped at 100,000 lines.

`history/` is a private git submodule kept separate from this public repo because shell history may contain sensitive data. It is initialized automatically by `install.sh` if SSH access is available; if not, `install.sh` prints the command to initialize it once SSH is configured. If you are forking this repo, you will replace this submodule with your own — see `documentation/forking-guide.md`.

### Aliases (`shell/aliases.symlink`)

| Alias | Command |
|-------|---------|
| `ll` | `ls -lh` |
| `q` | `exit` |
| `ducks` | `du -cks * \| sort -rn \| head` — largest dirs |
| `gitMirrorBranch` | Prune local branches deleted from remote |

## Git (`git/`)

### Custom aliases

| Alias | Description |
|-------|-------------|
| `git ls` | Graph log with relative dates |
| `git la` | Same, all branches |
| `git ll` | Log with diffstat |
| `git st` | Short status |
| `git dr <sha>` | Diff for a single commit |
| `git cane` | Amend without editing message |
| `git score` | Contribution stats via `git-score.php` |
| `git accept-ours` | Resolve conflicts keeping current branch |
| `git accept-theirs` | Resolve conflicts keeping incoming branch |
| `git change-commits` | Rewrite commit metadata via filter-branch |

### Behavior

- Push creates remote branch automatically (`autoSetupRemote`)
- Pull always creates a merge commit (no fast-forward, no rebase)
- Merge: no fast-forward

## Tmux (`terminal/tmux.conf.symlink`)

- **Prefix:** `Ctrl+s`
- **Split below:** `prefix j`
- **Split right:** `prefix l`
- **Kill other panes:** `prefix o`
- **Cycle panes:** `prefix Ctrl+s`
- **Reload config:** `prefix r`
- **Clipboard:** `Ctrl+c` copies to system clipboard (pbcopy on macOS, xclip on Linux)

## Custom Commands (`commands/`)

All scripts in `commands/` are on `$PATH` via `zshrc`.

| Command | Description |
|---------|-------------|
| `pulse2branch <id> "Title"` | Create a git branch from a Jira/Pulse issue ID (9-10 digit or `PROJ-123` format) |
| `whatismmyip` | Print local interface IPs and public IP |
| `spin_image` | Create rotation frames from an image (macOS only, uses `sips`) |
| `dotfiles-check` | Health check: symlinks, local config files, Brewfile drift, repo sync status |

## Forking

Want to use this as a starting point for your own dotfiles? Five things need to change: the history submodule, git identity, Brewfile, `macos.sh` preferences, and the new-machine guide. Everything else works as-is.

See `documentation/forking-guide.md` for step-by-step instructions, including how to replace the `history/` submodule with your own private repo.

## Adding New Dotfiles

1. Create a file with a `.symlink` extension in the appropriate subdirectory.
2. Run `bash install.sh`.

The symlink will be created at `~/.<filename>` (without the `.symlink` extension).

## Keeping Brewfile Current

`brew bundle install` runs automatically as part of `install.sh`. To update the Brewfile after installing new packages manually:

```bash
brew bundle dump --force --file=~/dotfiles/Brewfile
```

## Updating Submodules

```bash
git submodule update --init --recursive
```
