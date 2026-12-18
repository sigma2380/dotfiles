# shellcheck shell=bash
# One line per person. init.sh creates these accounts; init-user.sh applies the matching line.
# The Ctrl+Alt+Shift+<key> "switch to user" shortcuts are built from this list, in this order.
#
# Fields, separated by |:
#   username | display name | switch key | theme accent | wallpaper | Burn My Windows settings | apps to pin
#     | git name | git email
#
# Theme accent is the Mint-Y color (Teal, Orange, Purple, Sand, ...). Leave it empty for plain Mint-Y-Dark.
# Wallpaper is a file name in wallpapers/; Burn My Windows settings is a file name in extension-settings/.
# Apps to pin are .desktop names separated by spaces.
# Git name and email are optional; leave them off to skip setting a git identity.
PROFILES=(
  "scott|Scott|s|Teal|spiritedaway.png|bmw-scott.json|thunderbird.desktop google-chrome.desktop code.desktop Alacritty.desktop com.spotify.Client.desktop|Scott Seifert|web@solarrun.com"
  "chase|Chase|c||frogfly.jpg|bmw-scott.json|google-chrome.desktop com.spotify.Client.desktop"
  "zach|Zach|z|Orange|rockyshore-3.jpg|bmw-zach.json|google-chrome.desktop com.spotify.Client.desktop"
  "katie|Katie|k|Purple|bunny.jpg|bmw-scott.json|google-chrome.desktop com.spotify.Client.desktop"
#  "so|SO|o|Sand|minions.jpg|bmw-scott.json|google-chrome.desktop"
)
