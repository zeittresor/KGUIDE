#!/usr/bin/env sh
FASM=${1:-fasm}
"$FASM" KGUIDE.ASM KGUIDE || exit 1
echo "Built KGUIDE for KolibriOS."
