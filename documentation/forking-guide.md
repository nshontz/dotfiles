# Forking This Repo

This guide is for anyone who wants to use this dotfiles setup as a starting point for their own. The structure is intentionally general — most of the config is immediately usable, but a handful of things are personal and need to be swapped out.

## What to change

| Item | Where | What to do |
|------|-------|-----------|
| History submodule | `.gitmodules` | Replace with your own private repo (see below) |
| Git identity | `git/gitconfig.symlink` | Update name and email, or leave blank and use `~/.gitconfig.local` |
| Brewfile | `Brewfile` | Remove packages you don't need; add your own |
| New machine guide | `documentation/new-machine-setup.md` | Rewrite the personal sections for your own stack |
| macOS preferences | `macos.sh` | Review and adjust to your taste |

Everything else — shell config, aliases, tmux bindings, git aliases, the install script — works as-is and can be adopted without changes.

---

## Step 1: Fork and clone

Fork this repo on GitHub, then clone your fork:

```bash
git clone git@github.com:yourusername/dotfiles.git ~/dotfiles
cd ~/dotfiles
```

## Step 2: Set up your private history submodule

Shell history may contain passwords, tokens, and server addresses. The `history/` directory is a private git submodule for exactly this reason.

### 2a. Create a private repo on GitHub

Create a new **private** repository — call it `dotfiles-history` or anything you like. You can leave it completely empty; the first shell exit will populate it.

### 2b. Replace the existing submodule

Remove the existing submodule entry (which points at the original owner's private repo) and add your own:

```bash
cd ~/dotfiles

# Remove the old submodule completely
git submodule deinit history
git rm history
rm -rf .git/modules/history

# Add your own private history repo
git submodule add git@github.com:yourusername/dotfiles-history.git history

# Commit the change
git commit -m "replace history submodule with own private repo"
git push
```

### 2c. Add a README to your history repo (optional but recommended)

If you want to document the purpose of the private repo for your own reference, copy the README from `history/README.md` and update the links to point at your fork.

---

## Step 3: Set your git identity

`git/gitconfig.symlink` contains the original author's name and email. If you do not override this, your commits will use that identity. You must do one of the following:

**Option A (recommended):** Create `~/.gitconfig.local` with your identity. This file is gitignored and is included automatically by `~/.gitconfig`:

```bash
cp ~/dotfiles/git/gitconfig.local.example ~/.gitconfig.local
# then edit ~/.gitconfig.local
```

```ini
[user]
    name = Your Name
    email = you@example.com
```

**Option B:** Edit `git/gitconfig.symlink` directly and commit the change to your fork.

See `git/gitconfig.local.example` for the full template including credential helper and proxy examples.

---

## Step 4: Trim the Brewfile

The Brewfile reflects the original author's stack (PHP/Laravel, Azure, SQL Server, Android, etc.). Remove what you don't need before running `install.sh`, or let it run and clean up afterward:

```bash
# See what the Brewfile would install that isn't already present
brew bundle check --file=~/dotfiles/Brewfile

# After trimming, sync the Brewfile to match what you actually have installed
brew bundle dump --force --file=~/dotfiles/Brewfile
```

---

## Step 5: Run install.sh

```bash
bash ~/dotfiles/install.sh
```

This will:
- Initialize git submodules (including your private history repo)
- Symlink all `*.symlink` files into `$HOME`
- Symlink files in `claude/` into `~/.claude/`
- Run `brew bundle install` (macOS only)

See `documentation/new-machine-setup.md` for the full new-machine sequence.

---

## How the history syncing works

Once installed, history is fully automatic. On every shell exit, a background process:

1. `cd`s into `~/dotfiles/history`
2. Stages the `$(hostname)_history` file
3. Skips the commit if nothing changed
4. Commits and pushes to your private history repo

The first time you open a terminal on a new machine, a `$(hostname)_history` file is created automatically. It will be tracked in your private repo from the first shell exit onward.

To verify everything is working after setup:

```bash
dotfiles-check
```

---

## Adding your own dotfiles

1. Create a file with a `.symlink` extension anywhere in the repo (the installer searches recursively).
2. Run `bash install.sh`.

The symlink is created at `~/.<filename>` — `shell/zshrc.symlink` becomes `~/.zshrc`.
