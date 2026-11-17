#!/bin/sh
exec pwsh -NoLogo -NoProfile -File "$(dirname -- "$(readlink -f -- "$0")")/add-to-path.ps1" "$@"
