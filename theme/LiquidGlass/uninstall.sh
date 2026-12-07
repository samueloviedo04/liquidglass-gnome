#!/usr/bin/env bash
# LiquidGlass — revertir. Devuelve shell, dock y apps GTK a como estaban.
# No borra el tema ni las extensiones; solo las deja apagadas.
#   ./uninstall.sh --purge   además desinstala las dos extensiones.
set -euo pipefail

THEME_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$THEME_DIR/backup"
USER_THEME_UUID="user-theme@gnome-shell-extensions.gcampax.github.com"
BLUR_UUID="blur-my-shell@aunetx"
DOCK_SCHEMA="org.gnome.shell.extensions.dash-to-dock"
MARKER="/* LiquidGlass */"

echo "1/4 Tema del shell"
dconf reset /org/gnome/shell/extensions/user-theme/name

echo "2/4 Extensiones"
for uuid in "$BLUR_UUID" "$USER_THEME_UUID"; do
  gnome-extensions disable "$uuid" 2>/dev/null || true
  if [ "${1:-}" = "--purge" ]; then
    gnome-extensions uninstall "$uuid" 2>/dev/null || true
  fi
done

echo "3/4 Dock"
if [ -f "$BACKUP_DIR/dock.env" ]; then
  while IFS='=' read -r key value; do
    [ -n "$key" ] && gsettings set "$DOCK_SCHEMA" "$key" "$value"
  done < "$BACKUP_DIR/dock.env"
else
  for key in transparency-mode background-opacity custom-theme-shrink; do
    gsettings reset "$DOCK_SCHEMA" "$key"
  done
fi

echo "4/4 CSS de apps GTK"
for ver in 4.0 3.0; do
  target="$HOME/.config/gtk-$ver/gtk.css"
  if [ -f "$target" ] && grep -qF "$MARKER" "$target"; then
    rm -f "$target"
    echo "  eliminado: $target"
  fi
done

if command -v ptyxis >/dev/null; then
  echo "Terminal (Ptyxis)"
  profile="$(gsettings get org.gnome.Ptyxis default-profile-uuid | tr -d "'")"
  if [ -n "$profile" ] && [ "$(dconf read "/org/gnome/Ptyxis/Profiles/$profile/palette")" = "'LiquidGlass'" ]; then
    dconf reset "/org/gnome/Ptyxis/Profiles/$profile/palette"
    dconf reset "/org/gnome/Ptyxis/Profiles/$profile/opacity"
  fi
  rm -f "$HOME/.local/share/org.gnome.Ptyxis/palettes/LiquidGlass.palette"
fi

echo
echo "Revertido. Reabre las apps GTK para ver el cambio."
