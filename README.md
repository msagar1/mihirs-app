# mihirs.app

A gallery of self-contained HTML pages, published at **https://mihirs.app**.

Drop an `.html` file into `public/tools/` → the homepage auto-lists it as a card → the page
itself is served verbatim at `/tools/<name>.html`.

## Publishing a page

```sh
cp public/tools/_template.html public/tools/my-page.html
# edit the file, then:
npm run publish
```

`npm run publish` rebuilds, commits, and pushes. Cloudflare Pages redeploys automatically
within about a minute.

## How the homepage listing works

`src/pages/index.astro` reads `public/tools/` at build time and pulls card metadata from
`<meta>` tags in each file:

| Meta tag         | Used for                                   | Fallback                       |
|------------------|--------------------------------------------|--------------------------------|
| `publish-title`  | Card heading                               | `<title>`, then the filename   |
| `publish-desc`   | One-line blurb                             | `description` meta, then blank |
| `publish-date`   | Date shown, and the sort key (newest first)| blank, sorts last              |
| `publish-tags`   | Comma-separated pill tags                  | none                           |
| `publish-emoji`  | Card icon                                  | 📄                             |

Files starting with `_` are ignored — that's why `_template.html` never appears as a card.

## Commands

| Command           | Description                                        |
|-------------------|----------------------------------------------------|
| `npm run dev`     | Dev server (http://localhost:4321)                 |
| `npm run build`   | Static build into `dist/`                          |
| `npm run preview` | Serve the production build locally                 |
| `npm run publish` | Build + commit + push (triggers a Cloudflare deploy) |

## Stack

- **Astro 5**, static output, no framework JS shipped
- **Cloudflare Workers** (static assets) — build command `npm run build`, deploy command
  `npx wrangler deploy`, config in `wrangler.jsonc` pointing at `./dist`
- **Domain** mihirs.app (registered at Namecheap, DNS on Cloudflare). `.app` is HSTS-preloaded,
  so it is HTTPS-only by design — `http://` will not resolve, `https://` will.

Note: Cloudflare serves `.html` files at extensionless URLs, so `/tools/flow-library.html`
redirects to `/tools/flow-library`. Both work.
