# Chroma Folio for agents

Compare color harmonies in five spaces and build tonal scales. Use Node and npm to run the packaged CLI from this repository without Flutter.

```sh
npx --yes https://raw.githubusercontent.com/bernaferrari/chroma-folio/main/web/chroma-folio.tgz generate --seed E8A317 --space oklch --harmony triadic --count 4 --json > palette.json
npx --yes https://raw.githubusercontent.com/bernaferrari/chroma-folio/main/web/chroma-folio.tgz compare palette.json --json
npx --yes https://raw.githubusercontent.com/bernaferrari/chroma-folio/main/web/chroma-folio.tgz audit palette.json --json
npx --yes https://raw.githubusercontent.com/bernaferrari/chroma-folio/main/web/chroma-folio.tgz preview palette.json
npx --yes https://raw.githubusercontent.com/bernaferrari/chroma-folio/main/web/chroma-folio.tgz export palette.json --format css
npx --yes https://raw.githubusercontent.com/bernaferrari/chroma-folio/main/web/chroma-folio.tgz manifest --json
```

## Palette inputs

Use 2–8 swatches. The selected index is zero-based. Set space to hsluv (default), oklch, hct, hsl or hsv. Choose analogous for neighbors, complementary for a counterpoint, triadic for three evenly spaced hues or splitComplementary for two accents opposite the seed. Generation defaults to six analogous colors. Compare returns all four harmonies using the selected color. Generate also returns the selected swatch's 50–950 scale. Use Tailwind for that scale and CSS for the actual palette.

Pass a six-digit seed or an explicit palette. Use `--colors 304BEB,FF5935,FFF1CE,191923`, a file path, a quoted URL or `--input -` for stdin. JSON can be an array, a recipe or a generated result containing a recipe. Here is a four-color recipe.

```json
{"colors":["#304BEB","#FF5935","#FFF1CE","#191923"]}
```

The four-color form works in both Chroma Folio and Color Press. Shared links encode visible 8-bit sRGB swatches in the URL. They omit editing history and any extra channel precision. Opening a link sends the URL to the web host. In a build with link support, use **Palette → Copy → Copy link** or **Import palette**. The public demo is deployed separately from this repository.

## Outputs

Preview prints the URL and export prints source by default. With `--json`, read the url and content fields. Invalid inputs produce a JSON error on stderr and exit code 64. Available formats are hex, css (OKLCH), p3 (sRGB expressed in Display P3), flutter, tailwind (selected swatch scale).

Audit compares each unique pair of positions. It reports unrounded ratios and flags for large AA text (3 to 1), normal AA (4.5 to 1) and normal AAA (7 to 1). It also suggests black or white ink per swatch. These checks apply to opaque colors. Review gradients, translucent layers and actual text sizes separately.

## Native CLI and MCP

From the repository root with a Dart SDK supporting primary constructors, run these commands.

```sh
cd core
dart pub get
dart compile exe bin/chroma_folio.dart -o chroma-folio
./chroma-folio --help
```

Connect an MCP client over standard I/O using the absolute executable path.

```json
{"mcpServers":{"chroma-folio":{"command":"/absolute/path/to/chroma-folio/core/chroma-folio","args":["mcp"]}}}
```

The read-only tools are generate_palette, compare_palettes, audit_contrast, export_palette and create_preview_url. Send inline arguments like `{"seed":"E8A317"}`. [Input schemas](https://raw.githubusercontent.com/bernaferrari/chroma-folio/main/web/agent-manifest.json) describe each tool. Rebuild the Node package and schemas with `bash core/build.sh` from the root. This also tests both CLIs and starts a real MCP session.
