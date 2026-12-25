#!/bin/bash
# Takes the multitool off the connected phone and puts the previous settings back.
exec "$(dirname "$0")/scripts/qin.sh" uninstall
