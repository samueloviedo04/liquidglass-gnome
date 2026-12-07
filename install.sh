#!/usr/bin/env bash
# Instalador de LiquidGlass (tema + extensión Liquid Glass parcheada + ajustes).
#   ./install.sh          Fase 1: respalda lo actual y copia tema, extensión y CSS de GTK.
#   ./install.sh --apply  Fase 2 (después de cerrar sesión y volver a entrar):
#                         activa extensiones, carga los ajustes y el tema del shell.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEME_DST="$HOME/.themes/LiquidGlass"
EXT_UUID="liquid-glass@thinkingcoding1231.gmail.com"
EXT_DST="$HOME/.local/share/gnome-shell/extensions/$EXT_UUID"
USER_THEME_UUID="user-theme@gnome-shell-extensions.gcampax.github.com"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="$HOME/.liquidglass-backup/$STAMP"

phase1() {
  echo "== Fase 1 =="
  mkdir -p "$BACKUP"
  [ -d "$THEME_DST" ] && cp -a "$THEME_DST" "$BACKUP/theme"
  [ -d "$EXT_DST" ] && cp -a "$EXT_DST" "$BACKUP/extension"
  for v in 3.0 4.0; do
    [ -f "$HOME/.config/gtk-$v/gtk.css" ] && cp "$HOME/.config/gtk-$v/gtk.css" "$BACKUP/gtk-$v.css"
  done
  dconf dump /org/gnome/shell/extensions/liquid-glass/ > "$BACKUP/liquid-glass.ini" || true
  dconf dump /org/gnome/shell/extensions/dash-to-dock/ > "$BACKUP/dash-to-dock.ini" || true
  echo "  respaldo en $BACKUP"

  mkdir -p "$HOME/.themes" "$(dirname "$EXT_DST")"
  rm -rf "$THEME_DST" "$EXT_DST"
  cp -a "$REPO/theme/LiquidGlass" "$THEME_DST"
  cp -a "$REPO/extension/$EXT_UUID" "$EXT_DST"
  glib-compile-schemas "$EXT_DST/schemas"
  echo "  tema y extensión copiados"

  mkdir -p "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0"
  cat > "$HOME/.config/gtk-3.0/gtk.css" <<CSS
/* LiquidGlass */
@import url("file://$THEME_DST/gtk-3.0/liquid-glass.css");
@import url("file://$THEME_DST/gtk-3.0/params.css");
@import url("file://$THEME_DST/gtk-3.0/desktop-menu.css");
CSS
  cat > "$HOME/.config/gtk-4.0/gtk.css" <<CSS
/* LiquidGlass */
@import url("file://$THEME_DST/gtk-4.0/liquid-glass.css");
@import url("file://$THEME_DST/gtk-4.0/params.css");
@import url("file://$THEME_DST/gtk-4.0/nautilus-glass.css");
@import url("file://$THEME_DST/gtk-4.0/ptyxis-glass.css");
CSS
  echo "  CSS de GTK enlazado"

  if [ ! -d "/usr/share/gnome-shell/extensions/$USER_THEME_UUID" ] && \
     [ ! -d "$HOME/.local/share/gnome-shell/extensions/$USER_THEME_UUID" ]; then
    echo "  FALTA la extensión User Themes. En Ubuntu: sudo apt install gnome-shell-extensions"
  fi
  echo
  echo "Ahora cierra sesión, vuelve a entrar y ejecuta: ./install.sh --apply"
}

phase2() {
  echo "== Fase 2 =="
  gnome-extensions enable "$USER_THEME_UUID"
  gnome-extensions enable "$EXT_UUID"
  dconf load /org/gnome/shell/extensions/liquid-glass/ < "$REPO/settings/liquid-glass.ini"
  dconf load /org/gnome/shell/extensions/dash-to-dock/ < "$REPO/settings/dash-to-dock.ini"
  dconf load /org/gnome/shell/extensions/user-theme/ < "$REPO/settings/user-theme.ini"
  # Perfil por defecto de Ptyxis: opacidad y paleta.
  P="$(gsettings get org.gnome.Ptyxis default-profile-uuid 2>/dev/null | tr -d "'")"
  if [ -n "$P" ] && [ -f "$REPO/settings/ptyxis-profile.ini" ]; then
    while IFS='=' read -r k v; do
      [ -n "$k" ] && dconf write "/org/gnome/Ptyxis/Profiles/$P/$k" "$v"
    done < "$REPO/settings/ptyxis-profile.ini"
  fi
  # User Themes solo recarga la hoja cuando cambia el nombre.
  dconf write /org/gnome/shell/extensions/user-theme/name "''"
  sleep 1
  dconf write /org/gnome/shell/extensions/user-theme/name "'LiquidGlass'"
  echo "  listo. Si algo no se ve, cierra sesión una vez más."
}

case "${1:-}" in
  --apply) phase2 ;;
  "") phase1 ;;
  *) echo "uso: $0 [--apply]"; exit 1 ;;
esac
