#!/usr/bin/env bash
# The reviewed pin is part of the Store commit. No private checkout or
# credentials are needed. Always verify the executable before using it.
set -euo pipefail
commit=$(jq -er '.commit | select(test("^[0-9a-f]{40}$"))' wisp-kit.json)
digest=$(jq -er '.sha256 | select(test("^[0-9a-f]{64}$"))' wisp-kit.json)
version=$(jq -er '.tree_sitter | select(test("^[0-9]+[.][0-9]+[.][0-9]+$"))' wisp-kit.json)
tools="$RUNNER_TEMP/tools"
mkdir -p "$tools/bin"
cli="$tools/bin/wisp-plugin"
curl --fail --silent --show-error --location --proto '=https' --retry 3 \
  "https://github.com/$GITHUB_REPOSITORY_OWNER/wisp-plugins/releases/download/kit-$commit/wisp-plugin" -o "$cli"
if [[ $(sha256sum "$cli" | cut -d ' ' -f 1) != "$digest" ]]; then
  echo "Store CLI checksum does not match wisp-kit.json" >&2
  exit 1
fi
chmod +x "$cli"
"$cli" help build | grep -F "tree-sitter-cli --version $version --locked"
cargo install tree-sitter-cli --version "=$version" --locked --root "$tools"
echo "$tools/bin" >> "$GITHUB_PATH"
