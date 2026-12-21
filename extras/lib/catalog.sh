#!/bin/bash
# Catalog helpers for Fajr Extras

EXTRAS_ROOT="${EXTRAS_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
CATALOG_DIR="$EXTRAS_ROOT/catalog"

list_categories() {
  local f
  for f in "$CATALOG_DIR"/*.list; do
    [[ -f $f ]] || continue
    basename "$f" .list
  done
}

list_packages() {
  local cat="$1"
  local file="$CATALOG_DIR/${cat}.list"
  [[ -f $file ]] || return 1
  grep -v '^\s*#' "$file" | grep -v '^\s*$' || true
}

is_installed() {
  pacman -Q "$1" >/dev/null 2>&1
}
