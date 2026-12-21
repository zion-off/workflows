#!/usr/bin/env bash
set -euo pipefail

source_label="$1"
params="$(cat)"

count="$(jq length <<< "$params")"
if [ "$count" -eq 0 ]; then
  echo "::notice::No parameters under ${source_label}"
  exit 0
fi

for ((i = 0; i < count; i++)); do
  name="$(jq -r ".[$i].name" <<< "$params")"
  type="$(jq -r ".[$i].type" <<< "$params")"
  value="$(jq -r ".[$i].value" <<< "$params")"
  if [ "$type" = "SecureString" ]; then
    while IFS= read -r line; do
      if [ -n "$line" ]; then echo "::add-mask::${line}"; fi
    done <<< "$value"
  fi
  delimiter="EOF_$(openssl rand -hex 16)"
  {
    echo "${name##*/}<<${delimiter}"
    printf '%s\n' "$value"
    echo "$delimiter"
  } >> "$GITHUB_ENV"
done
echo "Loaded ${count} parameters from ${source_label}"
