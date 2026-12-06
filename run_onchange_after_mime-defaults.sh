#!/bin/sh
# mimeapps.list stays unmanaged: apps register their own URL handlers in it
set -eu
xdg-mime default ai.storyteller.pdfcraft.desktop application/pdf
