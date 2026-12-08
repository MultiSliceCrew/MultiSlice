#!/usr/bin/env bash
set -u
lime="${1:-.haxelib/lime/git}"
cd "$lime" || exit 1
git submodule sync --recursive >/dev/null 2>&1 || true
git config -f .gitmodules --get-regexp '^submodule\..*\.path$' | while read -r _ path; do
  expected=$(git ls-tree HEAD "$path" | awk '{print $3}')
  [ -n "$expected" ] || continue
  current=$(git -C "$path" rev-parse HEAD 2>/dev/null || true)
  top=$(git -C "$path" rev-parse --show-toplevel 2>/dev/null || true)
  if [ "$current" = "$expected" ] && [ "$(cd "$path" && pwd -P)" = "$(cd "$top" 2>/dev/null && pwd -P)" ]; then
    continue
  fi
  echo "Fetching $path at $expected"
  git submodule deinit -q -f -- "$path" >/dev/null 2>&1 || true
  rm -rf "$path" ".git/modules/$path"
  if ! git submodule update -q --init --recursive --force --depth 1 -- "$path"; then
    rm -rf "$path" ".git/modules/$path"
    git submodule update -q --init --recursive --force -- "$path" || echo "Could not fetch $path"
  fi
done
missing=0
if git submodule status | grep -q '^-'; then
  git submodule status | grep '^-' | sed 's/^/Not fetched: /'
  missing=1
fi
for header in project/lib/sdl/include/SDL3/SDL.h project/lib/cairo/src/cairo.h project/lib/freetype/include/ft2build.h; do
  if [ ! -f "$header" ]; then
    echo "Missing $header"
    missing=1
  fi
done
exit $missing
