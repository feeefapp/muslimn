# dmgbuild settings for the macOS DMG (scripts/release-macos.sh passes app_path and assets via -D).
import os

app_path = defines["app_path"]  # noqa: F821  (provided by dmgbuild)
here = defines["assets"]  # noqa: F821  (installer/macos)

format = "UDZO"
background = os.path.join(here, "background.tiff")
files = [app_path]
symlinks = {"Applications": "/Applications"}
icon_locations = {"Muslimn.app": (165, 205), "Applications": (495, 205)}
window_rect = ((200, 120), (660, 400))
default_view = "icon-view"
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
icon_size = 112
text_size = 13
