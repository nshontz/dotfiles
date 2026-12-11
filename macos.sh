#!/bin/bash
# macOS system preferences
# Run once on a new machine: bash ~/dotfiles/macos.sh
# Most changes take effect after the killall commands at the bottom.
# A logout/restart is needed for a small number of settings (noted inline).

echo "Applying macOS preferences..."

###############################################################################
# Dock
###############################################################################

defaults write com.apple.dock orientation -string "left"
defaults write com.apple.dock tilesize -int 64
defaults write com.apple.dock autohide -bool true
defaults write com.apple.dock autohide-delay -float 0
defaults write com.apple.dock show-recents -bool false
defaults write com.apple.dock minimize-to-application -bool true

###############################################################################
# Finder
###############################################################################

# Show path bar and status bar at bottom of window
defaults write com.apple.finder ShowPathbar -bool true
defaults write com.apple.finder ShowStatusBar -bool true

# Show all file extensions and suppress the warning when changing one
defaults write NSGlobalDomain AppleShowAllExtensions -bool true
defaults write com.apple.finder FXEnableExtensionChangeWarning -bool false

# Default search scope: current folder (not this Mac)
defaults write com.apple.finder FXDefaultSearchScope -string "SCcf"

# New Finder windows open to $HOME
defaults write com.apple.finder NewWindowTarget -string "PfHm"
defaults write com.apple.finder NewWindowTargetPath -string "file://${HOME}/"

# Default to list view
defaults write com.apple.finder FXPreferredViewStyle -string "Nlsv"

# Sort folders before files
defaults write com.apple.finder _FXSortFoldersFirst -bool true

###############################################################################
# Screenshots
###############################################################################

# Save to ~/Desktop/Screenshots instead of cluttering the Desktop root
mkdir -p "${HOME}/Desktop/Screenshots"
defaults write com.apple.screencapture location -string "${HOME}/Desktop/Screenshots"

# Remove drop shadow from window screenshots
defaults write com.apple.screencapture disable-shadow -bool true

###############################################################################
# Mission Control
###############################################################################

# Don't auto-rearrange Spaces based on most recent use
defaults write com.apple.dock mru-spaces -bool false

###############################################################################
# Text input — disable autocorrect behaviors that break terminal/code use
###############################################################################

defaults write NSGlobalDomain NSAutomaticCapitalizationEnabled -bool false
defaults write NSGlobalDomain NSAutomaticSpellingCorrectionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticDashSubstitutionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticQuoteSubstitutionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticPeriodSubstitutionEnabled -bool false

###############################################################################
# Spotlight
###############################################################################

# Keep Spotlight out of ~/Code. Build output (.next, node_modules, vendor)
# changes constantly and indexing it slows dev servers.
# Same as adding the folder under System Settings > Spotlight > Search Privacy.
# Requires sudo, and the terminal app needs Full Disk Access
# (System Settings > Privacy & Security > Full Disk Access).
spotlight_config="/System/Volumes/Data/.Spotlight-V100/VolumeConfiguration.plist"
spotlight_excluded_path="${HOME}/Code"

if ! sudo /usr/libexec/PlistBuddy -c "Print :Exclusions" "${spotlight_config}" >/dev/null 2>&1; then
  sudo /usr/libexec/PlistBuddy -c "Add :Exclusions array" "${spotlight_config}" \
    || echo "ERROR: could not create Spotlight Exclusions list in ${spotlight_config}" >&2
fi

if sudo /usr/libexec/PlistBuddy -c "Print :Exclusions" "${spotlight_config}" 2>/dev/null \
  | sed 's/^ *//' | grep -qxF "${spotlight_excluded_path}"; then
  echo "Spotlight already excludes ${spotlight_excluded_path}"
elif sudo /usr/libexec/PlistBuddy -c "Add :Exclusions: string ${spotlight_excluded_path}" "${spotlight_config}"; then
  # mds relaunches on its own and reads the updated exclusions
  sudo killall mds || echo "ERROR: could not restart Spotlight (mds); log out to apply" >&2
  echo "Spotlight now excludes ${spotlight_excluded_path}"
else
  echo "ERROR: could not add ${spotlight_excluded_path} to Spotlight exclusions. Check Full Disk Access for this terminal." >&2
fi

# Hide files and folders from the Spotlight search bar. Finder search reads the
# index directly, so it still finds them.
# Same as turning off Files and Folders under System Settings > Spotlight >
# Results from System. Each enabled category is listed in EnabledPreferenceRules;
# turning one off removes it from the list.
spotlight_hidden_rules=("System.files" "System.folders")

if spotlight_rules_json=$(defaults export com.apple.Spotlight - 2>/dev/null \
  | plutil -extract EnabledPreferenceRules json -o - - 2>/dev/null); then
  spotlight_kept_rules=()
  while IFS= read -r spotlight_rule; do
    [[ -z "${spotlight_rule}" ]] && continue
    if [[ ! " ${spotlight_hidden_rules[*]} " == *" ${spotlight_rule} "* ]]; then
      spotlight_kept_rules+=("${spotlight_rule}")
    fi
  done < <(osascript -l JavaScript -e "JSON.parse(\`${spotlight_rules_json}\`).join('\n')")

  if defaults write com.apple.Spotlight EnabledPreferenceRules -array "${spotlight_kept_rules[@]}"; then
    killall Spotlight 2>/dev/null || true
    echo "Spotlight search bar no longer shows Files or Folders"
  else
    echo "ERROR: could not update Spotlight EnabledPreferenceRules" >&2
  fi
else
  echo "ERROR: Spotlight EnabledPreferenceRules not found. Turn off Files and Folders under System Settings > Spotlight instead." >&2
fi

###############################################################################
# Apply changes
###############################################################################

killall Dock
killall Finder
killall SystemUIServer

echo "Done. Some changes (Mission Control, text input) require a logout to fully take effect."
