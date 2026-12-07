# New Machine Setup

This document covers everything needed to get a new macOS machine to a working state. The dotfiles repo handles shell and editor config; this covers everything around it.

## Order of Operations

1. Install Homebrew
2. Clone dotfiles and run `install.sh` (installs symlinks + Homebrew packages automatically)
3. Run `macos.sh` to apply system preferences
4. Install Volta (Node version manager)
5. Configure machine-specific overrides
6. Install Composer global packages
7. Install Herd and configure PHP
8. Set up SSH keys
9. Install remaining apps manually
10. Run `dotfiles-check` to verify everything is wired up

---

## 1. Homebrew

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

After installing, follow the printed instructions to add Homebrew to your PATH (different for Apple Silicon vs Intel).

## 2. Dotfiles

```bash
git clone git@github.com:nshontz/dotfiles.git ~/dotfiles
cd ~/dotfiles
bash install.sh
```

If you are working from a fork, use your fork's clone URL instead.

`install.sh` will:
- Initialize public git submodules (oh-my-zsh, vim, neofetch)
- Attempt to initialize the private `history` submodule — requires SSH access to the private history repo. If SSH is not yet configured, install.sh will skip it and print the retry command. Run it after completing step 8 (SSH keys).
- Run `brew bundle install` from the Brewfile automatically (macOS only)
- Symlink all `*.symlink` files to `$HOME`
- Symlink `claude/` files into `~/.claude/`

Set zsh as the default shell if not already:

```bash
chsh -s $(which zsh)
```

### Keeping the Brewfile current

After installing new tools via Homebrew, update the Brewfile:

```bash
brew bundle dump --force --file=~/dotfiles/Brewfile
git -C ~/dotfiles add Brewfile && git -C ~/dotfiles commit -m "update Brewfile"
```

## 3. macOS System Preferences

Run the preferences script to apply all system settings in one shot:

```bash
bash ~/dotfiles/macos.sh
```

This configures: Dock (position, autohide, size), Finder (path bar, status bar, list view, search scope, new window target), screenshots (saved to `~/Desktop/Screenshots`), Mission Control (spaces don't auto-rearrange), and text input (autocorrect/autocapitalize/smart punctuation all off). Restarts Dock, Finder, and SystemUIServer automatically. A logout is needed for Mission Control and text input changes to fully take effect.

## 4. Volta (Node Version Manager)

Volta manages Node.js versions and is installed via its own installer — it is not in the Brewfile.

```bash
curl https://get.volta.sh | bash
```

Then restart your shell. Volta installs itself to `~/.volta/bin`, which is already on PATH in `~/.zshrc`. Install a Node version:

```bash
volta install node@lts
```

Volta pins per-project Node versions via `package.json` (`volta.node` field). Use `volta pin node@20` inside a project to set it.

## 5. Machine-specific Config

Some config should not be shared across machines. Two gitignored override files handle this.

### Shell overrides: `~/.zshrc.local`

Sourced automatically at the end of every shell session. Use it for credentials, work-specific aliases, or paths that only apply to this machine.

```bash
cp ~/dotfiles/shell/zshrc.local.example ~/.zshrc.local
# then edit ~/.zshrc.local
```

See `shell/zshrc.local.example` for documented examples.

### Git overrides: `~/.gitconfig.local`

Included automatically by `~/.gitconfig`. Use it to override git identity, credential helper, or proxies per machine.

```bash
# Example ~/.gitconfig.local contents:

# Override name/email for this machine (e.g. work vs personal)
[user]
    name = Your Name
    email = you@example.com

# Linux machines: replace osxkeychain with a Linux credential store
[credential]
    helper = /usr/share/doc/git/contrib/credential/gnome-keyring/git-credential-gnome-keyring

# Corporate proxy
[http]
    proxy = http://proxy.corp:8080
```

## 6. Composer Global Packages

After Homebrew installs `composer`, install the global packages needed for Laravel development:

```bash
composer global require laravel/installer
```

This adds the `laravel` command (used for `laravel new project-name`). The composer global bin directory is already on PATH via `~/.zshrc`.

## 7. Herd (PHP / nginx)

Herd is not in the Brewfile — download it from [herd.laravel.com](https://herd.laravel.com).

### PHP Versions to Install

Install all of these through the Herd UI or CLI:

- PHP 8.0
- PHP 8.1
- PHP 8.2
- PHP 8.3 (default)
- PHP 8.4

### PHP ini Customizations

After Herd installs a PHP version, apply these settings in each version's `php.ini` (Herd UI → PHP → version → Edit configuration, or edit `~/Library/Application Support/Herd/config/php/{version}/php.ini`):

```ini
memory_limit=512M
pcre.jit=0
output_buffering=4096
```

For PHP 8.3 and 8.4, also add:

```ini
sqlsrv.ClientBufferMaxKBSize=10240
```

The SQL Server extensions (`sqlsrv`, `pdo_sqlsrv`) are installed via the `microsoft/mssql-release` tap in the Brewfile. After `brew bundle install`, Herd should pick them up — if not, check the extension paths in the ini file match what Homebrew installed.

PCOV is installed via the `shivammathur/extensions` tap (included in Brewfile) for PHP 8.1, 8.2, and 8.3.

### Valet Configuration

- **TLD:** `test`
- **Site paths** (add in Herd under Paths): add the directories where your projects live, e.g. `~/Herd/`, `~/Code/Sites/`

### Site PHP Version Isolation

Per-site PHP versions are pinned by running `herd isolate phpX.X` from within the site directory. Re-run this for each site that needs a non-default version after setting up Herd on a new machine.

## 8. SSH Keys

SSH config is intentionally not versioned. See `ssh/config.example` for the template.

If you use multiple GitHub accounts (personal and work), configure separate host aliases in `~/.ssh/config` so each can use a different key:

```
# Personal GitHub
Host github.com-personal
    HostName github.com
    User git
    IdentityFile ~/.ssh/id_rsa_personal
    IdentitiesOnly yes

# Work GitHub
Host github.com-work
    HostName github.com
    User git
    IdentityFile ~/.ssh/id_rsa_work
    IdentitiesOnly yes
```

`IdentitiesOnly yes` makes each alias offer only its own key. Without it, ssh-agent may offer a different loaded key first, and GitHub signs you in as that key's account.

To avoid putting the alias in repo URLs, add an organization rewrite to `~/.gitconfig.local`:

```ini
[url "git@github.com-work:your-org/"]
    insteadOf = git@github.com:your-org/
```

Every `git@github.com:your-org/...` URL (remotes, `composer.json` and `package.json` git dependencies, and clones Composer makes in its cache) then uses the work key. Shared project files can keep the normal URL, which works for teammates and CI. Check it with `git ls-remote git@github.com:your-org/<repo>.git`.

Generate new keys on each new machine and register them with the relevant services — do not copy private keys from machine to machine:

```bash
ssh-keygen -t ed25519 -C "you@example.com" -f ~/.ssh/id_ed25519_personal
```

Once SSH is configured and your key is registered with GitHub, initialize the private history submodule if `install.sh` skipped it:

```bash
cd ~/dotfiles
git submodule update --init history
```

## 9. Other Apps

Install these manually (not in Brewfile):

- [Herd](https://herd.laravel.com) — see section 7
- JetBrains Toolbox (then PHPStorm, IntelliJ, etc.) — enable Settings Sync after first launch
- Password manager of choice
- Any VPN or corporate security tooling required by your employer

## 10. Verify with `dotfiles-check`

Once everything is installed, run the health check command to confirm nothing is missing:

```bash
dotfiles-check
```

This checks:
- Broken symlinks in `$HOME`
- Presence of `~/.zshrc.local`, `~/.gitconfig.local`, `~/.ssh/config`
- Brewfile packages not installed on this machine
- Packages installed locally that aren't tracked in the Brewfile
- Whether the dotfiles repo is in sync with origin

---

## Shell Features Reference

These are active once dotfiles are installed — no extra config needed.

| Feature | How to use |
|---------|-----------|
| Fuzzy history search | `Ctrl+R` — interactive search via fzf |
| Fuzzy file picker | `Ctrl+T` — insert a file path at the cursor |
| Fuzzy cd | `Alt+C` — interactively cd into a subdirectory |
| History syncing | Automatic — commits to `history/` on shell exit |
| NVM | Lazy-loaded — type `nvm` the first time to initialize |
| pyenv | Initialized automatically if installed |
| Machine overrides | `~/.zshrc.local` sourced at end of every session |
