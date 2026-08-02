#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

if [[ -n "${MCP_PYTHON:-}" ]]; then
  PYTHON_BIN="${MCP_PYTHON}"
elif [[ -x "${REPO_ROOT}/.venv/bin/python" ]]; then
  PYTHON_BIN="${REPO_ROOT}/.venv/bin/python"
else
  PYTHON_BIN="python3"
fi

if [[ -z "${AGENT_ENDPOINT:-}" ]]; then
  echo "AGENT_ENDPOINT is required" >&2
  exit 2
fi

export PYTHONPATH="${REPO_ROOT}/apps/mcp${PYTHONPATH:+:${PYTHONPATH}}"
exec "${PYTHON_BIN}" "${REPO_ROOT}/apps/mcp/server.py"
