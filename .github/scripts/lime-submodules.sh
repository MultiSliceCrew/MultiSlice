#!/usr/bin/env bash
set -u
lime="${1:-.haxelib/lime/git}"
cd "$lime" || exit 1
git submodule sync --recursive >/dev/null 2>&1 || true

refetch() {
  local path="$1"
  echo "Fetching $path at $(git ls-tree HEAD "$path" | awk '{print $3}')"
  git submodule deinit -q -f -- "$path" >/dev/null 2>&1 || true
  rm -rf "$path" ".git/modules/$path"
  if ! git submodule update -q --init --recursive --force --depth 1 -- "$path"; then
    rm -rf "$path" ".git/modules/$path"
    git submodule update -q --init --recursive --force -- "$path" || echo "Could not fetch $path"
  fi
}

git config -f .gitmodules --get-regexp '^submodule\..*\.path$' | awk '{print $2}' > "${RUNNER_TEMP:-/tmp}/lime-submodule-paths"
while read -r path; do
  expected=$(git ls-tree HEAD "$path" | awk '{print $3}')
  [ -n "$expected" ] || continue
  current=$(git -C "$path" rev-parse HEAD 2>/dev/null || true)
  top=$(git -C "$path" rev-parse --show-toplevel 2>/dev/null || true)
  if [ "$current" = "$expected" ] && [ -n "$top" ] && [ "$(cd "$path" && pwd -P)" = "$(cd "$top" && pwd -P)" ]; then
    if [ -n "$(git -C "$path" status --porcelain --untracked-files=no 2>/dev/null)" ]; then
      echo "Restoring changed or deleted files in $path"
      git -C "$path" reset -q --hard HEAD 2>/dev/null </dev/null || refetch "$path" </dev/null
    fi
    continue
  fi
  refetch "$path" </dev/null
done < "${RUNNER_TEMP:-/tmp}/lime-submodule-paths"

check() {
  local missing=0
  for entry in "project/lib/sdl:include/SDL3/SDL.h" "project/lib/cairo:src/cairo.h" "project/lib/freetype:include/ft2build.h"; do
    local path="${entry%%:*}"
    local file="${entry#*:}"
    if [ ! -f "$path/$file" ]; then
      if [ "${1:-}" = "repair" ]; then
        echo "Missing $path/$file, fetching $path again"
        refetch "$path"
      else
        echo "Missing $path/$file"
      fi
      missing=1
    fi
  done
  return $missing
}

check repair || check || exit 1
if git submodule status | grep -q '^-'; then
  git submodule status | grep '^-' | sed 's/^/Not fetched: /'
  exit 1
fi
