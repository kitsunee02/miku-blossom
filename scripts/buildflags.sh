#!/usr/bin/env bash
# Sourced by env.sh. Reads buildflags.txt and exports its KEY=VALUE lines.
#   [all]      applied to every build
#   [vanilla] / [microg] / [gms]   applied on top of [all] for BUILD_FLAVOR
# A value already set by the caller (workflow input, env) is never overwritten.
apply_buildflags() {
  local file="${REPO_DIR}/buildflags.txt" flavor="${BUILD_FLAVOR:-vanilla}" sec line k v pass
  [[ -f "$file" ]] || return 0
  case "$flavor" in vanilla|microg|gms) ;; *) echo "::error::BUILD_FLAVOR must be vanilla, microg or gms (got '$flavor')" >&2; return 1;; esac
  declare -A F=(); local -a order=()
  for pass in all "$flavor"; do
    sec=""
    while IFS= read -r line || [[ -n "$line" ]]; do
      line="${line%%#*}"
      line="${line#"${line%%[![:space:]]*}"}"; line="${line%"${line##*[![:space:]]}"}"
      [[ -n "$line" ]] || continue
      if [[ "$line" =~ ^\[(.+)\]$ ]]; then sec="${BASH_REMATCH[1]}"; continue; fi
      [[ "$sec" == "$pass" && "$line" == *=* ]] || continue
      k="${line%%=*}"; v="${line#*=}"
      k="${k%"${k##*[![:space:]]}"}"; v="${v#"${v%%[![:space:]]*}"}"
      v="${v%\"}"; v="${v#\"}"
      [[ "$k" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || { echo "::error::buildflags.txt: bad key '$k'" >&2; return 1; }
      [[ -n "${F[$k]+x}" ]] || order+=("$k")
      F[$k]="$v"
    done < "$file"
  done
  for k in "${order[@]}"; do
    [[ -n "${!k:-}" ]] || export "$k=${F[$k]}"
  done
}
apply_buildflags
