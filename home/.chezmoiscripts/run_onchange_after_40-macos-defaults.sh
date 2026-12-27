#!/bin/bash
set -euo pipefail

# Rex keeps its appearance here and not in init.lua. This domain also holds a secret, so never export all of it.
defaults write com.superlogical.rex Workspace.terminalFontName -string 'Fira Code'
defaults write com.superlogical.rex Workspace.terminalFontPointSize -float 12
defaults write com.superlogical.rex Workspace.appearance -string dark
defaults write com.superlogical.rex Workspace.darkThemeID -string merino-dark
defaults write com.superlogical.rex Workspace.lightThemeID -string merino-light
