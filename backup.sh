#!/bin/sh
# Copia los addons, el WoW Switcher y el mapa de binds a este repo y lo sube a GitHub.
# Uso: sh backup.sh   (o doble clic en Respaldar.bat)
set -e
cd "$(dirname "$0")"
ADDONS="/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns"
rm -rf addons/CentroDeMando addons/AjustesPorCuenta WoWSwitcher
mkdir -p addons docs
cp -r "$ADDONS/CentroDeMando" "$ADDONS/AjustesPorCuenta" addons/
cp -r /c/Users/migue/WoWSwitcher WoWSwitcher
cp "/c/Users/migue/Documents/Mapa de binds WoW.pdf" docs/ 2>/dev/null || true
git add -A
if git diff --cached --quiet; then echo "Sin cambios."; else git commit -m "Respaldo $(date '+%Y-%m-%d %H:%M')" && git push; fi
