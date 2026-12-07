#!/usr/bin/env bash
# LiquidGlass — instalador.
#   ./install.sh          Fase 1: respaldo, extensiones, CSS de apps GTK.
#   ./install.sh --apply  Fase 2 (tras cerrar sesión y volver a entrar):
#                         activa extensiones, tema del shell, dock y desenfoque.
set -euo pipefail

THEME_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEME_NAME="LiquidGlass"
BACKUP_DIR="$THEME_DIR/backup"
EXT_DIR="$HOME/.local/share/gnome-shell/extensions"
USER_THEME_UUID="user-theme@gnome-shell-extensions.gcampax.github.com"
BLUR_UUID="blur-my-shell@aunetx"
DOCK_SCHEMA="org.gnome.shell.extensions.dash-to-dock"
DOCK_KEYS=(transparency-mode background-opacity custom-theme-shrink)
MARKER="/* LiquidGlass */"

shell_major() {
  gnome-shell --version | sed -E 's/[^0-9]*([0-9]+).*/\1/'
}

install_extension() {
  local uuid="$1"
  if [ -d "$EXT_DIR/$uuid" ]; then
    echo "  ya instalada: $uuid"
    return
  fi
  local info path zip
  info="$(curl -fsS -m 30 "https://extensions.gnome.org/extension-info/?uuid=${uuid}&shell_version=$(shell_major)")"
  path="$(printf '%s' "$info" | python3 -c 'import json,sys; print(json.load(sys.stdin)["download_url"])')"
  zip="$(mktemp --suffix=.zip)"
  curl -fsSL -m 120 -o "$zip" "https://extensions.gnome.org${path}"
  gnome-extensions install --force "$zip"
  rm -f "$zip"
  echo "  instalada: $uuid"
}

link_gtk_css() {
  local ver="$1"
  local target="$HOME/.config/gtk-$ver/gtk.css"
  mkdir -p "$(dirname "$target")"
  if [ -e "$target" ] && ! grep -qF "$MARKER" "$target"; then
    echo "  $target ya existe y no es de LiquidGlass; no se toca." >&2
    echo "  Añade a mano: @import url(\"file://$THEME_DIR/gtk-$ver/liquid-glass.css\");" >&2
    return
  fi
  # params.css lo genera configurar.py; va después para que sus valores ganen.
  touch "$THEME_DIR/gtk-$ver/params.css"
  printf '%s\n@import url("file://%s/gtk-%s/liquid-glass.css");\n@import url("file://%s/gtk-%s/params.css");\n' \
    "$MARKER" "$THEME_DIR" "$ver" "$THEME_DIR" "$ver" > "$target"
  echo "  escrito: $target"
}

# Escribe una clave solo si existe en el esquema de la extensión.
ext_set() {
  local uuid="$1" schema="$2" key="$3" value="$4"
  local dir="$EXT_DIR/$uuid/schemas"
  if gsettings --schemadir "$dir" list-keys "$schema" 2>/dev/null | grep -qx "$key"; then
    gsettings --schemadir "$dir" set "$schema" "$key" "$value"
  else
    echo "  (omitida, no existe: $schema $key)"
  fi
}

phase_install() {
  echo "1/3 Respaldo de configuración"
  mkdir -p "$BACKUP_DIR"
  if [ ! -e "$BACKUP_DIR/shell.dconf" ]; then
    dconf dump /org/gnome/shell/ > "$BACKUP_DIR/shell.dconf"
    dconf dump /org/gnome/desktop/interface/ > "$BACKUP_DIR/interface.dconf"
    : > "$BACKUP_DIR/dock.env"
    for key in "${DOCK_KEYS[@]}"; do
      printf '%s=%s\n' "$key" "$(gsettings get "$DOCK_SCHEMA" "$key")" >> "$BACKUP_DIR/dock.env"
    done
    echo "  guardado en $BACKUP_DIR"
  else
    echo "  ya existe, se conserva el original"
  fi

  echo "2/3 Extensiones (nivel usuario)"
  install_extension "$USER_THEME_UUID"
  install_extension "$BLUR_UUID"

  echo "3/3 CSS de apps GTK"
  link_gtk_css 4.0
  link_gtk_css 3.0

  if command -v ptyxis >/dev/null && [ -f "$THEME_DIR/ptyxis/LiquidGlass.palette" ]; then
    echo "Terminal (Ptyxis)"
    [ -e "$BACKUP_DIR/ptyxis.dconf" ] || dconf dump /org/gnome/Ptyxis/ > "$BACKUP_DIR/ptyxis.dconf"
    mkdir -p "$HOME/.local/share/org.gnome.Ptyxis/palettes"
    cp "$THEME_DIR/ptyxis/LiquidGlass.palette" "$HOME/.local/share/org.gnome.Ptyxis/palettes/"
    local profile
    profile="$(gsettings get org.gnome.Ptyxis default-profile-uuid | tr -d "'")"
    [ -n "$profile" ] && dconf write "/org/gnome/Ptyxis/Profiles/$profile/palette" "'$THEME_NAME'"
  fi

  cat <<EOF

Fase 1 lista. Las apps GTK que abras desde ahora ya usan el tema.
Para el shell: cierra sesión, vuelve a entrar y ejecuta:
  $THEME_DIR/install.sh --apply
EOF
}

phase_apply() {
  for uuid in "$USER_THEME_UUID" "$BLUR_UUID"; do
    if ! gnome-extensions list | grep -qx "$uuid"; then
      echo "GNOME Shell aún no ve $uuid. Cierra sesión y vuelve a entrar primero." >&2
      exit 1
    fi
  done

  echo "1/4 Activar extensiones"
  gnome-extensions enable "$USER_THEME_UUID"
  gnome-extensions enable "$BLUR_UUID"

  echo "2/4 Tema del shell"
  dconf write /org/gnome/shell/extensions/user-theme/name "'$THEME_NAME'"

  echo "3/4 Dock"
  gsettings set "$DOCK_SCHEMA" transparency-mode 'FIXED'
  gsettings set "$DOCK_SCHEMA" background-opacity 0.25
  gsettings set "$DOCK_SCHEMA" custom-theme-shrink true

  echo "4/4 Blur my Shell"
  local base="org.gnome.shell.extensions.blur-my-shell"
  ext_set "$BLUR_UUID" "$base" sigma 28
  ext_set "$BLUR_UUID" "$base" brightness 0.72
  ext_set "$BLUR_UUID" "$base.panel" blur true
  ext_set "$BLUR_UUID" "$base.panel" static-blur true
  ext_set "$BLUR_UUID" "$base.panel" override-background false
  ext_set "$BLUR_UUID" "$base.panel" unblur-in-overview true
  ext_set "$BLUR_UUID" "$base.dash-to-dock" blur true
  ext_set "$BLUR_UUID" "$base.dash-to-dock" static-blur true
  ext_set "$BLUR_UUID" "$base.dash-to-dock" override-background false
  ext_set "$BLUR_UUID" "$base.dash-to-dock" corner-radius 15
  ext_set "$BLUR_UUID" "$base.overview" blur true
  ext_set "$BLUR_UUID" "$base.appfolder" blur true
  # Menús, notificaciones y diálogos: desenfoque sí, pero el aspecto lo pone
  # el tema (radios originales de Yaru; el tema no los cambia).
  ext_set "$BLUR_UUID" "$base.popup" blur true
  ext_set "$BLUR_UUID" "$base.popup" preserve-shell-theme true
  ext_set "$BLUR_UUID" "$base.popup" override-background false
  ext_set "$BLUR_UUID" "$base.popup" menu-corner-radius 20
  ext_set "$BLUR_UUID" "$base.popup" quick-settings-corner-radius 36
  ext_set "$BLUR_UUID" "$base.popup" notification-corner-radius 16
  ext_set "$BLUR_UUID" "$base.popup" dialog-corner-radius 18
  ext_set "$BLUR_UUID" "$base.popup" osd-corner-radius 32
  # Desenfoque de ventanas de apps: caro en GPU integrada, apagado.
  ext_set "$BLUR_UUID" "$base.applications" blur false
  # Vidrio líquido: pipelines con refracción, brillo de borde y grano
  # (efecto "Liquid Glass" de Blur my Shell). Solo actúan con desenfoque
  # estático, por eso los menús pasan a static-blur.
  if [ -f "$THEME_DIR/blur-pipelines.gvariant" ]; then
    ext_set "$BLUR_UUID" "$base" pipelines "$(cat "$THEME_DIR/blur-pipelines.gvariant")"
    ext_set "$BLUR_UUID" "$base.panel" pipeline pipeline_lg_panel
    ext_set "$BLUR_UUID" "$base.dash-to-dock" pipeline pipeline_lg_dock
    ext_set "$BLUR_UUID" "$base.popup" pipeline pipeline_lg_popup
    ext_set "$BLUR_UUID" "$base.popup" static-blur true
  fi

  echo
  echo "Listo. Para revertir: $THEME_DIR/uninstall.sh"
}

case "${1:-}" in
  --apply) phase_apply ;;
  "") phase_install ;;
  *) echo "Uso: $0 [--apply]" >&2; exit 2 ;;
esac
