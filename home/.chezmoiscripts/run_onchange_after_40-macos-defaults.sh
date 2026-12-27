#!/bin/bash
set -euo pipefail

# Rex keeps its appearance here and not in init.lua. This domain also holds a secret, so never export all of it.
defaults write com.superlogical.rex Workspace.terminalFontName -string 'Fira Code'
defaults write com.superlogical.rex Workspace.terminalFontPointSize -float 12
defaults write com.superlogical.rex Workspace.appearance -string dark
defaults write com.superlogical.rex Workspace.darkThemeID -string merino-dark
defaults write com.superlogical.rex Workspace.lightThemeID -string merino-light

# Accents appear when you hold a letter, except where you write code. There the letter repeats.
defaults write dev.zed.Zed ApplePressAndHoldEnabled -bool false
defaults write com.microsoft.VSCode ApplePressAndHoldEnabled -bool false
defaults write com.superlogical.rex ApplePressAndHoldEnabled -bool false

# Holding a key repeats it quickly, but slower than the fastest setting, so it stays easy to stop.
defaults write NSGlobalDomain KeyRepeat -int 5
defaults write NSGlobalDomain InitialKeyRepeat -int 25

# Tab reaches every control, so dialogs need no trackpad.
defaults write NSGlobalDomain AppleKeyboardUIMode -int 2

# These rewrite code and commands as you type.
defaults write NSGlobalDomain NSAutomaticQuoteSubstitutionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticDashSubstitutionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticSpellingCorrectionEnabled -bool false
defaults write NSGlobalDomain WebAutomaticSpellingCorrectionEnabled -bool false
defaults write NSGlobalDomain NSAutomaticCapitalizationEnabled -bool false
defaults write NSGlobalDomain NSAutomaticPeriodSubstitutionEnabled -bool false

# A tap clicks. The keys cover the built-in trackpad, Bluetooth ones and the setting macOS keeps per Mac.
defaults write com.apple.AppleMultitouchTrackpad Clicking -bool true
defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad Clicking -bool true
defaults -currentHost write NSGlobalDomain com.apple.mouse.tapBehavior -int 1

# The built-in trackpad needs only a light press, and the pointer moves at a speed chosen by feel.
defaults write com.apple.AppleMultitouchTrackpad FirstClickThreshold -int 0
defaults write com.apple.AppleMultitouchTrackpad SecondClickThreshold -int 0
defaults write NSGlobalDomain com.apple.trackpad.scaling -float 0.875

# Scroll bars stay hidden until you scroll, and a click in one jumps to that spot.
defaults write NSGlobalDomain AppleShowScrollBars -string WhenScrolling
defaults write NSGlobalDomain AppleScrollerPagingBehavior -bool true

# Dark mode matches the editor and terminal themes.
defaults write NSGlobalDomain AppleInterfaceStyle -string Dark

# New documents open as tabs, and windows come back after an app quits.
defaults write NSGlobalDomain AppleWindowTabbingMode -string always
defaults write NSGlobalDomain NSQuitAlwaysKeepsWindows -bool true

# Closing a document asks before it keeps changes.
defaults write NSGlobalDomain NSCloseAlwaysConfirmsChanges -bool true

# New documents start on this Mac and reach iCloud only when you choose it.
defaults write NSGlobalDomain NSDocumentSaveNewDocumentsToCloud -bool false

# Save panels open with the full folder view.
defaults write NSGlobalDomain NSNavPanelExpandedStateForSaveMode -bool true

# Holding control and command drags a window from anywhere in it.
defaults write NSGlobalDomain NSWindowShouldDragOnGesture -bool true

# Screenshots and screen recordings, also those from QuickTime Player. macOS uses the desktop when the folder is missing.
mkdir -p "$HOME/Documents/screenshots"
defaults write com.apple.screencapture location -string "$HOME/Documents/screenshots"

# Shared drives stay free of files that only Finder uses.
defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true
defaults write com.apple.desktopservices DSDontWriteUSBStores -bool true

# Finder shows what the shell shows, without a status bar.
defaults write com.apple.finder AppleShowAllFiles -bool true
defaults write NSGlobalDomain AppleShowAllExtensions -bool true
defaults write com.apple.finder ShowPathbar -bool true
defaults write com.apple.finder ShowStatusBar -bool false

# Renaming a file to another type is a normal step in development.
defaults write com.apple.finder FXEnableExtensionChangeWarning -bool false

# Finder opens and searches where the work is. Nlsv is list view, PfHm is the home folder and SCcf is the current folder.
defaults write com.apple.finder FXPreferredViewStyle -string Nlsv
defaults write com.apple.finder _FXSortFoldersFirst -bool true
defaults write com.apple.finder NewWindowTarget -string PfHm
defaults write com.apple.finder FXDefaultSearchScope -string SCcf

# The Dock stays out of the way and appears at once.
defaults write com.apple.dock autohide -bool true
defaults write com.apple.dock autohide-delay -float 0
defaults write com.apple.dock tilesize -float 56
defaults write com.apple.dock show-recents -bool false
defaults write com.apple.dock minimize-to-application -bool true

# Desktops never move. Each one holds a group of work, so its position matters.
defaults write com.apple.dock mru-spaces -bool false
defaults write NSGlobalDomain AppleSpacesSwitchOnActivate -bool false

# Nothing hides or rearranges windows by accident. This covers the App Expose swipe, the bottom right hot corner, Stage
# Manager and a click on the wallpaper.
defaults write com.apple.dock showAppExposeGestureEnabled -bool false
defaults write com.apple.dock wvous-br-corner -int 1
defaults write com.apple.dock wvous-br-modifier -int 0
defaults write com.apple.WindowManager GloballyEnabled -bool false
defaults write com.apple.WindowManager EnableStandardClickToShowDesktop -bool false

# The desktop shows no files, and tiled windows use the whole screen.
defaults write com.apple.WindowManager StandardHideDesktopIcons -bool true
defaults write com.apple.WindowManager EnableTiledWindowMargins -bool false

# Restarting Finder here could interrupt a copy, and most of these need a new login anyway.
echo 'Log out and back in to use the new macOS settings.'
