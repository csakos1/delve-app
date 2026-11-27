#!/usr/bin/env python3
"""One-off Linux runner settings, after `flutter create --platforms linux .`:

- the window title "Delve" (the template writes the project name, "delve");
- no GTK header bar under Hyprland (a tiling compositor: the bar is only a
  wasted strip with a close button; GNOME keeps it);
- a default size closer to the app's layout than 1280 × 720;
- one instance: a second launch brings the running window to the front
  instead of opening a second Delve (two windows would be two sockets of one
  device and every desktop notification twice).

Idempotent: a second run changes nothing.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "linux" / "runner" / "my_application.cc"
MARK = "HYPRLAND_INSTANCE_SIGNATURE"
ONE = "One instance (Delve)"

ONE_ACTIVATE = """  // One instance (Delve): a second launch activates this one - its window
  // comes to the front, no second window and no second engine.
  GList* open = gtk_application_get_windows(GTK_APPLICATION(application));
  if (open != nullptr) {
    gtk_window_present(GTK_WINDOW(open->data));
    return;
  }
"""

ONE_REMOTE = """  // One instance (Delve): this was a second launch, the running one has been
  // told to show its window. A Wayland compositor may refuse that without an
  // activation token (Hyprland marks the window urgent instead), so under
  // Hyprland the window is focused by its class; errors do not matter.
  if (g_application_get_is_remote(application) &&
      g_getenv("HYPRLAND_INSTANCE_SIGNATURE") != nullptr) {
    g_spawn_command_line_async(
        "hyprctl dispatch focuswindow class:^(" APPLICATION_ID ")$", nullptr);
  }
"""


def main() -> int:
    if not APP.exists():
        print(f"{APP} is missing: run `flutter create --platforms linux .` first")
        return 1
    s = APP.read_text()
    before = s

    s = s.replace('set_title(header_bar, "delve")', 'set_title(header_bar, "Delve")')
    s = s.replace('set_title(window, "delve")', 'set_title(window, "Delve")')

    if MARK not in s:
        anchor = re.search(r"gboolean use_header_bar = TRUE;\n(?:.*\n)*?#endif\n", s)
        if anchor:
            s = (
                s[: anchor.end()]
                + "  // Hyprland tiles: no client-side title bar (Delve)\n"
                + f'  if (g_getenv("{MARK}") != nullptr) {{\n'
                + "    use_header_bar = FALSE;\n"
                + "  }\n"
                + s[anchor.end() :]
            )
        else:
            print("warning: the header-bar block was not found – title bar left as it is")

    s = re.sub(
        r"gtk_window_set_default_size\(window, \d+, \d+\);",
        "gtk_window_set_default_size(window, 1100, 860);",
        s,
    )

    if ONE not in s:
        window = re.search(r"  GtkWindow\* window =\n", s)
        activated = "  g_application_activate(application);\n"
        if window and activated in s and "G_APPLICATION_NON_UNIQUE" in s:
            s = s[: window.start()] + ONE_ACTIVATE + s[window.start() :]
            s = s.replace(activated, activated + ONE_REMOTE, 1)
            s = s.replace("G_APPLICATION_NON_UNIQUE", "G_APPLICATION_DEFAULT_FLAGS")
        else:
            print("warning: the runner looks different – it still opens a window per launch")

    if s == before:
        print(f"{APP.relative_to(ROOT)}: already set")
    else:
        APP.write_text(s)
        print(f"{APP.relative_to(ROOT)}: updated")
    for line in s.splitlines():
        if "set_title" in line or MARK in line or "default_size" in line or "G_APPLICATION_DEFAULT_FLAGS" in line:
            print("  " + line.strip())
    return 0


if __name__ == "__main__":
    sys.exit(main())
