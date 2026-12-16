---
name: chroma-folio
description: Compare color harmonies in five spaces and build tonal scales with Chroma Folio. Use for Chroma Folio links, palette recipes, color comparison, accessibility checks and palette exports.
---

# Chroma Folio

Use this app's MCP tools if connected. Otherwise use the CLI from the source repository with Node and npm.

```sh
npx --yes https://raw.githubusercontent.com/bernaferrari/chroma-folio/main/web/chroma-folio.tgz generate --seed E8A317 --space oklch --harmony triadic --count 4 --json
```

Use 2–8 swatches. The selected index is zero-based. Set space to hsluv (default), oklch, hct, hsl or hsv. Choose analogous for neighbors, complementary for a counterpoint, triadic for three evenly spaced hues or splitComplementary for two accents opposite the seed. Generation defaults to six analogous colors. Compare returns all four harmonies using the selected color. Generate also returns the selected swatch's 50–950 scale. Use Tailwind for that scale and CSS for the actual palette.

Use generate_palette to inspect colors and compare_palettes for alternatives. Preserve user-supplied colors instead of generating from a seed when matching an existing palette. Pass an ordered colors array of six-digit hex strings. Use audit_contrast to report failing pairs in their intended context. Check text against its actual background and review compositing separately.

Use create_preview_url for an editable link. Preview links need a demo build that supports recipe import. Include the swatches as a fallback. For export_palette, choose from hex, css (OKLCH), p3 (sRGB expressed in Display P3), flutter, tailwind (selected swatch scale). Keep the recipe for further edits.

[Command guide](https://raw.githubusercontent.com/bernaferrari/chroma-folio/main/web/agents.md) · [Input schemas](https://raw.githubusercontent.com/bernaferrari/chroma-folio/main/web/agent-manifest.json)
