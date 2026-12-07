#!/usr/bin/env python3
"""LiquidGlass — ajustes visuales del tema.

Guarda los valores en params.json y genera a partir de ellos:
  gtk-4.0/params.css y gtk-3.0/params.css  (se importan después de liquid-glass.css)
  un bloque marcado al final de gnome-shell/gnome-shell.css
  blur-pipelines.gvariant                  (y la clave pipelines de Blur my Shell)
  la opacidad de los perfiles de Ptyxis    (dconf)
Los archivos base del tema no se reescriben: todo lo generado va encima.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Adw", "1")
from gi.repository import Adw, Gdk, GLib, Gtk  # noqa: E402

THEME = Path(__file__).resolve().parent
THEME_NAME = "LiquidGlass"
MARKER = "/* LiquidGlass */"
PARAMS_FILE = THEME / "params.json"
SHELL_CSS = THEME / "gnome-shell" / "gnome-shell.css"
PIPELINES_FILE = THEME / "blur-pipelines.gvariant"
SHELL_BEGIN = "/* >>> LiquidGlass params (generado por configurar.py, no editar) */"
SHELL_END = "/* <<< LiquidGlass params */"
BLUR_SCHEMA_DIR = (
    Path.home() / ".local/share/gnome-shell/extensions/blur-my-shell@aunetx/schemas"
)
BLUR_SCHEMA = "org.gnome.shell.extensions.blur-my-shell"
DOCK_SCHEMA = "org.gnome.shell.extensions.dash-to-dock"
USER_THEME_KEY = "/org/gnome/shell/extensions/user-theme/name"

# (clave, destino, título, subtítulo, mínimo, máximo, paso, valor por defecto)
PAGES = [
    ("apps", "Apps", "applications-system-symbolic", [
        ("Opacidad", "Las apps abiertas toman el cambio al reabrirlas. "
                     "Esta ventana lo muestra al instante.", [
            ("win_alpha", "gtk", "Ventana", "Fondo general de la ventana", 0.5, 1, 0.01, 0.96),
            ("view_alpha", "gtk", "Contenido", "Listas y vistas de archivos", 0.5, 1, 0.01, 0.97),
            ("side_alpha", "gtk", "Barra lateral", "", 0.5, 1, 0.01, 0.90),
        ]),
        ("Terminal", "Fondo de Ptyxis; cambia al instante.", [
            ("term_alpha", "term", "Opacidad", "", 0.2, 1, 0.01, 0.96),
        ]),
        ("Vidrio", "", [
            ("btn_glass", "gtk", "Botones", "Brillo del fondo de los botones", 0, 0.3, 0.01, 0.10),
            ("win_border", "gtk", "Borde de ventana", "Línea clara alrededor", 0, 0.4, 0.01, 0.14),
        ]),
    ]),
    ("shell", "Escritorio", "user-desktop-symbolic", [
        ("Opacidad", "Al soltar el control el tema del escritorio se recarga "
                     "(parpadea un instante).", [
            ("panel_alpha", "shell", "Panel superior", "", 0, 1, 0.01, 0.20),
            ("dock_alpha", "shell", "Dock", "", 0, 1, 0.01, 0.25),
            ("menu_alpha", "shell", "Menús", "", 0, 1, 0.01, 0.46),
            ("notif_alpha", "shell", "Notificaciones", "", 0, 1, 0.01, 0.50),
            ("dialog_alpha", "shell", "Diálogos", "", 0, 1, 0.01, 0.56),
            ("osd_alpha", "shell", "OSD y cambiador de ventanas", "", 0, 1, 0.01, 0.48),
        ]),
        ("Vidrio", "", [
            ("glass_border", "shell", "Borde", "Línea clara de menús, avisos y dock",
             0, 0.6, 0.01, 0.22),
        ]),
    ]),
    ("blur", "Desenfoque", "preferences-system-symbolic", [
        ("Panel superior", "", [
            ("panel_radius", "blur", "Desenfoque", "", 0, 100, 1, 34),
            ("panel_brightness", "blur", "Brillo", "", 0, 1, 0.01, 0.74),
        ]),
        ("Dock", "", [
            ("dock_radius", "blur", "Desenfoque", "", 0, 100, 1, 22),
            ("dock_brightness", "blur", "Brillo", "", 0, 1, 0.01, 0.82),
            ("dock_strength", "blur", "Refracción", "Cuánto deforma el fondo en el borde",
             0, 1, 0.01, 0.50),
            ("dock_gloss", "blur", "Reflejo", "", 0, 1, 0.01, 0.60),
        ]),
        ("Menús, avisos y diálogos", "", [
            ("popup_radius", "blur", "Desenfoque", "", 0, 100, 1, 30),
            ("popup_brightness", "blur", "Brillo", "", 0, 1, 0.01, 0.70),
            ("popup_strength", "blur", "Refracción", "Cuánto deforma el fondo en el borde",
             0, 1, 0.01, 0.42),
            ("popup_gloss", "blur", "Reflejo", "", 0, 1, 0.01, 0.50),
        ]),
    ]),
]

SPECS = {p[0]: p for _, _, _, groups in PAGES for _, _, params in groups for p in params}
DEFAULTS = {key: spec[7] for key, spec in SPECS.items()}

NOT_GTK4 = (":not(.flat):not(.suggested-action):not(.destructive-action)"
            ":not(.opaque):not(.image-button):not(.titlebutton)")
NOT_GTK3 = ":not(.flat):not(.suggested-action):not(.destructive-action):not(.titlebutton)"


def a(value):
    """Alfa acotado a 0..1 con dos decimales."""
    return f"{min(max(value, 0.0), 1.0):.2f}"


def load_params():
    params = dict(DEFAULTS)
    try:
        saved = json.loads(PARAMS_FILE.read_text())
    except (OSError, ValueError):
        return params
    for key, value in saved.items():
        if key in SPECS and isinstance(value, (int, float)):
            params[key] = min(max(value, SPECS[key][4]), SPECS[key][5])
    return params


# ---------- Generadores ----------

def gtk4_css(p):
    win, view, side = a(p["win_alpha"]), a(p["view_alpha"]), a(p["side_alpha"])
    side_bd = a(p["side_alpha"] - 0.02)
    g = p["btn_glass"]
    return f"""/* Generado por configurar.py — no editar. */
@define-color window_bg_color rgba(30, 30, 38, {win});
@define-color view_bg_color rgba(24, 24, 31, {view});
@define-color sidebar_bg_color rgba(40, 40, 50, {side});
@define-color sidebar_backdrop_color rgba(40, 40, 50, {side_bd});

:root {{
  --window-bg-color: rgba(30, 30, 38, {win});
  --view-bg-color: rgba(24, 24, 31, {view});
  --sidebar-bg-color: rgba(40, 40, 50, {side});
  --sidebar-backdrop-color: rgba(40, 40, 50, {side_bd});
}}

window.background:not(.ptyxis-window) {{
  background-color: rgba(30, 30, 38, {win});
}}

window.csd {{
  box-shadow: 0 0 0 1px rgba(255, 255, 255, {a(p["win_border"])}),
              0 18px 48px rgba(0, 0, 0, 0.45);
}}

window.csd:backdrop {{
  box-shadow: 0 0 0 1px rgba(255, 255, 255, {a(p["win_border"] * 0.65)}),
              0 10px 28px rgba(0, 0, 0, 0.30);
}}

button{NOT_GTK4} {{
  background-color: rgba(255, 255, 255, {a(g)});
}}

button{NOT_GTK4}:hover {{
  background-color: rgba(255, 255, 255, {a(g + 0.05)});
}}

button{NOT_GTK4}:active,
button{NOT_GTK4}:checked {{
  background-color: rgba(255, 255, 255, {a(g + 0.12)});
}}
"""


def gtk3_css(p):
    g = p["btn_glass"]
    return f"""/* Generado por configurar.py — no editar. */
window.background.csd,
dialog.background.csd {{
  background-color: rgba(30, 30, 38, {a(p["win_alpha"])});
}}

decoration {{
  box-shadow: 0 0 0 1px rgba(255, 255, 255, {a(p["win_border"])}),
              0 18px 48px rgba(0, 0, 0, 0.45);
}}

decoration:backdrop {{
  box-shadow: 0 0 0 1px rgba(255, 255, 255, {a(p["win_border"] * 0.65)}),
              0 10px 28px rgba(0, 0, 0, 0.30);
}}

.sidebar,
placessidebar,
placessidebar list {{
  background-color: rgba(40, 40, 50, {a(p["side_alpha"])});
}}

button{NOT_GTK3} {{
  background-color: rgba(255, 255, 255, {a(g)});
}}

button{NOT_GTK3}:hover {{
  background-color: rgba(255, 255, 255, {a(g + 0.05)});
}}

button{NOT_GTK3}:active,
button{NOT_GTK3}:checked {{
  background-color: rgba(255, 255, 255, {a(g + 0.12)});
}}
"""


def shell_block(p):
    border = a(p["glass_border"])

    def glass(selector, alpha):
        return f"""{selector} {{
  background-color: rgba(34, 34, 42, {a(alpha)});
  background-gradient-start: rgba(62, 62, 78, {a(alpha + 0.04)});
  background-gradient-end: rgba(24, 24, 32, {a(alpha - 0.04)});
  border: 1px solid rgba(255, 255, 255, {border}); }}
"""

    return f"""{SHELL_BEGIN}
#panel {{
  background-color: rgba(20, 20, 26, {a(p["panel_alpha"])}) !important; }}

{glass(".popup-menu-content, .candidate-popup-content", p["menu_alpha"])}
{glass(".message.notification-banner", p["notif_alpha"])}
{glass(".modal-dialog", p["dialog_alpha"])}
{glass(".switcher-list, .osd-window, .workspace-switcher, .screenshot-ui-panel, .resize-popup",
       p["osd_alpha"])}
{SHELL_END}
"""


def shell_css(text, p):
    """Devuelve gnome-shell.css con el bloque generado sustituido (o añadido al final)."""
    start, end = text.find(SHELL_BEGIN), text.find(SHELL_END)
    if start != -1 and end != -1:
        text = text[:start] + text[end + len(SHELL_END):]
    return text.rstrip("\n") + "\n\n" + shell_block(p)


def pipelines_text(text, p):
    """Sustituye los valores ajustables dentro de cada pipeline LiquidGlass."""
    for name in ("panel", "dock", "popup"):
        start = text.find(f"'pipeline_lg_{name}'")
        if start == -1:
            continue
        end = text.find("'pipeline_", start + 1)
        end = len(text) if end == -1 else end
        segment = text[start:end]
        for field in ("radius", "brightness", "strength", "gloss"):
            key = f"{name}_{field}"
            if key not in p:
                continue
            value = str(int(round(p[key]))) if field == "radius" else f"{p[key]:.2f}"
            # count=1: el primer 'radius' es el del desenfoque; el de 'corner' no se toca.
            segment = re.sub(rf"('{field}': <)[0-9.]+(>)", rf"\g<1>{value}\g<2>",
                             segment, count=1)
        text = text[:start] + segment + text[end:]
    return text


# ---------- Aplicar ----------

def run(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True)


def ensure_gtk_import(ver):
    """Añade params.css al gtk.css del usuario si ese archivo es el de LiquidGlass."""
    target = Path.home() / f".config/gtk-{ver}/gtk.css"
    try:
        text = target.read_text()
    except OSError:
        return
    line = f'@import url("file://{THEME}/gtk-{ver}/params.css");'
    if MARKER in text and line not in text:
        target.write_text(text.rstrip("\n") + "\n" + line + "\n")


def write_gtk(p):
    (THEME / "gtk-4.0" / "params.css").write_text(gtk4_css(p))
    (THEME / "gtk-3.0" / "params.css").write_text(gtk3_css(p))
    ensure_gtk_import("4.0")
    ensure_gtk_import("3.0")


def write_shell(p):
    SHELL_CSS.write_text(shell_css(SHELL_CSS.read_text(), p))
    run("gsettings", "set", DOCK_SCHEMA, "background-opacity", a(p["dock_alpha"]))
    # user-theme solo recarga la hoja cuando cambia el nombre: se quita y se repone.
    if run("dconf", "read", USER_THEME_KEY).stdout.strip() != f"'{THEME_NAME}'":
        return

    def restore():
        run("dconf", "write", USER_THEME_KEY, f"'{THEME_NAME}'")
        return GLib.SOURCE_REMOVE

    run("dconf", "write", USER_THEME_KEY, "''")
    GLib.timeout_add(150, restore)


def write_blur(p):
    text = pipelines_text(PIPELINES_FILE.read_text(), p)
    PIPELINES_FILE.write_text(text)
    if BLUR_SCHEMA_DIR.is_dir():
        run("gsettings", "--schemadir", str(BLUR_SCHEMA_DIR), "set", BLUR_SCHEMA,
            "pipelines", text.strip())


def write_term(p):
    uuids = run("gsettings", "get", "org.gnome.Ptyxis", "profile-uuids").stdout
    for uuid in re.findall(r"'([0-9a-f]+)'", uuids):
        run("dconf", "write", f"/org/gnome/Ptyxis/Profiles/{uuid}/opacity",
            f"{p['term_alpha']:.2f}")


WRITERS = {"gtk": write_gtk, "shell": write_shell, "blur": write_blur, "term": write_term}


# ---------- Interfaz ----------

class Window(Adw.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="LiquidGlass", default_width=640,
                         default_height=720)
        self.params = load_params()
        self.adjustments = {}
        self.pending = set()
        self.timer = 0

        self.preview = Gtk.CssProvider()
        Gtk.StyleContext.add_provider_for_display(
            Gdk.Display.get_default(), self.preview, Gtk.STYLE_PROVIDER_PRIORITY_USER + 1)
        self.preview.load_from_string(gtk4_css(self.params))

        stack = Adw.ViewStack()
        for page_id, title, icon, groups in PAGES:
            page = Adw.PreferencesPage()
            for group_title, description, params in groups:
                group = Adw.PreferencesGroup(title=group_title, description=description)
                for spec in params:
                    group.add(self.build_row(spec))
                page.add(group)
            stack.add_titled_with_icon(page, page_id, title, icon)

        reset = Gtk.Button(label="Restablecer",
                           tooltip_text="Volver a los valores originales del tema")
        reset.connect("clicked", self.on_reset)

        header = Adw.HeaderBar(title_widget=Adw.ViewSwitcher(
            stack=stack, policy=Adw.ViewSwitcherPolicy.WIDE))
        header.pack_start(reset)

        view = Adw.ToolbarView(content=stack)
        view.add_top_bar(header)
        self.set_content(view)
        self.connect("close-request", self.on_close)

        if not (THEME / "gtk-4.0" / "params.css").exists():
            write_gtk(self.params)

    def build_row(self, spec):
        key, target, title, subtitle, low, high, step, _default = spec
        row = Adw.ActionRow(title=title, subtitle=subtitle)
        adjustment = Gtk.Adjustment(value=self.params[key], lower=low, upper=high,
                                    step_increment=step, page_increment=step * 5)
        scale = Gtk.Scale(orientation=Gtk.Orientation.HORIZONTAL, adjustment=adjustment,
                          draw_value=False, valign=Gtk.Align.CENTER)
        scale.set_size_request(240, -1)
        label = Gtk.Label(width_chars=4, xalign=1)
        label.add_css_class("numeric")
        label.add_css_class("dim-label")

        def changed(adj):
            value = round(adj.get_value()) if step >= 1 else round(adj.get_value(), 2)
            label.set_label(str(value) if step >= 1 else f"{value:.2f}")
            if self.params[key] != value:
                self.params[key] = value
                self.schedule(target)

        adjustment.connect("value-changed", changed)
        changed(adjustment)
        row.add_suffix(scale)
        row.add_suffix(label)
        self.adjustments[key] = adjustment
        return row

    def schedule(self, target):
        if target == "gtk":
            self.preview.load_from_string(gtk4_css(self.params))
        self.pending.add(target)
        if self.timer:
            GLib.source_remove(self.timer)
        self.timer = GLib.timeout_add(500, self.flush)

    def flush(self):
        self.timer = 0
        PARAMS_FILE.write_text(json.dumps(self.params, indent=2) + "\n")
        for target in sorted(self.pending):
            try:
                WRITERS[target](self.params)
            except OSError as error:
                print(f"LiquidGlass: no se pudo aplicar {target}: {error}", file=sys.stderr)
        self.pending.clear()
        return GLib.SOURCE_REMOVE

    def on_reset(self, _button):
        for key, adjustment in self.adjustments.items():
            adjustment.set_value(DEFAULTS[key])

    def on_close(self, _window):
        if self.timer:
            GLib.source_remove(self.timer)
            self.flush()
        return False


def main():
    app = Adw.Application(application_id="io.github.liquidglass.Configurar")
    app.connect("activate", lambda application: (
        application.get_active_window() or Window(application)).present())
    return app.run(sys.argv)


if __name__ == "__main__":
    sys.exit(main())
