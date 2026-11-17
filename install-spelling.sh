#!/bin/sh
exec pwsh -NoLogo -NoProfile -File "$(dirname -- "$(readlink -f -- "$0")")/install-spelling.ps1" "$@"
