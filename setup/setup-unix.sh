#!/bin/sh
# SETUP FOR MAC AND LINUX SYSTEMS
set -e

if ! command -v haxe >/dev/null 2>&1; then
	echo "Haxe is required. Install Haxe 4.2.5 or newer before running setup."
	exit 1
fi

if ! command -v haxelib >/dev/null 2>&1; then
	echo "haxelib is required. Reinstall or repair Haxe before running setup."
	exit 1
fi

script_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
project_dir=$(CDPATH= cd -- "$script_dir/.." && pwd)
cd "$project_dir"

mkdir -p "$HOME/haxelib"
haxelib setup "$HOME/haxelib"
haxe -cp ./setup -D analyzer-optimize -main Main --interp
