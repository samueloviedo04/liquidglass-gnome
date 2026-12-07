# LiquidGlass para GNOME

Mi configuración de escritorio estilo "liquid glass" para GNOME (probada en Ubuntu con GNOME 50.1, Wayland):

- **Tema** `LiquidGlass` (`~/.themes/LiquidGlass`): CSS de GNOME Shell y de apps GTK 3/4, más `configurar.py` para regenerar valores.
- **Extensión** [Liquid Glass](https://github.com/ryohsuke1231/liquid-glass) (`liquid-glass@thinkingcoding1231.gmail.com`) **con parches propios** (ver abajo).
- **Ajustes** de la extensión, del dock (Ubuntu Dock / Dash to Dock) y de User Themes, exportados con `dconf`.

![Menú del escritorio y Archivos con LiquidGlass](screenshots/escritorio.png)

## Requisitos

- GNOME Shell 46–51 (Ubuntu 24.04 o posterior).
- Extensión **User Themes**: `sudo apt install gnome-shell-extensions`
- `git`, `glib-compile-schemas` (viene con GNOME), `dconf`.

## Instalación

```bash
git clone https://github.com/samueloviedo04/liquidglass-gnome.git
cd liquidglass-gnome
./install.sh            # fase 1: respalda lo actual y copia tema, extensión y CSS de GTK
```

Cierra sesión y vuelve a entrar (en Wayland GNOME solo carga extensiones nuevas al iniciar sesión). Luego:

```bash
cd liquidglass-gnome
./install.sh --apply    # fase 2: activa extensiones, carga ajustes y tema del shell
```

Si algo no se ve bien, cierra sesión una vez más.

Los cambios de CSS de GTK solo se ven al reabrir la app. Para Archivos: `pkill -x nautilus` y ábrelo de nuevo (`nautilus -q` a veces no lo cierra). Para Ptyxis: cierra todas sus ventanas.

> En modo claro, el tinte de la extensión sigue siendo oscuro (no cambia solo). Cámbialo a mano si usas modo claro: `application-tint-color '#ffffff'`, `application-tint-strength 0.06`.

> No uses el `install.sh` que está dentro de `theme/LiquidGlass/`: ese descarga la extensión original de extensions.gnome.org y perderías los parches.

### Respaldo y desinstalación

La fase 1 guarda lo que había antes en `~/.liquidglass-backup/<fecha>/`. Para volver atrás:

```bash
B=~/.liquidglass-backup/<fecha>
gnome-extensions disable liquid-glass@thinkingcoding1231.gmail.com
rm -rf ~/.themes/LiquidGlass ~/.local/share/gnome-shell/extensions/liquid-glass@thinkingcoding1231.gmail.com
[ -d $B/theme ] && cp -a $B/theme ~/.themes/LiquidGlass
[ -d $B/extension ] && cp -a $B/extension ~/.local/share/gnome-shell/extensions/liquid-glass@thinkingcoding1231.gmail.com
cp $B/gtk-3.0.css ~/.config/gtk-3.0/gtk.css; cp $B/gtk-4.0.css ~/.config/gtk-4.0/gtk.css
dconf load /org/gnome/shell/extensions/liquid-glass/ < $B/liquid-glass.ini
dconf load /org/gnome/shell/extensions/dash-to-dock/ < $B/dash-to-dock.ini
```

## Guardar cambios nuevos

Cuando ajustes algo en tu escritorio:

```bash
./update.sh
git add -A && git commit -m "Ajustes" && git push
```

## Qué está personalizado

**Ajustes (`settings/liquid-glass.ini`)**
- Menús del dock con glass y "crecimiento" desde el dock (`dock-menus-grow`).
- Menús de la barra superior que crecen desde la barra (`top-bar-menus-grow`).
- Menú del escritorio (DING) con glass oscuro: tinte `#1c1c24` al 45 %, desenfoque 8, esquinas 20.

- Perfil "lente" en todo el vidrio: refracción 20, brillo 0.3, reflejo 0.2, separación de colores 0.1; dock y barra con desenfoque 1.
- Vidrio de ventanas solo para **Archivos** (`org.gnome.Nautilus`) y **Ptyxis** (`org.gnome.Ptyxis`): tinte `#141418` al 78 %, desenfoque 20, saturación 1.2. No se aplica a todas las ventanas (`application-glass-all-windows=false`).
- Ptyxis: opacidad del perfil 0.5 (`settings/ptyxis-profile.ini`, se aplica al perfil por defecto).

**Tema**
- `gnome-shell/gnome-shell.css`: etiquetas del dock (`.dash-label`) redondeadas.
- `gtk-4.0/nautilus-glass.css`: Archivos translúcido (selector `window.view`: Nautilus 50 no tiene clase propia), con variantes para modo claro y oscuro.
- `gtk-4.0/ptyxis-glass.css`: cabecera y pestañas de Ptyxis transparentes.
- `gtk-3.0/desktop-menu.css`: fondo transparente para el menú del escritorio, para que se vea el glass. Mantiene las medidas de la sombra de Yaru: si cambian, GNOME cierra los submenús ("popup placed outside of parent window").

**Parches a la extensión** (en `dist/` y `src/`; se pierden si la extensión se actualiza desde extensions.gnome.org)
- `growthBars`: el recuadro auxiliar de la curva de unión ya no tapa la esquina redondeada de las etiquetas del dock.
- `applicationManager`: los submenús del menú del escritorio se unen al glass del menú padre con una curva (continuidad), y el submenú no dibuja glass propio.

La extensión original es de [ryohsuke1231/liquid-glass](https://github.com/ryohsuke1231/liquid-glass); este repo solo guarda una copia modificada para uso personal.
