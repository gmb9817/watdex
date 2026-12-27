#!/bin/zsh
set -eu
cd "$(dirname "$0")"
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
if ! command -v node >/dev/null || ! command -v "${CODEX_PATH:-codex}" >/dev/null; then
  echo "Node.js 22 이상과 Codex CLI를 설치한 뒤 다시 실행해 주세요."
  exit 1
fi
exec node Bridge/simulator.cjs "$@"
