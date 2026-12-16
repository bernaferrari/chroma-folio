#!/usr/bin/env bash
# Build and test the native server and the Node CLI from the same Dart sources.
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
dart pub get --enforce-lockfile
dart analyze
dart compile exe bin/chroma_folio.dart -o "$tmp/chroma-folio"
dart compile js -O2 --no-source-maps bin/node.dart -o node/engine.cjs
node check.mjs "$tmp/chroma-folio"
"$tmp/chroma-folio" manifest > ../web/agent-manifest.json
mkdir "$tmp/package"
cp node/{cli.cjs,package.json,engine.cjs} ../LICENSE "$tmp/package/"
(cd "$tmp/package" && npm pack --silent --pack-destination "$tmp")
mv "$tmp"/chroma-folio-*.tgz ../web/chroma-folio.tgz
