# Project workspace

Do not build, export or package the game unless the user explicitly asks. The user tests directly in Godot.

Use workspace 9 for all visible work on this project, including Godot, game builds, playtests and visual checks. Launch windows directly on workspace 9 in the background. Keep the user's active workspace and keyboard focus unchanged.

Prefer headless commands when no window is needed. For graphical tests, use silent audio unless the user asks to hear the game. Close only the test windows you opened.

If you cannot launch a window on workspace 9 without interrupting the user, continue with headless checks and report any visual checks that remain.

On this Hyprland installation, launch a graphical test with the Lua dispatcher. Replace the command with the actual test command and use absolute paths.

```bash
hyprctl dispatch "hl.dsp.exec_cmd('godot --path /home/cees/Projects/goh-educate-yourself --audio-driver Dummy', {workspace = '9 silent'})"
```
