#!/usr/bin/env bash
# Applies desktop settings for whoever is logged in, using their line in profiles.sh.
# Run init.sh first, then have each person log in to Cinnamon and run, in a terminal:
#   /home/public/init-user.sh
set -euo pipefail

main() {
  # Use the files next to this script (normally /home/public, where init.sh copies them).
  local here=/home/public
  if [[ -n ${BASH_SOURCE[0]:-} && -f ${BASH_SOURCE[0]} ]]; then
    here=$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")
  fi
  if [[ ! -f $here/profiles.sh ]]; then
    echo "Can't find profiles.sh in $here. Run init.sh first." >&2
    exit 1
  fi

  # shellcheck source=functions.sh
  source "$here/functions.sh"
  # shellcheck source=profiles.sh
  source "$here/profiles.sh"

  if ! load_profile "$USER"; then
    echo "No profile for '$USER' in profiles.sh." >&2
    exit 1
  fi

  write_title "$PROFILE_LABEL's Settings v2.0"

  write_section "Desktop Extensions"
  install_extension "transparent-panels@germanfr"
  install_extension "CinnamonBurnMyWindows@klangman"

  # Applets are per person: only Scott gets the CPU monitor.
  if [[ $PROFILE_USER == scott ]]; then
    write_section "Panel Applets"
    install_applet "multicore-sys-monitor@ccadeptic23"
    enable_applet "multicore-sys-monitor@ccadeptic23"
    # Disks, network devices and the battery are left empty in this file; the applet detects them on first load.
    copy_extension_settings "multicore-sys-monitor@ccadeptic23" "$here/extension-settings/multicore-sys-monitor.json"
  fi

  write_section "Extension Customizations"
  copy_extension_settings "CinnamonBurnMyWindows@klangman" "$here/extension-settings/$PROFILE_BMW"
  copy_extension_settings "transparent-panels@germanfr" "$here/extension-settings/tp.json"

  write_section "App Settings"
  mkdir -p "$HOME/.config/alacritty"
  cp "$here/app-settings/alacritty.toml" "$HOME/.config/alacritty/alacritty.toml"
  echo "Alacritty settings copied."
  git config --global init.defaultBranch main
  if [[ -n $PROFILE_GIT_NAME ]]; then
    git config --global user.name "$PROFILE_GIT_NAME"
  fi
  if [[ -n $PROFILE_GIT_EMAIL ]]; then
    git config --global user.email "$PROFILE_GIT_EMAIL"
  fi
  echo "Git settings applied."

  write_section "Desktop Settings"
  dconf load / < "$here/common.dconf"
  render_keybindings_dconf | dconf load /
  render_user_dconf "$here" | dconf load /

  write_section "Hide Bluetooth Icon"
  hide_bluetooth_icon

  write_section "Pin Apps"
  # shellcheck disable=SC2086 # PROFILE_PINS is a space-separated list
  pin_apps $PROFILE_PINS

  write_section "Restart Cinnamon"
  restart_cinnamon

  write_title "Complete"
}

main "$@"
