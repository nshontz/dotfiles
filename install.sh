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
  ln -s "$1" "$2"
  success "linked $1 to $2"
}

install_dotfiles() {
  SOURCE="${BASH_SOURCE[0]}"
  while [ -h "$SOURCE" ]; do
    DIR="$( cd -P "$( dirname "$SOURCE" )" && pwd )"
    SOURCE="$(readlink "$SOURCE")"
    [[ $SOURCE != /* ]] && SOURCE="$DIR/$SOURCE"
  done
  DIR="$( cd -P "$( dirname "$SOURCE" )" && pwd )"

  git config --global core.excludesfile '~/.gitignore_global'

  cd "$DIR"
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

  for source in $(find "$DIR" -not -iwholename '*.git*' -name '*.symlink')
  do
    dest="$HOME/.$(basename "${source%.*}")"

    # Remove broken symlinks
    if [ -h "$dest" ] && ! [ -e "$dest" ]; then
      rm -f "$dest"
      success "removed broken symlink $dest"
    fi

    if [ -f "$dest" ] || [ -d "$dest" ]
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
          * ) ;;
        esac
      fi

      if [ "$overwrite" == "true" ] || [ "$overwrite_all" == "true" ]
      then
        rm -rf "$dest"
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

  done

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
