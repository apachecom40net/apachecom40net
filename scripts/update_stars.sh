#!/usr/bin/env bash
# Rewrites the block between the STARS markers in README.md with the user's public starred repos.
# Usage: scripts/update_stars.sh <github-user> <readme-path>
set -euo pipefail

USER_NAME="${1:?usage: $0 <github-user> <readme-path>}"
README="${2:?usage: $0 <github-user> <readme-path>}"
START="<!-- STARS:START -->"
END="<!-- STARS:END -->"

LIST=$(gh api --paginate "users/${USER_NAME}/starred?per_page=100" \
  --jq '.[] | "- [\(.full_name)](\(.html_url))" + (if .description then " — " + (.description | gsub("\n"; " ")) else "" end)')

COUNT=$(printf '%s\n' "$LIST" | grep -c '^- ' || true)

BLOCK=$(mktemp)
{
  echo "$START"
  echo "**${COUNT}** public starred repositories (newest first)"
  echo
  printf '%s\n' "$LIST"
  echo "$END"
} > "$BLOCK"

TMP=$(mktemp)
awk -v start="$START" -v end="$END" -v block="$BLOCK" '
  $0 == start { while ((getline line < block) > 0) print line; skip = 1; next }
  $0 == end   { skip = 0; next }
  !skip       { print }
' "$README" > "$TMP"
mv "$TMP" "$README"
rm -f "$BLOCK"
echo "Updated $README with $COUNT starred repos"
