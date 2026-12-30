# shellcheck shell=bash
# Helpers shared by init.sh and init-user.sh. Sourced, not run directly.

function write_title() {
  tput setaf 2 2>/dev/null || true
  echo "$1 ($(date +%H:%M:%S))"
  tput sgr0 2>/dev/null || true
}

function write_section() {
  tput setaf 4 2>/dev/null || true
  echo "$1 ($(date +%H:%M:%S))"
  tput sgr0 2>/dev/null || true
}

function add_user() {
  if id "$1" >/dev/null 2>&1; then
    echo "User '$1' exists."
  else
    echo "Adding $1 user"
    sudo useradd -s /usr/bin/bash --create-home "$1"
    echo "$1:$1" | sudo chpasswd
  fi
}

# Downloads and installs a .deb unless its command already exists. apt also pulls in any
# missing dependencies. $1: command the package provides, $2: download URL.
function install_deb() {
  local command=$1 url=$2 dir
  if command -v "$command" >/dev/null 2>&1; then
    echo "$command already installed.  Bypassing."
    return 0
  fi
  dir=$(mktemp -d)
  chmod 755 "$dir" # apt reads the file as an unprivileged user
  wget -qO "$dir/$command.deb" "$url"
  sudo apt-get -y install "$dir/$command.deb"
  rm -rf "$dir"
}

# Prints the entries in a list file, skipping blank lines, # comments and stray whitespace.
function read_list() {
  sed -e 's/#.*//' -e 's/[[:space:]]//g' -e '/^$/d' "$1"
}

# --- Profiles (see profiles.sh) ---------------------------------------------

# Prints each profile's username, one per line.
function profile_names() {
  local entry
  for entry in "${PROFILES[@]}"; do
    echo "${entry%%|*}"
  done
}

# Finds a user in PROFILES and sets the PROFILE_* variables. Returns 1 if not found.
function load_profile() {
  local entry
  for entry in "${PROFILES[@]}"; do
    IFS='|' read -r PROFILE_USER PROFILE_LABEL PROFILE_KEY PROFILE_ACCENT \
      PROFILE_WALLPAPER PROFILE_BMW PROFILE_PINS PROFILE_GIT_NAME PROFILE_GIT_EMAIL <<< "$entry"
    if [[ $PROFILE_USER == "$1" ]]; then
      return 0
    fi
  done
  return 1
}

# Prints dconf settings for the "switch to user" shortcuts (one per profile) plus Suspend.
function render_keybindings_dconf() {
  local entry user label key list="" i=0
  for entry in "${PROFILES[@]}"; do
    IFS='|' read -r user label key _ <<< "$entry"
    printf "[org/cinnamon/desktop/keybindings/custom-keybindings/custom%d]\n" "$i"
    printf "name='Switch to %s'\n" "$label"
    printf "command='dm-tool switch-to-user %s'\n" "$user"
    printf "binding=['<Primary><Alt><Shift>%s']\n\n" "$key"
    list+="'custom$i', "
    i=$((i + 1))
  done
  printf "[org/cinnamon/desktop/keybindings/custom-keybindings/custom%d]\n" "$i"
  printf "name='Suspend'\n"
  printf "command='systemctl suspend -i'\n"
  printf "binding=['<Primary><Alt><Shift>x']\n\n"
  list+="'custom$i'"
  printf "[org/cinnamon/desktop/keybindings]\ncustom-list=[%s]\n" "$list"
}

# Prints dconf settings for the loaded profile's theme and wallpaper.
# $1: directory that holds the wallpapers folder (normally /home/public).
function render_user_dconf() {
  local suffix=${PROFILE_ACCENT:+-$PROFILE_ACCENT}
  cat <<EOF
[org/cinnamon/theme]
name='Mint-Y-Dark$suffix'

[org/cinnamon/desktop/interface]
gtk-theme='Mint-Y-Dark$suffix'
icon-theme='Mint-Y$suffix'

[org/gnome/desktop/interface]
gtk-theme='Mint-Y-Dark$suffix'
icon-theme='Mint-Y$suffix'

[org/cinnamon/desktop/background]
picture-uri='file://$1/wallpapers/$PROFILE_WALLPAPER'
EOF
}

# --- Cinnamon -------------------------------------------------------------------

# Downloads a Cinnamon extension from cinnamon-spices and unpacks it for the current user.
function install_extension() {
  local uuid=$1 zip
  zip=$(mktemp)
  curl -fsSL "https://cinnamon-spices.linuxmint.com/files/extensions/$uuid.zip" -o "$zip"
  mkdir -p "$HOME/.local/share/cinnamon/extensions"
  unzip -oq "$zip" -d "$HOME/.local/share/cinnamon/extensions"
  rm -f "$zip"
  echo "$uuid installed."
}

# Downloads a Cinnamon applet from cinnamon-spices and unpacks it for the current user.
function install_applet() {
  local uuid=$1 zip
  zip=$(mktemp)
  curl -fsSL "https://cinnamon-spices.linuxmint.com/files/applets/$uuid.zip" -o "$zip"
  mkdir -p "$HOME/.local/share/cinnamon/applets"
  unzip -oq "$zip" -d "$HOME/.local/share/cinnamon/applets"
  rm -f "$zip"
  echo "$uuid installed."
}

# Adds an applet to the right side of the first panel, skipping it if already on a panel.
# The applet goes before the existing right-side applets (order 0).
function enable_applet() {
  local uuid=$1 current updated
  current=$(gsettings get org.cinnamon enabled-applets)
  if [[ $current == *":$uuid:"* ]]; then
    echo "$uuid already on the panel."
    return 0
  fi
  updated=$(python3 -I - "$uuid" "$current" <<'PY'
import ast, sys
uuid, current = sys.argv[1], ast.literal_eval(sys.argv[2])
next_id = max([int(e.split(":")[-1]) for e in current] + [0]) + 1
current.append(f"panel1:right:0:{uuid}:{next_id}")
print(current)
PY
)
  gsettings set org.cinnamon enabled-applets "$updated"
  echo "$uuid added to the panel."
}

# Copies a settings file into place for an extension. Creates the folder if Cinnamon hasn't yet.
function copy_extension_settings() {
  local uuid=$1 source=$2
  local dir="$HOME/.config/cinnamon/spices/$uuid"
  mkdir -p "$dir"
  cp "$source" "$dir/$uuid.json"
  echo "$uuid settings copied."
}

# Pins apps (.desktop names) to every grouped window list on the panel, skipping ones already pinned.
function pin_apps() {
  local dir="$HOME/.config/cinnamon/spices/grouped-window-list@cinnamon.org"
  local file app tmp name found=false
  for file in "$dir"/*.json; do
    [[ -f $file ]] || continue
    found=true
    name=$(basename "$file" .json)
    cp "$file" "$HOME/$name.cinpanel.bk"
    for app in "$@"; do
      if jq -e --arg app "$app" '.["pinned-apps"].value | any(. == $app)' "$file" >/dev/null; then
        echo "$app already pinned."
      else
        tmp=$(mktemp)
        jq --arg app "$app" '.["pinned-apps"].value += [$app]' "$file" > "$tmp"
        cat "$tmp" > "$file"
        rm -f "$tmp"
        echo "$app pinned."
      fi
    done
  done
  if [[ $found == false ]]; then
    echo "No window list settings in $dir; skipping. Log in to Cinnamon once, then re-run."
  fi
}

# Stops Blueman's tray icon from starting at login for the current user. Bluetooth itself keeps
# working, and blueman-manager still opens the full settings.
function hide_bluetooth_icon() {
  mkdir -p "$HOME/.config/autostart"
  printf '%s\n' \
    "[Desktop Entry]" \
    "Type=Application" \
    "Name=Blueman Applet" \
    "Exec=blueman-applet" \
    "Hidden=true" > "$HOME/.config/autostart/blueman.desktop"
  echo "Bluetooth tray icon hidden."
}

# Restarts Cinnamon so new settings and extensions load. nohup keeps it alive if the terminal closes.
function restart_cinnamon() {
  nohup cinnamon --replace >/dev/null 2>&1 &
  sleep 2
}
