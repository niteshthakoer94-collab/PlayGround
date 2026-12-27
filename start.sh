#!/usr/bin/env bash
set -Eeuo pipefail
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"
PORT="${PORT:-3000}"
[[ "$PORT" =~ ^[0-9]+$ ]] || { echo "PORT must be numeric." >&2; exit 1; }
BUILT_DIR="$PROJECT_DIR/dist"
WEB_META_DIR="${OPENCODE_WEB_DIR:-/home/runner/work/_temp/omgithub-web}"
DEPLOYMENT_FILE="$WEB_META_DIR/deployment-output.json"

run_timed() {
  printf '+ '
  printf '%q ' "$@"
  printf '\n'
  /usr/bin/time -p "$@"
}

run_timed test -f "$PROJECT_DIR/index.html"
run_timed mkdir -p "$BUILT_DIR" "$WEB_META_DIR"
run_timed cp "$PROJECT_DIR/index.html" "$BUILT_DIR/index.html"
run_timed node -e 'const fs=require("node:fs"); const p=process.argv[1]; const d=process.argv[2]; fs.writeFileSync(p, JSON.stringify({project:d,directory:d+"/dist"}, null, 2)+"\n")' "$DEPLOYMENT_FILE" "$PROJECT_DIR"

# This is a dependency-free static project; the copy above is its build step.
# Keep the server in the foreground so the controller can own its lifecycle.
run_timed python3 -m http.server "$PORT" --bind 0.0.0.0 --directory "$BUILT_DIR"
