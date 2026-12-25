#!/bin/bash
# Installs the multitool on the connected phone; scripts/qin.sh says what the options do.
exec "$(dirname "$0")/scripts/qin.sh" install "$@"
