#!/usr/bin/env bash
set -euo pipefail

# Usage:
#   md2html-mermaid.sh input.md output.html ["Optional Title"]

if [[ $# -lt 2 || $# -gt 3 ]]; then
  echo "Usage: $0 <input.md> <output.html> [title]"
  exit 1
fi

INPUT="$1"
OUTPUT="$2"
TITLE="${3:-}"

# Adjust these paths if needed
MERMAID_FILTER="mermaid.lua"
TEMPLATE="template-mermaid.html"

if [[ ! -f "$INPUT" ]]; then
  echo "Error: input file not found: $INPUT"
  exit 1
fi

if [[ ! -f "$MERMAID_FILTER" ]]; then
  echo "Error: Mermaid Lua filter not found: $MERMAID_FILTER"
  exit 1
fi

if [[ ! -f "$TEMPLATE" ]]; then
  echo "Error: HTML template not found: $TEMPLATE"
  exit 1
fi

pandoc "$INPUT" \
  -s -t html5 \
  --lua-filter="$MERMAID_FILTER" \
  --template="$TEMPLATE" \
  -o "$OUTPUT" \
  -M title="$TITLE"

