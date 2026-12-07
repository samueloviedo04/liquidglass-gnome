#!/usr/bin/env bash
# Copia al repo el estado actual del tema, la extensión y los ajustes de esta máquina.
# Después: git add -A && git commit -m "..." && git push
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EXT_UUID="liquid-glass@thinkingcoding1231.gmail.com"
rsync -a --delete --exclude backup --exclude __pycache__ "$HOME/.themes/LiquidGlass/" "$REPO/theme/LiquidGlass/"
rsync -a --delete --exclude node_modules "$HOME/.local/share/gnome-shell/extensions/$EXT_UUID/" "$REPO/extension/$EXT_UUID/"
dconf dump /org/gnome/shell/extensions/liquid-glass/ | grep -v '^detected-extra-menus=' > "$REPO/settings/liquid-glass.ini"
dconf dump /org/gnome/shell/extensions/dash-to-dock/ > "$REPO/settings/dash-to-dock.ini"
dconf dump /org/gnome/shell/extensions/user-theme/ > "$REPO/settings/user-theme.ini"
# Opacidad y paleta del perfil por defecto de Ptyxis (el UUID cambia en cada máquina).
P="$(gsettings get org.gnome.Ptyxis default-profile-uuid 2>/dev/null | tr -d "'")"
if [ -n "$P" ]; then
  printf 'opacity=%s\npalette=%s\n' "$(dconf read /org/gnome/Ptyxis/Profiles/$P/opacity)" "$(dconf read /org/gnome/Ptyxis/Profiles/$P/palette)" > "$REPO/settings/ptyxis-profile.ini"
fi
echo "Repo actualizado. Revisa con: git -C \"$REPO\" status"
