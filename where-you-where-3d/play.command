#!/bin/zsh
# Double-click to play. Needs Godot 4.8 in Applications.
exec /Applications/Godot.app/Contents/MacOS/Godot --path "${0:A:h}"
