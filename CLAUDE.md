# CLAUDE.md — mihirs.app

## Project Overview

A minimal static publishing site at [mihirs.app](https://mihirs.app): a gallery of
**self-contained HTML pages**. An `.html` file dropped into `public/tools/` is (a) auto-listed
as a card on the homepage and (b) served verbatim at `/tools/<name>.html`. Astro 5, static
output, no client-side framework JS. Deployed on Cloudflare Pages, auto-deploying on push.

The local folder is `~/code/mihirs.app`; the GitHub repo is `mihirs-app`.

## Commands

| Command           | Description                                          |
|-------------------|------------------------------------------------------|
| `npm run dev`     | Dev server (port 4321)                               |
| `npm run build`   | Static build into `dist/`                            |
| `npm run preview` | Preview the production build                         |
| `npm run publish` | `astro build` + `git add -A` + commit + push         |

## Project Structure

```
src/pages/index.astro   — the entire site: reads public/tools/ at build time, renders cards
public/tools/
  _template.html        — starter to copy for new pages; leading _ keeps it out of the listing
  *.html                — published pages, each fully self-contained (inline CSS/JS, no imports)
astro.config.mjs        — just `site: 'https://mihirs.app'`; no adapter, no integrations
```

There is one page and no components, layouts, or content collections. Keep it that way unless
there's a reason not to.

## How the listing works

`index.astro` frontmatter runs at build time:

1. `fs.readdirSync("public/tools")`, keeping `.html` files that do **not** start with `_`
2. Regex-extracts `<meta name="publish-*">` values from each file
3. Sorts by `publish-date` descending (string compare, so dates must be `YYYY-MM-DD`)

| Meta tag        | Purpose            | Fallback chain                        |
|-----------------|--------------------|---------------------------------------|
| `publish-title` | Card heading       | `<title>` → filename without `.html`  |
| `publish-desc`  | Blurb              | `description` meta → omitted          |
| `publish-date`  | Date + sort key    | omitted; sorts to the bottom          |
| `publish-tags`  | Comma-sep pills    | none                                  |
| `publish-emoji` | Card icon          | 📄                                     |

The regex only matches `name="..."` before `content="..."` on the same tag, and only
straight quotes. Pages written with `content` first, or with smart quotes, will silently fall
back — worth knowing when a card looks empty.

## Conventions

- Pages in `public/tools/` are **fully self-contained**: inline CSS/JS, no build step, no
  shared assets. They are copied to `dist/` untouched, never processed by Astro.
- Dates are `YYYY-MM-DD` (the sort is a string compare — other formats will sort wrong).
- Plain JavaScript in `.astro` frontmatter; there is no `tsconfig.json` and no type checking.
- Adding a page is a file drop, not a code change. Don't add routes for individual pages.

## Deployment

- **Host**: Cloudflare **Workers** (static assets), connected to the `mihirs-app` GitHub repo,
  deploys on push to `main`. Not Pages — Cloudflare retired the Pages creation flow for new
  projects, so this uses a static-assets-only Worker instead.
- **`wrangler.jsonc`**: `assets.directory = "./dist"` and no `main` entry point. That combination
  is what makes it an assets-only Worker; adding a `main` would turn it into a real Worker script.
- **Build command**: `npm run build` · **Deploy command**: `npx wrangler deploy`
- **URL shape**: `.html` requests redirect to extensionless paths — `/tools/flow-library.html`
  301s to `/tools/flow-library`. That is Cloudflare's default `html_handling`
  (`auto-trailing-slash`); both URLs reach the same page. Set `assets.html_handling` in
  `wrangler.jsonc` to change it.
- **Domain**: mihirs.app — registered at Namecheap, nameservers pointed at Cloudflare, DNS and
  SSL managed by Cloudflare
- `.app` is on the HSTS preload list, so the site is HTTPS-only by design. `http://mihirs.app`
  not resolving is expected, not a bug.

## Planned (not built yet)

An iCloud Drive inbox folder plus a `launchd` watcher on this Mac, so pages can be dropped from
a phone: the watcher moves new `.html` files into `public/tools/` and runs `npm run publish`.
The git repo stays outside iCloud — only the inbox folder lives there.
