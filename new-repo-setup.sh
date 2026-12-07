#!/bin/bash
# Move a machine onto the December 2026 dotfiles layout:
#   - nshontz/dotfiles is a fresh public repo (old one: nshontz/dotfiles-archive)
#   - history/ is the private nshontz/dotfiles-history submodule, also fresh
#     (old one: nshontz/dotfiles-history-archive)
#
# Old checkouts can't `git pull` the new repo (unrelated history), so on a
# machine that hasn't migrated yet, download and run this directly:
#
#   curl -fsSL https://raw.githubusercontent.com/nshontz/dotfiles/master/new-repo-setup.sh -o /tmp/new-repo-setup.sh
#   bash /tmp/new-repo-setup.sh
#
# On a machine already on the new repo it just updates: cd ~/dotfiles && git pull && ./new-repo-setup.sh
#
# Close other terminal windows first: a shell left open during the swap can
# overwrite its history file when it exits.

set -euo pipefail

DOTFILES="$HOME/dotfiles"
NEW_REPO="git@github.com:nshontz/dotfiles.git"
HISTORY_REPO="git@github.com:nshontz/dotfiles-history.git"
ARCHIVE_REPO="git@github.com:nshontz/dotfiles-archive.git"
NEW_ROOT_COMMIT="5a5fbcbc68b6d269a0f7034aa8997f1c1e151eb7"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$HOME/dotfiles-migration-$STAMP"

info () { printf "  [ \033[00;34m..\033[0m ] %s\n" "$1"; }
success () { printf "  [ \033[00;32mOK\033[0m ] %s\n" "$1"; }
warn () { printf "  [ \033[0;33m!!\033[0m ] %s\n" "$1"; }
fail () { printf "  [\033[0;31mFAIL\033[0m] %s\n" "$1" >&2; exit 1; }
trap 'fail "stopped at line $LINENO. Backups (if made) are in $BACKUP"' ERR

# --- Preflight -------------------------------------------------------------

command -v git >/dev/null || fail "git is not installed"
command -v python3 >/dev/null || fail "python3 is not installed (needed to merge history files)"

other_shells=$( (pgrep -x zsh 2>/dev/null || true) | wc -l | tr -d ' ')
if [ "$other_shells" -gt 2 ]; then
  warn "$other_shells zsh processes are running. Close other terminal windows and tabs so none of them overwrite history during the swap."
  read -r -p "  Continue anyway? [y/N] " answer </dev/tty
  [[ "$answer" =~ ^[Yy]$ ]] || exit 1
fi

# The personal key must reach nshontz repos. If plain github.com picks another
# account's key, route nshontz/ through the github.com-nms alias instead.
if git ls-remote "$HISTORY_REPO" HEAD >/dev/null 2>&1; then
  success "SSH access to nshontz repos"
elif git ls-remote "git@github.com-nms:nshontz/dotfiles-history.git" HEAD >/dev/null 2>&1; then
  touch "$HOME/.gitconfig.local"
  git config -f "$HOME/.gitconfig.local" url."git@github.com-nms:nshontz/".insteadOf "git@github.com:nshontz/"
  success "routed git@github.com:nshontz/ through github.com-nms in ~/.gitconfig.local"
else
  fail "no SSH access to nshontz/dotfiles-history. Add the personal key to ~/.ssh/config as Host github.com-nms (see ssh/config.example), then re-run."
fi

# --- Already on the new repo: update and re-run install ----------------------

if [ -d "$DOTFILES/.git" ] && git -C "$DOTFILES" cat-file -e "$NEW_ROOT_COMMIT" 2>/dev/null \
   && git -C "$DOTFILES" merge-base --is-ancestor "$NEW_ROOT_COMMIT" HEAD 2>/dev/null; then
  info "$DOTFILES is already on the new repo; updating"
  git -C "$DOTFILES" pull --ff-only -q
  git -C "$DOTFILES" submodule sync -q
  git -C "$DOTFILES" submodule update --init -q oh-my-zsh.symlink
  if [ -d "$DOTFILES/history/.git" ] || [ -f "$DOTFILES/history/.git" ]; then
    if ! git -C "$DOTFILES/history" cat-file -e d0a32f4bc0d1e9d0214aabf824d3fadc51a15141 2>/dev/null; then
      fail "history/ still points at the old history repo. Move it aside, then run: git -C $DOTFILES submodule update --init history"
    fi
  fi
  bash "$DOTFILES/install.sh"
  success "up to date"
  exit 0
fi

# --- Old checkout: back up, archive, re-clone ------------------------------

mkdir -p "$BACKUP/history"
if [ -d "$DOTFILES" ]; then
  info "backing up history and local-only files to $BACKUP"
  cp -p "$DOTFILES"/history/*_history "$BACKUP/history/" 2>/dev/null || warn "no history files found in $DOTFILES/history"
  for local_path in shell/zshrc.local jetbrains sunsetted .claude/settings.local.json; do
    if [ -e "$DOTFILES/$local_path" ]; then
      mkdir -p "$BACKUP/local/$(dirname "$local_path")"
      cp -Rp "$DOTFILES/$local_path" "$BACKUP/local/$local_path"
    fi
  done

  # Stop the old checkout's shell-exit sync from pulling or pushing the new repo
  if [ -d "$DOTFILES/.git" ]; then
    git -C "$DOTFILES" remote set-url origin "$ARCHIVE_REPO" 2>/dev/null || true
  fi
  if [ -e "$DOTFILES/history/.git" ]; then
    git -C "$DOTFILES/history" remote set-url origin "git@github.com:nshontz/dotfiles-history-archive.git" 2>/dev/null || true
  fi

  archive_dir="$HOME/dotfiles-archive"
  [ -e "$archive_dir" ] && archive_dir="$HOME/dotfiles-archive-$STAMP"
  mv "$DOTFILES" "$archive_dir"
  success "moved old checkout to $archive_dir"
fi

info "cloning $NEW_REPO"
git clone -q --recurse-submodules "$NEW_REPO" "$DOTFILES"
git -C "$DOTFILES/history" checkout -q main
success "cloned to $DOTFILES"

# --- Merge this machine's history into the new history repo ----------------

if compgen -G "$BACKUP/history/*_history" >/dev/null; then
  info "merging backed-up history into $DOTFILES/history"
  python3 -I - "$BACKUP/history" "$DOTFILES/history" <<'PYTHON'
import sys
from pathlib import Path

backup_dir, history_dir = Path(sys.argv[1]), Path(sys.argv[2])
for backup_file in sorted(backup_dir.glob("*_history")):
    if backup_file.name == "_history":
        continue
    target = history_dir / backup_file.name
    old_text = backup_file.read_bytes()
    if not target.exists():
        target.write_bytes(old_text)
        print(f"    added {backup_file.name}")
        continue
    new_text = target.read_bytes()
    # zsh extended history: each entry starts with ": <timestamp>:<duration>;"
    new_entries = set(new_text.split(b"\n: "))
    missing = [entry for entry in old_text.split(b"\n: ") if entry and entry not in new_entries]
    if missing:
        merged = new_text if new_text.endswith(b"\n") else new_text + b"\n"
        for entry in missing:
            entry = entry if entry.startswith(b": ") else b": " + entry
            merged += entry if entry.endswith(b"\n") else entry + b"\n"
        target.write_bytes(merged)
        print(f"    {backup_file.name}: kept {len(missing)} entries missing from the repo")
PYTHON
  git -C "$DOTFILES/history" add -A -- '*_history'
  if ! git -C "$DOTFILES/history" diff --cached --quiet; then
    git -C "$DOTFILES/history" commit -q -m "Merge history from $(hostname) during repo migration"
    git -C "$DOTFILES/history" pull -q --rebase --autostash
    git -C "$DOTFILES/history" push -q
    success "pushed merged history"
  else
    success "history already up to date"
  fi
fi

# --- Restore local-only files and run install ------------------------------

if [ -d "$BACKUP/local" ]; then
  cp -Rp "$BACKUP/local/." "$DOTFILES/"
  success "restored local-only files (zshrc.local, jetbrains, sunsetted, Claude settings)"
fi

# The old layout left ~/.oh-my-zsh pointing at a nested link that no longer exists
if [ -h "$HOME/.oh-my-zsh" ] && [ "$(readlink "$HOME/.oh-my-zsh")" != "$DOTFILES/oh-my-zsh.symlink" ]; then
  ln -sfn "$DOTFILES/oh-my-zsh.symlink" "$HOME/.oh-my-zsh"
  success "repointed ~/.oh-my-zsh"
fi

info "running install.sh"
bash "$DOTFILES/install.sh"

trap - ERR
success "done. Close this terminal and open a new one. Backups: $BACKUP"
