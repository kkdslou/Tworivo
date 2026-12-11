# Tworivo website

The site is published from this repository through GitHub Pages. Under Settings → Pages → Build and deployment, choose GitHub Actions. Run the Website workflow on main. Expected address: https://kkdslou.github.io/Tworivo/.

The three download cards select published release assets via the public GitHub API, using exact repository paths and platform-specific tags. The last verified URLs in index.html are fallbacks when the API is unavailable. Linux prefers AppImage for the latest published version when present, otherwise the tar.gz bundle. There are no paid services, user accounts or tracking scripts on this site. The workspace illustration is conceptual.

Run `node site/downloads.test.cjs` to check release selection.
