#!/bin/bash

info () {
  printf "  [ \033[00;34m..\033[0m ] $1"
}

user () {
  printf "\r  [ \033[0;33m?\033[0m ] $1 "
}

success () {
  printf "\r\033[2K  [ \033[00;32mOK\033[0m ] $1\n"
}

fail () {
  printf "\r\033[2K  [\033[0;31mFAIL\033[0m] $1\n"
  echo ''
  exit
}

link_files () {
  # -n: if $2 is a symlink to a directory, replace it instead of creating a
  # link inside that directory (which used to leave a stray nested symlink).
  if ln -sn "$1" "$2"; then
    success "linked $1 to $2"
  else
    printf "\r\033[2K  [\033[0;31mFAIL\033[0m] could not link $1 to $2\n" >&2
  fi
}

install_dotfiles() {
  SOURCE="${BASH_SOURCE[0]}"
  while [ -h "$SOURCE" ]; do
    DIR="$( cd -P "$( dirname "$SOURCE" )" && pwd )"
    SOURCE="$(readlink "$SOURCE")"
    [[ $SOURCE != /* ]] && SOURCE="$DIR/$SOURCE"
  done
  DIR="$( cd -P "$( dirname "$SOURCE" )" && pwd )"

  # core.excludesfile is set in git/gitconfig.symlink. Don't run `git config --global`
  # here: before linking, ~/.gitconfig can be a dangling link from an old layout, and
  # git writes through it, creating a stray gitconfig.symlink in the repo root.

  cd "$DIR"
  # Global pull.ff=no turns every pull into a merge commit, which diverges this
  # repo from origin on each machine. Here, pull only fast-forwards.
  git config pull.ff only || printf "  [\033[0;31mFAIL\033[0m] could not set pull.ff=only in %s\n" "$DIR" >&2
  # Initialize public submodules first, then the private history submodule separately
  # so a missing SSH key doesn't abort the rest of the install.
  git submodule update --init oh-my-zsh.symlink 2>/dev/null || true
  if git submodule update --init history 2>/dev/null; then
    # Submodules check out detached; the zshexit history sync needs a branch to push.
    git -C "$DIR/history" checkout -q main || printf "  [ \033[0;31mFAIL\033[0m ] could not check out main in history submodule\n" >&2
    success "history submodule initialized"
  else
    printf "\r\033[2K  [ \033[0;33m!!\033[0m ] history submodule skipped — SSH access to git@github.com:nshontz/dotfiles-history.git not available.\n"
    printf "       Once SSH is configured, run: git submodule update --init history\n\n"
    mkdir -p "$DIR/history"
  fi

  overwrite_all=false
  backup_all=false
  skip_all=false

  # -prune stops find from descending into *.symlink directories (oh-my-zsh,
  # agents), so nothing inside them is linked into $HOME. history/ is skipped.
  # The list arrives on fd 3 so the overwrite/backup prompt still reads stdin.
  while IFS= read -r source <&3
  do
    dest="$HOME/.$(basename "${source%.*}")"

    # Already linked to this source: nothing to do
    if [ -h "$dest" ] && [ "$(readlink "$dest")" == "$source" ]; then
      success "already linked $dest"
      continue
    fi

    # Remove broken symlinks
    if [ -h "$dest" ] && ! [ -e "$dest" ]; then
      rm -f "$dest"
      success "removed broken symlink $dest"
    fi

    if [ -h "$dest" ] || [ -f "$dest" ] || [ -d "$dest" ]
    then
      overwrite="false"
      backup="false"
      skip="false"

      if [ "$overwrite_all" == "false" ] && [ "$backup_all" == "false" ] && [ "$skip_all" == "false" ]
      then
        user "File already exists: $(basename "$source"), what do you want to do? [s]kip, [S]kip all, [o]verwrite, [O]verwrite all, [b]ackup, [B]ackup all?"
        read -n 1 action

        case "$action" in
          o ) overwrite=true;;
          O ) overwrite_all=true;;
          b ) backup=true;;
          B ) backup_all=true;;
          s ) skip=true;;
          S ) skip_all=true;;
          * ) skip=true;;
        esac
      fi

      if [ "$overwrite" == "true" ] || [ "$overwrite_all" == "true" ]
      then
        # A symlink is removed as a link; never follow it into its target
        if [ -h "$dest" ]; then rm -f "$dest"; else rm -rf "$dest"; fi
        success "removed $dest"
      fi

      if [ "$backup" == "true" ] || [ "$backup_all" == "true" ]
      then
        mv "$dest" "$dest.backup"
        success "moved $dest to $dest.backup"
      fi

      if [ "$skip" == "false" ] && [ "$skip_all" == "false" ]
      then
        link_files "$source" "$dest"
      else
        success "skipped $source"
      fi

    else
      link_files "$source" "$dest"
    fi

  done 3< <(find "$DIR" \( -name .git -o -path "$DIR/history" \) -prune -o -name '*.symlink' -print -prune)

  # Link files from claude/ into ~/.claude/
  # ~/.claude is managed by Claude Code at runtime, so we symlink individual
  # files rather than the whole directory.
  if [ -d "$DIR/claude" ]; then
    mkdir -p "$HOME/.claude"
    for source in "$DIR/claude/"*; do
      dest="$HOME/.claude/$(basename "$source")"
      [ -h "$dest" ] && ! [ -e "$dest" ] && rm -f "$dest"
      if [ -e "$dest" ]; then
        success "skipped $source"
      else
        link_files "$source" "$dest"
      fi
    done
  fi

  # Link each shared agent skill (agents.symlink/skills/*, i.e. ~/.agents/skills)
  # into ~/.claude/skills. Other agents read ~/.agents/skills directly; Claude Code
  # only reads ~/.claude/skills, which also holds runtime-managed entries.
  if [ -d "$DIR/agents.symlink/skills" ]; then
    mkdir -p "$HOME/.claude/skills"
    for source in "$DIR/agents.symlink/skills/"*/; do
      [ -d "$source" ] || continue
      name="$(basename "$source")"
      dest="$HOME/.claude/skills/$name"
      [ -h "$dest" ] && ! [ -e "$dest" ] && rm -f "$dest"
      if [ -e "$dest" ]; then
        success "skipped skill $name"
      else
        link_files "../../.agents/skills/$name" "$dest"
      fi
    done
  fi

  # Ghostty: one config in the repo, read from ~/.config on macOS and Linux
  ghostty_dest="$HOME/.config/ghostty/config"
  mkdir -p "$HOME/.config/ghostty"
  if [ -h "$ghostty_dest" ] && [ "$(readlink "$ghostty_dest")" == "$DIR/terminal/ghostty/config" ]; then
    success "already linked $ghostty_dest"
  elif [ -e "$ghostty_dest" ] || [ -h "$ghostty_dest" ]; then
    mv "$ghostty_dest" "$ghostty_dest.backup" && success "moved $ghostty_dest to $ghostty_dest.backup"
    link_files "$DIR/terminal/ghostty/config" "$ghostty_dest"
  else
    link_files "$DIR/terminal/ghostty/config" "$ghostty_dest"
  fi
  # On macOS Ghostty also loads this file after ~/.config, so its settings would
  # override the repo. Move it aside if it's only the generated comment template.
  ghostty_macos="$HOME/Library/Application Support/com.mitchellh.ghostty/config.ghostty"
  if [ -f "$ghostty_macos" ]; then
    if grep -qvE '^\s*(#|$)' "$ghostty_macos"; then
      printf "\r\033[2K  [ \033[0;33m!!\033[0m ] %s has settings that override the repo config; merge them into terminal/ghostty/config and delete it\n" "$ghostty_macos"
    else
      mv "$ghostty_macos" "$ghostty_macos.backup" && success "moved unused Ghostty template to $ghostty_macos.backup"
    fi
  fi

  # Zed: link each tracked config file to where Zed reads it. Only the files are
  # linked, not the directory, so Zed's local state (prompts db, etc.) stays out of the repo.
  for zed_source in "$DIR"/zed/*.json; do
    [ -e "$zed_source" ] || continue
    zed_dest="$("$DIR/commands/zed-config-path" "$(basename "$zed_source")")"
    mkdir -p "$(dirname "$zed_dest")"
    if [ -h "$zed_dest" ] && [ "$(readlink "$zed_dest")" == "$zed_source" ]; then
      success "already linked $zed_dest"
    elif [ -e "$zed_dest" ] || [ -h "$zed_dest" ]; then
      mv "$zed_dest" "$zed_dest.backup" && success "moved $zed_dest to $zed_dest.backup"
      link_files "$zed_source" "$zed_dest"
    else
      link_files "$zed_source" "$zed_dest"
    fi
  done

  # Use the SSH hosts generated from shell history (commands/history-hosts).
  # Appended last, after "Match all", so hand-written entries above take precedence.
  hosts_include="Include ~/dotfiles/history/hosts/ssh_config"
  mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
  if ! grep -qxF "$hosts_include" "$HOME/.ssh/config" 2>/dev/null; then
    if printf "\n# Hosts extracted from shell history by ~/dotfiles/commands/history-hosts\nMatch all\n%s\n" "$hosts_include" >> "$HOME/.ssh/config"; then
      chmod 600 "$HOME/.ssh/config"
      success "added history hosts Include to ~/.ssh/config"
    else
      printf "\r\033[2K  [\033[0;31mFAIL\033[0m] could not update ~/.ssh/config\n" >&2
    fi
  fi

  # Run history-hosts weekly (Monday 9:17, or at next wake if asleep)
  hosts_log="$HOME/.cache/history-hosts.log"
  mkdir -p "$HOME/.cache"
  if [[ "$OSTYPE" == "darwin"* ]]; then
    plist="$HOME/Library/LaunchAgents/com.dotfiles.history-hosts.plist"
    mkdir -p "$HOME/Library/LaunchAgents"
    cat > "$plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.dotfiles.history-hosts</string>
  <key>ProgramArguments</key><array><string>$DIR/commands/history-hosts</string></array>
  <key>EnvironmentVariables</key><dict><key>PATH</key><string>/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin</string></dict>
  <key>StartCalendarInterval</key><dict><key>Weekday</key><integer>1</integer><key>Hour</key><integer>9</integer><key>Minute</key><integer>17</integer></dict>
  <key>StandardOutPath</key><string>$hosts_log</string>
  <key>StandardErrorPath</key><string>$hosts_log</string>
</dict>
</plist>
PLIST
    launchctl bootout "gui/$(id -u)" "$plist" 2>/dev/null
    if launchctl bootstrap "gui/$(id -u)" "$plist"; then
      success "scheduled weekly history-hosts (launchd)"
    else
      printf "\r\033[2K  [\033[0;31mFAIL\033[0m] could not load %s\n" "$plist" >&2
    fi
  elif command -v crontab &>/dev/null; then
    cron_line="17 9 * * 1 $DIR/commands/history-hosts >> $hosts_log 2>&1"
    if ( crontab -l 2>/dev/null | grep -vF "commands/history-hosts"; echo "$cron_line" ) | crontab -; then
      success "scheduled weekly history-hosts (cron)"
    else
      printf "\r\033[2K  [\033[0;31mFAIL\033[0m] could not install history-hosts crontab entry\n" >&2
    fi
  fi

  # Install Homebrew packages from Brewfile on macOS — runs last so symlinks
  # are in place first, and a brew failure doesn't abort the whole install.
  if [[ "$OSTYPE" == "darwin"* ]] && command -v brew &>/dev/null; then
    info "Installing Homebrew packages from Brewfile...\n"
    if brew bundle install --file="$DIR/Brewfile"; then
      success "Homebrew packages installed"
    else
      printf "\r\033[2K  [ \033[0;33m!!\033[0m ] brew bundle encountered errors — symlinks are set up, but run this to finish:\n"
      printf "       brew bundle install --file=%s/Brewfile\n\n" "$DIR"
    fi
  fi
}

install_dotfiles
