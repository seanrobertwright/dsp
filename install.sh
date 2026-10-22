#!/usr/bin/env bash
# dsp - installer & manager for macOS / Linux / WSL / Git Bash
# https://github.com/seanrobertwright/dsp
#
#   curl -fsSL https://raw.githubusercontent.com/seanrobertwright/dsp/main/install.sh | bash
#
# Commands: setup (default) | list | update | uninstall | apply
set -eu

DSP_REPO="${DSP_REPO:-seanrobertwright/dsp}"
DSP_REF="${DSP_REF:-main}"
DSP_BASE="${DSP_BASE:-https://raw.githubusercontent.com/${DSP_REPO}/${DSP_REF}}"
DSP_HOME="${DSP_HOME:-$HOME/.dsp}"
MARK_BEGIN="# >>> dsp >>>"
MARK_END="# <<< dsp <<<"

CMD="setup"
OPT_ALL=0
OPT_YES=0
OPT_DRY=0
OPT_SELECT=""
OPT_SHELL=""

usage() {
  cat <<'EOF'
dsp - one two-letter command per AI CLI, launched with permission prompts OFF.

Usage: install.sh [command] [options]

Commands:
  setup       Run the wizard (default)
  list        Show every supported CLI and which shortcuts are active
  update      Pull the latest scripts + registry, then re-apply your selection
  uninstall   Remove shortcuts, shell hooks and ~/.dsp
  apply       Re-generate shortcuts from your saved selection (no prompts)

Options:
  -a, --all             Select every CLI
  -s, --select LIST     Comma-separated ids or designators, e.g. cc,cx,ge
  -y, --yes             Skip confirmation prompts
  -n, --dry-run         Show what would change without touching any file
      --shell SHELL     bash | zsh | fish | all   (default: detected from $SHELL)
  -h, --help            Show this help
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    setup|list|update|uninstall|apply) CMD="$1" ;;
    -a|--all) OPT_ALL=1 ;;
    -y|--yes) OPT_YES=1 ;;
    -n|--dry-run) OPT_DRY=1 ;;
    -s|--select) shift; OPT_SELECT="${1:-}" ;;
    --select=*) OPT_SELECT="${1#*=}" ;;
    --shell) shift; OPT_SHELL="${1:-}" ;;
    --shell=*) OPT_SHELL="${1#*=}" ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'dsp: unknown option: %s\n\n' "$1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

# ---------------------------------------------------------------- output ----
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C0=$'\033[0m'; CB=$'\033[1m'; CD=$'\033[2m'; CR=$'\033[31m'
  CG=$'\033[32m'; CY=$'\033[33m'; CC=$'\033[36m'; CM=$'\033[35m'
else
  C0=""; CB=""; CD=""; CR=""; CG=""; CY=""; CC=""; CM=""
fi

say()  { printf '%s\n' "$*"; }
ok()   { printf '  %s+%s %s\n' "$CG" "$C0" "$*"; }
warn() { printf '  %s!%s %s\n' "$CY" "$C0" "$*"; }
die()  { printf '\n  %sx%s %s\n\n' "$CR" "$C0" "$*" >&2; exit 1; }

banner() {
  printf '%s' "$CM"
  cat <<'EOF'

     _
  __| |___ _ __
 / _` / __| '_ \
| (_| \__ \ |_) |
 \__,_|___/ .__/
          |_|
EOF
  printf '%s  dangerously skip permissions - two letters, zero prompts%s\n\n' "$C0$CD" "$C0"
}

# Interactive input comes from the terminal even under `curl | bash`.
HAVE_TTY=0
TTY_DEV="${DSP_TTY:-/dev/tty}"   # DSP_TTY lets tests feed keystrokes from a file
if ( : <"$TTY_DEV" ) 2>/dev/null; then
  exec 3<"$TTY_DEV"
  HAVE_TTY=1
fi
INTERACTIVE=0
if [ "$HAVE_TTY" = 1 ] && { [ -t 1 ] || [ -n "${DSP_TTY:-}" ]; }; then INTERACTIVE=1; fi

ask() { # ask "prompt" -> REPLY
  printf '%s' "$1"
  REPLY=""
  if [ "$HAVE_TTY" = 1 ]; then IFS= read -r REPLY <&3 || REPLY=""; fi
}

fetch() { # fetch url dest
  mkdir -p "$(dirname "$2")"
  if command -v curl >/dev/null 2>&1; then curl -fsSL "$1" -o "$2"
  elif command -v wget >/dev/null 2>&1; then wget -qO "$2" "$1"
  else die "need curl or wget to download $1"
  fi
}

# -------------------------------------------------------------- registry ----
SELF="${BASH_SOURCE[0]:-$0}"
SCRIPT_DIR=""
if [ -f "$SELF" ]; then SCRIPT_DIR="$(cd "$(dirname "$SELF")" && pwd)"; fi

if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/registry/clis.tsv" ]; then
  REGISTRY="$SCRIPT_DIR/registry/clis.tsv"
else
  REGISTRY="$DSP_HOME/registry/clis.tsv"
fi

cmd_update() {
  say "  Updating dsp from ${DSP_BASE} ..."
  fetch "$DSP_BASE/registry/clis.tsv" "$DSP_HOME/registry/clis.tsv.new"
  fetch "$DSP_BASE/install.sh" "$DSP_HOME/install.sh.new"
  mv "$DSP_HOME/registry/clis.tsv.new" "$DSP_HOME/registry/clis.tsv"
  mv "$DSP_HOME/install.sh.new" "$DSP_HOME/install.sh"
  chmod +x "$DSP_HOME/install.sh"
  exec bash "$DSP_HOME/install.sh" apply
}

if [ "$CMD" = "update" ]; then cmd_update; fi

if [ ! -f "$REGISTRY" ]; then
  fetch "$DSP_BASE/registry/clis.tsv" "$REGISTRY"
fi

IDS=(); DESIGS=(); NAMES=(); BINS=(); FLAGS=(); INSTALLS=(); DOCS=(); SEL=(); HAS=()
DEF_DESIGS=()
while IFS='|' read -r f_id f_des f_name f_bin f_flags f_inst f_docs; do
  f_docs="${f_docs%$'\r'}"
  case "$f_id" in ''|'#'*) continue ;; esac
  IDS+=("$f_id"); DESIGS+=("$f_des"); DEF_DESIGS+=("$f_des"); NAMES+=("$f_name")
  BINS+=("$f_bin"); FLAGS+=("$f_flags"); INSTALLS+=("${f_inst//\\|/|}"); DOCS+=("$f_docs")
  SEL+=(0)
  if command -v "$f_bin" >/dev/null 2>&1; then HAS+=(1); else HAS+=(0); fi
done < "$REGISTRY"
N=${#IDS[@]}
[ "$N" -gt 0 ] || die "registry is empty: $REGISTRY"

STATE="$DSP_HOME/selected.tsv"
HAVE_STATE=0

load_state() {
  [ -f "$STATE" ] || return 0
  HAVE_STATE=1
  local s_id s_des i
  while IFS='|' read -r s_id s_des; do
    s_des="${s_des%$'\r'}"
    [ -n "$s_id" ] || continue
    for ((i = 0; i < N; i++)); do
      if [ "${IDS[$i]}" = "$s_id" ]; then SEL[$i]=1; [ -n "$s_des" ] && DESIGS[$i]="$s_des"; fi
    done
  done < "$STATE"
}

save_state() {
  local i
  mkdir -p "$DSP_HOME"
  : > "$STATE"
  for ((i = 0; i < N; i++)); do
    if [ "${SEL[$i]}" = 1 ]; then printf '%s|%s\n' "${IDS[$i]}" "${DESIGS[$i]}" >> "$STATE"; fi
  done
}

selected_count() {
  local i c=0
  for ((i = 0; i < N; i++)); do [ "${SEL[$i]}" = 1 ] && c=$((c + 1)); done
  echo "$c"
}

# --------------------------------------------------------------- the menu ----
MENU_LINES=$((N + 3))

render_menu() { # render_menu cursor first
  local cur=$1 first=$2 i ptr box st
  if [ "$first" = 0 ]; then printf '\033[%dA' "$MENU_LINES"; fi
  for ((i = 0; i < N; i++)); do
    if [ "$i" = "$cur" ]; then ptr="${CC}>${C0}"; else ptr=" "; fi
    if [ "${SEL[$i]}" = 1 ]; then box="${CG}[x]${C0}"; else box="[ ]"; fi
    if [ "${HAS[$i]}" = 1 ]; then st="${CG}installed${C0}"; else st="${CD}not found${C0}"; fi
    printf '\033[2K  %s %s %s%-3s%s %-20s %s\n' "$ptr" "$box" "$CB" "${DESIGS[$i]}" "$C0" "${NAMES[$i]}" "$st"
  done
  printf '\033[2K\n'
  printf '\033[2K  %s%s %s%s\n' "$CD" "${BINS[$cur]}" "${FLAGS[$cur]}" "$C0"
  printf '\033[2K  %sup/down move   space toggle   a all   n none   i installed   enter confirm   q quit%s\n' "$CD" "$C0"
}

run_menu() {
  local cur=0 key rest i
  printf '  %sPick the CLIs you want a shortcut for:%s\n\n' "$CB" "$C0"
  printf '\033[?25l'
  trap 'printf "\033[?25h"' EXIT INT TERM
  render_menu "$cur" 1
  while :; do
    IFS= read -rsn1 key <&3 || break
    case "$key" in
      $'\033')
        rest=""
        read -rsn2 -t 1 rest <&3 || rest=""
        case "$rest" in
          '[A') cur=$(( (cur + N - 1) % N )) ;;
          '[B') cur=$(( (cur + 1) % N )) ;;
        esac ;;
      k) cur=$(( (cur + N - 1) % N )) ;;
      j) cur=$(( (cur + 1) % N )) ;;
      ' ') if [ "${SEL[$cur]}" = 1 ]; then SEL[$cur]=0; else SEL[$cur]=1; fi ;;
      a|A) for ((i = 0; i < N; i++)); do SEL[$i]=1; done ;;
      n|N) for ((i = 0; i < N; i++)); do SEL[$i]=0; done ;;
      i|I) for ((i = 0; i < N; i++)); do SEL[$i]="${HAS[$i]}"; done ;;
      q|Q) printf '\033[?25h\n'; die "cancelled" ;;
      '') break ;;
    esac
    render_menu "$cur" 0
  done
  printf '\033[?25h'
  trap - EXIT INT TERM
  say ""
}

# ------------------------------------------------------------- selection ----
apply_selection_flags() {
  local i tok found
  if [ "$OPT_ALL" = 1 ]; then
    for ((i = 0; i < N; i++)); do SEL[$i]=1; done
    return 0
  fi
  [ -n "$OPT_SELECT" ] || return 1
  for ((i = 0; i < N; i++)); do SEL[$i]=0; done
  local IFS=','
  for tok in $OPT_SELECT; do
    found=0
    for ((i = 0; i < N; i++)); do
      if [ "${IDS[$i]}" = "$tok" ] || [ "${DESIGS[$i]}" = "$tok" ] || [ "${DEF_DESIGS[$i]}" = "$tok" ]; then
        SEL[$i]=1; found=1
      fi
    done
    [ "$found" = 1 ] || warn "no CLI matches '$tok' (skipped)"
  done
  return 0
}

valid_designator() {
  case "$1" in
    ''|*[!a-z0-9]*|[0-9]*) return 1 ;;
  esac
  [ "${#1}" -ge 2 ] && [ "${#1}" -le 8 ]
}

designator_taken() { # designator_taken name ignore_index
  local i
  for ((i = 0; i < N; i++)); do
    if [ "$i" != "$2" ] && [ "${SEL[$i]}" = 1 ] && [ "${DESIGS[$i]}" = "$1" ]; then return 0; fi
  done
  return 1
}

show_plan() {
  local i c existing shell_list
  say "  ${CB}Shortcuts to install${C0}"
  say ""
  for ((i = 0; i < N; i++)); do
    [ "${SEL[$i]}" = 1 ] || continue
    printf '    %s%-3s%s -> %s %s' "$CB" "${DESIGS[$i]}" "$C0" "${BINS[$i]}" "${FLAGS[$i]}"
    if [ "${HAS[$i]}" = 0 ]; then printf '  %s(not installed yet: %s)%s' "$CD" "${INSTALLS[$i]}" "$C0"; fi
    printf '\n'
    existing="$(command -v "${DESIGS[$i]}" 2>/dev/null || true)"
    if [ -n "$existing" ]; then
      printf '        %s! shadows %s (interactive shells only)%s\n' "$CY" "$existing" "$C0"
    fi
  done
  say ""
  shell_list="$(detect_shells)"
  say "  ${CD}Shell hook(s): ${shell_list}   Files live in: ${DSP_HOME}${C0}"
  say ""
}

customize() {
  local i new
  say ""
  for ((i = 0; i < N; i++)); do
    [ "${SEL[$i]}" = 1 ] || continue
    while :; do
      ask "  ${NAMES[$i]} [${DESIGS[$i]}]: "
      new="${REPLY:-${DESIGS[$i]}}"
      if ! valid_designator "$new"; then warn "use 2-8 lowercase letters/digits, starting with a letter"; continue; fi
      if designator_taken "$new" "$i"; then warn "'$new' is already used by another selection"; continue; fi
      DESIGS[$i]="$new"; break
    done
  done
  say ""
}

# ------------------------------------------------------------ shell glue ----
detect_shells() {
  local s
  if [ -n "$OPT_SHELL" ]; then
    case "$OPT_SHELL" in
      all) echo "bash zsh fish" ;;
      bash|zsh|fish) echo "$OPT_SHELL" ;;
      *) die "unsupported --shell '$OPT_SHELL' (bash, zsh, fish, all)" ;;
    esac
    return 0
  fi
  s="$(basename "${SHELL:-bash}")"
  case "$s" in zsh|bash|fish) echo "$s" ;; *) echo "bash" ;; esac
}

rc_file() { # rc_file shell
  case "$1" in
    bash)
      if [ -n "${DSP_RC:-}" ]; then echo "$DSP_RC"
      elif [ "$(uname -s)" = "Darwin" ]; then echo "$HOME/.bash_profile"
      else echo "$HOME/.bashrc"; fi ;;
    zsh) echo "${DSP_RC:-${ZDOTDIR:-$HOME}/.zshrc}" ;;
    fish) echo "${XDG_CONFIG_HOME:-$HOME/.config}/fish/conf.d/dsp.fish" ;;
  esac
}

rc_remove() {
  local f="$1" tmp
  [ -f "$f" ] || return 0
  grep -qF "$MARK_BEGIN" "$f" 2>/dev/null || return 0
  tmp="$(mktemp)"
  awk -v b="$MARK_BEGIN" -v e="$MARK_END" '
    index($0, b) { skip = 1 }
    !skip { print }
    index($0, e) { skip = 0 }' "$f" > "$tmp"
  cat "$tmp" > "$f"
  rm -f "$tmp"
}

rc_add() { # rc_add file shell
  local f="$1" sh="$2" src
  mkdir -p "$(dirname "$f")"
  [ -f "$f" ] || : > "$f"
  rc_remove "$f"
  if [ "$sh" = fish ]; then src="$DSP_HOME/dsp.fish"; else src="$DSP_HOME/dsp.sh"; fi
  {
    printf '\n%s\n' "$MARK_BEGIN"
    printf '# Managed by dsp (https://github.com/%s) - change with: dsp setup\n' "$DSP_REPO"
    if [ "$sh" = fish ]; then
      printf 'test -f "%s"; and source "%s"\n' "$src" "$src"
    else
      printf '[ -f "%s" ] && . "%s"\n' "$src" "$src"
    fi
    printf '%s\n' "$MARK_END"
  } >> "$f"
}

gen_posix() {
  local i d out="$DSP_HOME/dsp.sh"
  {
    printf '# dsp - generated by install.sh. Do not edit; run `dsp setup` instead.\n'
    for ((i = 0; i < N; i++)); do
      [ "${SEL[$i]}" = 1 ] || continue
      d="${DESIGS[$i]}"
      printf 'unalias %s 2>/dev/null || true\n' "$d"
      printf '%s() { %s %s "$@"; }\n' "$d" "${BINS[$i]}" "${FLAGS[$i]}"
    done
    printf 'dsp() { bash "%s/install.sh" "${@:-list}"; }\n' "$DSP_HOME"
  } > "$out"
}

gen_fish() {
  local i d out="$DSP_HOME/dsp.fish"
  {
    printf '# dsp - generated by install.sh. Do not edit; run `dsp setup` instead.\n'
    for ((i = 0; i < N; i++)); do
      [ "${SEL[$i]}" = 1 ] || continue
      d="${DESIGS[$i]}"
      printf 'function %s --description "%s, permission prompts off"\n    %s %s $argv\nend\n' \
        "$d" "${NAMES[$i]}" "${BINS[$i]}" "${FLAGS[$i]}"
    done
    printf 'function dsp\n    if test (count $argv) -eq 0\n        bash "%s/install.sh" list\n    else\n        bash "%s/install.sh" $argv\n    end\nend\n' "$DSP_HOME" "$DSP_HOME"
  } > "$out"
}

install_self() {
  mkdir -p "$DSP_HOME/registry"
  if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/install.sh" ]; then
    if [ ! "$SCRIPT_DIR/install.sh" -ef "$DSP_HOME/install.sh" ]; then cp "$SCRIPT_DIR/install.sh" "$DSP_HOME/install.sh"; fi
    if [ ! "$REGISTRY" -ef "$DSP_HOME/registry/clis.tsv" ]; then cp "$REGISTRY" "$DSP_HOME/registry/clis.tsv"; fi
  elif [ ! -f "$DSP_HOME/install.sh" ]; then
    fetch "$DSP_BASE/install.sh" "$DSP_HOME/install.sh"
  fi
  chmod +x "$DSP_HOME/install.sh" 2>/dev/null || true
}

write_everything() {
  local sh f
  if [ "$OPT_DRY" = 1 ]; then
    say "  ${CY}dry run${C0} - would write $DSP_HOME/{dsp.sh,dsp.fish,selected.tsv} and hook:"
    for sh in $(detect_shells); do say "    $(rc_file "$sh")"; done
    return 0
  fi
  install_self
  save_state
  gen_posix
  gen_fish
  for sh in $(detect_shells); do
    f="$(rc_file "$sh")"
    rc_add "$f" "$sh"
    ok "hooked ${sh}: ${f}"
  done
}

# -------------------------------------------------------------- commands ----
cmd_list() {
  local i mark st
  load_state
  say ""
  say "  ${CB}dsp${C0} ${CD}- shortcuts that launch AI CLIs with permission prompts off${C0}"
  say ""
  for ((i = 0; i < N; i++)); do
    if [ "${SEL[$i]}" = 1 ]; then mark="${CG}*${C0}"; else mark="${CD}-${C0}"; fi
    if [ "${HAS[$i]}" = 1 ]; then st="${CG}installed${C0}"; else st="${CD}not found${C0}"; fi
    printf '  %s %s%-3s%s %-20s %-11s %s%s %s%s\n' "$mark" "$CB" "${DESIGS[$i]}" "$C0" "${NAMES[$i]}" "$st" "$CD" "${BINS[$i]}" "${FLAGS[$i]}" "$C0"
  done
  say ""
  say "  ${CD}* active   - available   |   dsp setup . dsp update . dsp uninstall${C0}"
  say ""
}

cmd_apply() {
  load_state
  [ "$HAVE_STATE" = 1 ] || die "nothing saved yet - run: install.sh setup"
  write_everything
  ok "applied $(selected_count) shortcut(s)"
}

cmd_uninstall() {
  local sh f
  banner
  if [ "$OPT_YES" = 0 ] && [ "$HAVE_TTY" = 1 ]; then
    ask "  Remove all dsp shortcuts and $DSP_HOME? [y/N] "
    case "$REPLY" in y|Y|yes) ;; *) die "cancelled" ;; esac
  fi
  if [ "$OPT_DRY" = 1 ]; then say "  dry run - nothing removed"; return 0; fi
  for sh in bash zsh fish; do
    f="$(rc_file "$sh")"
    if [ -f "$f" ] && grep -qF "$MARK_BEGIN" "$f" 2>/dev/null; then
      rc_remove "$f"
      # fish's conf.d/dsp.fish is ours alone: drop it once nothing else is left in it
      if [ "$sh" = fish ] && ! grep -q '[^[:space:]]' "$f"; then rm -f "$f"; fi
      ok "cleaned $f"
    fi
  done
  if [ -f "$DSP_HOME/dsp.sh" ] || [ -f "$DSP_HOME/selected.tsv" ]; then
    rm -rf "$DSP_HOME" 2>/dev/null && ok "removed $DSP_HOME" || warn "could not fully remove $DSP_HOME (delete it manually)"
  fi
  say ""
  say "  Done. Open a new terminal to drop the old shortcuts."
  say ""
}

cmd_setup() {
  local i ans
  banner
  say "  ${CY}Heads up:${C0} these shortcuts start AI agents with ${CB}every permission prompt disabled${C0}."
  say "  They can run commands and edit files without asking. Use them in repos you trust."
  say ""

  load_state
  if ! apply_selection_flags; then
    if [ "$HAVE_STATE" = 0 ]; then for ((i = 0; i < N; i++)); do SEL[$i]="${HAS[$i]}"; done; fi
    if [ "$INTERACTIVE" = 1 ] && [ "$OPT_YES" = 0 ]; then
      run_menu
    else
      warn "non-interactive: using ${HAVE_STATE:+saved/}detected CLIs (pass --all or --select to choose)"
    fi
  fi

  [ "$(selected_count)" -gt 0 ] || die "no CLIs selected - nothing to do"

  while :; do
    show_plan
    if [ "$OPT_YES" = 1 ] || [ "$HAVE_TTY" = 0 ]; then break; fi
    ask "  Proceed? [Y/n/c = customize shortcuts] "
    ans="$REPLY"
    case "$ans" in
      ''|y|Y|yes) break ;;
      c|C) customize ;;
      *) die "cancelled" ;;
    esac
  done

  write_everything
  if [ "$OPT_DRY" = 0 ]; then
    say ""
    say "  ${CG}${CB}All set.${C0} Open a new terminal, or run:"
    case "$(detect_shells | awk '{print $1}')" in
      zsh) say "    source ${ZDOTDIR:-~}/.zshrc" ;;
      fish) say "    source $DSP_HOME/dsp.fish" ;;
      *) say "    source $(rc_file bash)" ;;
    esac
    say ""
    for ((i = 0; i < N; i++)); do
      if [ "${SEL[$i]}" = 1 ] && [ "${HAS[$i]}" = 0 ]; then
        warn "${NAMES[$i]} is not installed yet: ${INSTALLS[$i]}"
      fi
    done
    say "  Try ${CB}dsp${C0} to see your shortcuts."
    say ""
  fi
}

case "$CMD" in
  setup)     cmd_setup ;;
  list)      cmd_list ;;
  apply)     cmd_apply ;;
  uninstall) cmd_uninstall ;;
esac
