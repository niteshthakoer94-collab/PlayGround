#!/usr/bin/env bash
set -Eeuo pipefail
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CAPTURE_URL="${CAPTURE_URL:?CAPTURE_URL is required}"
CAPTURE_DIR="${CAPTURE_DIR:?CAPTURE_DIR is required}"
SESSION="vice-capture-$$"
OPENED=0

run_timed() {
  printf '+ '
  printf '%q ' "$@"
  printf '\n'
  /usr/bin/time -p "$@"
}

cleanup() {
  if [[ "$OPENED" == 1 ]]; then
    run_timed playwright-cli "-s=$SESSION" close >/dev/null 2>&1 || true
    OPENED=0
  fi
}
trap cleanup EXIT

run_timed mkdir -p "$CAPTURE_DIR"
run_timed test -w "$CAPTURE_DIR"
if ! run_timed playwright-cli "-s=$SESSION" open "$CAPTURE_URL"; then
  echo "Browser could not open capture URL (temporary browser/navigation failure)." >&2
  exit 75
fi
OPENED=1

# Give the document a short settling window before validating and capturing.
run_timed sleep 2
if ! state="$(run_timed playwright-cli "-s=$SESSION" eval '() => { const c=document.querySelector("canvas"); return ["READY="+document.readyState,"TITLE="+document.title,"CANVAS="+!!c,"SIZE="+(c?.width||0)+"x"+(c?.height||0)].join(";") }' 2>&1)"; then
  echo "Unable to inspect rendered page after navigation." >&2
  exit 75
fi
printf '%s\n' "$state"
if ! grep -Fq 'READY=complete' <<<"$state" || ! grep -Fq 'TITLE=VICE DISTRICT' <<<"$state" || ! grep -Fq 'CANVAS=true' <<<"$state" || ! grep -Eq 'SIZE=[1-9][0-9]*x[1-9][0-9]*' <<<"$state"; then
  echo "Page loaded but required rendered game content is missing." >&2
  exit 1
fi

if ! run_timed playwright-cli "-s=$SESSION" resize 1280 800; then
  echo "Could not set desktop viewport." >&2
  exit 75
fi
run_timed sleep 1
if ! run_timed playwright-cli "-s=$SESSION" screenshot --filename="$CAPTURE_DIR/final-desktop.png"; then
  echo "Desktop screenshot failed." >&2
  exit 75
fi
if ! run_timed playwright-cli "-s=$SESSION" resize 390 844; then
  echo "Could not set mobile viewport." >&2
  exit 75
fi
run_timed sleep 1
if ! run_timed playwright-cli "-s=$SESSION" screenshot --filename="$CAPTURE_DIR/final-mobile.png"; then
  echo "Mobile screenshot failed." >&2
  exit 75
fi
run_timed test -s "$CAPTURE_DIR/final-desktop.png"
run_timed test -s "$CAPTURE_DIR/final-mobile.png"
run_timed playwright-cli "-s=$SESSION" close
OPENED=0
