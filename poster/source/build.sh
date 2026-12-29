#!/bin/zsh
# Makes ../Memory_Heist_Poster.pdf from poster.html
cd "${0:A:h}"; T=$(mktemp -d)
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless --disable-gpu --user-data-dir=$T --enable-logging=stderr --no-pdf-header-footer --print-to-pdf="$T/p.pdf" "file://$PWD/poster.html" 2>&1 | grep CONSOLE
cp $T/p.pdf ../Memory_Heist_Poster.pdf
