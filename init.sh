#!/usr/bin/env bash
# System setup for a new Linux Mint machine. Run once, as the main (sudo) user:
#   curl -fsSL https://raw.githubusercontent.com/sigma2380/dotfiles/master/init.sh | bash
# Then each person logs in and runs /home/public/init-user.sh.
#
# Everything runs inside main(), so when this is piped from curl nothing starts
# until the whole script has downloaded, and no command can read the script as input.
set -euo pipefail

REPO_URL=https://github.com/sigma2380/dotfiles.git
DOTFILES="$HOME/.local/share/dotfiles"
PUBLIC=/home/public

main() {
  # Clone dotfiles first so the helpers and profiles come from one local copy
  if ! command -v git >/dev/null 2>&1; then
    sudo apt-get -y update
    sudo apt-get -y install git
  fi
  if [[ -d $DOTFILES/.git ]]; then
    git -C "$DOTFILES" pull --ff-only
  else
    git clone "$REPO_URL" "$DOTFILES"
  fi
  # shellcheck source=functions.sh
  source "$DOTFILES/functions.sh"
  # shellcheck source=profiles.sh
  source "$DOTFILES/profiles.sh"
  write_title "Machine Setup v2.0"

  # Repo prep
  write_section "Repo Prep"
  sudo apt-add-repository -y ppa:yktooo/ppa
  sudo apt-get -y update

  # Remove unneeded software (only what's installed, so a missing package isn't an error)
  write_section "Remove Unneeded Software"
  local pkg packages
  packages=$(read_list "$DOTFILES/packages-remove.list")
  for pkg in $packages; do
    if dpkg -s "$pkg" >/dev/null 2>&1; then
      sudo apt-get -y remove "$pkg"
    fi
  done

  # Add other software
  write_section "Add Software in repos"
  packages=$(read_list "$DOTFILES/packages-install.list")
  for pkg in $packages; do
    sudo apt-get -y install "$pkg"
  done

  # Chrome and VS Code each add their own apt source during install, so later updates come through apt
  write_section "Add Chrome and VS Code"
  install_deb google-chrome https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
  # Answer VS Code's "add Microsoft's apt source?"
  echo "code code/add-microsoft-repo boolean true" | sudo debconf-set-selections
  install_deb code "https://code.visualstudio.com/sha/download?build=stable&os=linux-deb-x64"

  # Apps not in apt, from Flathub. Installed for all users; Update Manager keeps them updated.
  write_section "Add Flatpak apps"
  sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  packages=$(read_list "$DOTFILES/flatpaks.list")
  for pkg in $packages; do
    sudo flatpak install -y --noninteractive flathub "$pkg"
  done

  # Upgrade all and clean up
  write_section "Upgrade all"
  sudo apt-get -y upgrade
  sudo apt-get -y autoremove

  # Shared files every user's init-user.sh reads
  write_section "Copy public files"
  sudo mkdir -p "$PUBLIC"
  sudo chmod 777 "$PUBLIC"
  cp "$DOTFILES"/*.sh "$DOTFILES"/*.dconf "$PUBLIC"/
  cp -r "$DOTFILES/wallpapers" "$DOTFILES/extension-settings" "$DOTFILES/app-settings" "$PUBLIC"/
  sudo chmod 777 "$PUBLIC"/*.sh

  # Add users
  write_section "Add Users"
  local user
  for user in $(profile_names); do
    add_user "$user"
  done

  # Let the switch-user shortcuts skip the password when that person is already logged in.
  # If the check fails or is missing, LightDM falls back to the normal password prompt.
  write_section "Passwordless Switch to Logged-in Users"
  local pam_line="auth    sufficient      pam_exec.so quiet /usr/local/sbin/has-graphical-session"
  sudo install -o root -g root -m 755 "$DOTFILES/system/has-graphical-session" /usr/local/sbin/has-graphical-session
  if grep -q "has-graphical-session" /etc/pam.d/lightdm; then
    echo "Already enabled."
  else
    sudo cp /etc/pam.d/lightdm /etc/pam.d/lightdm.bak
    sudo sed -i "/^@include common-auth/i $pam_line" /etc/pam.d/lightdm
    if grep -q "has-graphical-session" /etc/pam.d/lightdm; then
      echo "Enabled. Original saved as /etc/pam.d/lightdm.bak"
    else
      echo "Couldn't find '@include common-auth' in /etc/pam.d/lightdm; skipped." >&2
    fi
  fi

  write_title "Complete. Next, each person logs in and runs $PUBLIC/init-user.sh"
}

main "$@"
