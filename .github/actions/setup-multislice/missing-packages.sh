#!/usr/bin/env bash
jq -r '.[] | select(.profile == "default") | .pkgs[] | [.name, (.branch // ""), (.version // ""), (if .link then "git" else "haxelib" end)] | @tsv' .hxpkg | tr -d '\r' | while IFS=$'\t' read -r name ref version kind; do
  folder=$(ls .haxelib 2>/dev/null | grep -ix "${name//./,}" | head -n 1 || true)
  if [ -z "$folder" ]; then
    echo "$name"
    continue
  fi
  if [ "$kind" = "git" ]; then
    current=$(git -C ".haxelib/$folder/git" rev-parse HEAD 2>/dev/null || echo none)
    case "$current" in
      "$ref"*) ;;
      *) echo "$name" ;;
    esac
  elif [ ! -f ".haxelib/$folder/.current" ] && [ ! -f ".haxelib/$folder/.dev" ]; then
    echo "$name"
  fi
done
