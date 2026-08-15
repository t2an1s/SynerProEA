#!/usr/bin/env bash
# Copy SweepRev_Trader.ex5 from Downloads into every local Wine/CrossOver MT5 Experts folder.
# Intended to run on the Mac that has the .ex5 and the open MT5 instance.

set -euo pipefail

EA_NAME="SweepRev_Trader.ex5"
SEARCH_ROOTS=(
  "${HOME}/Downloads"
  "${HOME}/Desktop"
  "${HOME}/Documents"
)

PREFIX_ROOTS=(
  "${HOME}/Library/Application Support/CrossOver/Bottles/MT5"
  "${HOME}/Library/Application Support/CrossOver/Bottles"
  "${HOME}/.wine"
  "${HOME}/Library/Application Support/net.metaquotes.wine.metatrader5"
  "${HOME}/Library/Application Support/MetaQuotes"
)

usage() {
  cat <<'EOF'
Usage: ./install_sweeprev_to_mt5.sh [--src PATH] [--dry-run]

Finds SweepRev_Trader.ex5 (default: under ~/Downloads) and copies it into
MQL5/Experts folders for CrossOver, Wine, and the official Mac MT5 wrapper.

After a successful copy, refresh MT5: Navigator → Expert Advisors → Refresh.
EOF
}

SRC=""
DRY_RUN=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --src)
      SRC="${2:-}"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

find_ea() {
  if [[ -n "$SRC" ]]; then
    if [[ -f "$SRC" ]]; then
      printf '%s\n' "$SRC"
      return 0
    fi
    echo "Source file not found: $SRC" >&2
    return 1
  fi

  local root matches
  matches="$(mktemp)"
  for root in "${SEARCH_ROOTS[@]}"; do
    [[ -d "$root" ]] || continue
    find "$root" -type f -iname "$EA_NAME" -print 2>/dev/null >>"$matches" || true
  done

  if [[ ! -s "$matches" ]]; then
    rm -f "$matches"
    echo "Could not find $EA_NAME under ${SEARCH_ROOTS[*]}" >&2
    return 1
  fi

  # Prefer the newest match if several copies exist.
  local newest="" newest_mtime=0 path mtime
  while IFS= read -r path; do
    [[ -f "$path" ]] || continue
    mtime="$(stat -f %m "$path" 2>/dev/null || stat -c %Y "$path")"
    if [[ "$mtime" -ge "$newest_mtime" ]]; then
      newest="$path"
      newest_mtime="$mtime"
    fi
  done <"$matches"
  rm -f "$matches"
  printf '%s\n' "$newest"
}

find_experts_dirs() {
  local root dir
  local seen="$(mktemp)"
  for root in "${PREFIX_ROOTS[@]}"; do
    [[ -d "$root" ]] || continue
    while IFS= read -r dir; do
      [[ -n "$dir" ]] || continue
      if ! grep -Fxq "$dir" "$seen"; then
        printf '%s\n' "$dir"
        printf '%s\n' "$dir" >>"$seen"
      fi
    done < <(find "$root" -type d -path '*/MQL5/Experts' 2>/dev/null || true)
  done
  rm -f "$seen"
}

main() {
  local ea dest copied=0
  ea="$(find_ea)"
  echo "EA: $ea"

  local dests
  dests="$(find_experts_dirs)"
  if [[ -z "$dests" ]]; then
    echo "No MT5 MQL5/Experts folders found under Wine/CrossOver prefixes." >&2
    echo "Looked in:" >&2
    printf '  %s\n' "${PREFIX_ROOTS[@]}" >&2
    exit 1
  fi

  while IFS= read -r dest; do
    echo "Experts: $dest"
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo "dry-run: would copy $ea -> $dest/$EA_NAME"
    else
      cp -f "$ea" "$dest/$EA_NAME"
      echo "copied -> $dest/$EA_NAME"
    fi
    copied=$((copied + 1))
  done <<<"$dests"

  echo "Installed into $copied Experts folder(s)."
  echo "In the open MT5 window: Navigator → Expert Advisors → right-click → Refresh."
}

main
