#!/usr/bin/env bash
# Rewrites the block between the STARS markers in README.md with the user's
# public star lists. Private lists and private repos are never included.
# Usage: scripts/update_stars.sh <github-user> <readme-path>
set -euo pipefail

USER_NAME="${1:?usage: $0 <github-user> <readme-path>}"
README="${2:?usage: $0 <github-user> <readme-path>}"
START="<!-- STARS:START -->"
END="<!-- STARS:END -->"

QUERY='query($login: String!) {
  user(login: $login) {
    lists(first: 100) {
      nodes {
        name
        isPrivate
        items(first: 100) {
          nodes {
            ... on Repository { nameWithOwner url description isPrivate }
          }
        }
      }
    }
  }
}'

JSON=$(gh api graphql -F login="$USER_NAME" -f query="$QUERY")

# Keep public lists only, and within them only public repos; drop empty lists; sort lists by name (ignoring leading emoji).
LISTS=$(jq -c '[.data.user.lists.nodes[]
  | select(.isPrivate | not)
  | {name, items: [.items.nodes[] | select(.isPrivate == false)]}
  | select(.items | length > 0)]
  | sort_by(.name | sub("^[^A-Za-z0-9]+"; "") | ascii_downcase)' <<<"$JSON")

NLISTS=$(jq 'length' <<<"$LISTS")
COUNT=$(jq '[.[].items[]] | length' <<<"$LISTS")
BODY=$(jq -r 'map("### \(.name)\n\n" + (.items
  | map("- [\(.nameWithOwner)](\(.url))" + (if .description then " — " + (.description | gsub("\n"; " ")) else "" end))
  | join("\n"))) | join("\n\n")' <<<"$LISTS")

BLOCK=$(mktemp)
{
  echo "$START"
  echo "**${COUNT}** starred repositories in **${NLISTS}** public lists"
  echo
  printf '%s\n' "$BODY"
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
echo "Updated $README: $COUNT repos in $NLISTS public lists"
