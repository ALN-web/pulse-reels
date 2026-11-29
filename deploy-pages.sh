#!/usr/bin/env bash
# Publish the showcase (page + Reel videos) to GitHub Pages on the gh-pages branch.
#   ./deploy-pages.sh            -> https://<owner>.github.io/<repo>/
# Rebuilds showcase/ from runs/ first. The videos live only on gh-pages, never on main.
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v ffmpeg >/dev/null; then
  for d in "${LOCALAPPDATA:-}"/Programs/ffmpeg/*/bin "$HOME"/AppData/Local/Programs/ffmpeg/*/bin; do
    [[ -x "$d/ffmpeg.exe" || -x "$d/ffmpeg" ]] && export PATH="$PATH:$d" && break
  done
fi
npm run -s showcase

REMOTE=$(git remote get-url origin)
REPO=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT

# The template is a page fragment (the Claude artifact host adds the document shell); add one for a plain web host.
{
  printf '<!doctype html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">\n'
  printf '<meta property="og:title" content="Pulse Reels">\n<meta property="og:description" content="One topic in. A checked, captioned Instagram Reel out.">\n<meta property="og:image" content="media/thumb.jpg">\n'
  printf '<style>html{color-scheme:light}body{margin:0}img{max-width:100%%}[hidden]{display:none!important}</style>\n</head>\n<body>\n'
  cat showcase/index.html
  printf '\n</body>\n</html>\n'
} > "$OUT/index.html"
cp -r showcase/media "$OUT/media"
touch "$OUT/.nojekyll"

git -C "$OUT" init -q -b gh-pages
git -C "$OUT" add -A
git -C "$OUT" -c user.name="$(git config user.name)" -c user.email="$(git config user.email)" commit -q -m "Deploy showcase ($(date -u +%Y-%m-%dT%H:%MZ))"
git -C "$OUT" push -q -f "$REMOTE" gh-pages

# Turn Pages on the first time (later runs just update the branch).
gh api "repos/$REPO/pages" >/dev/null 2>&1 || gh api -X POST "repos/$REPO/pages" -f "source[branch]=gh-pages" -f "source[path]=/" >/dev/null
URL=$(gh api "repos/$REPO/pages" --jq .html_url)
echo "deployed: $URL  (GitHub takes about a minute to publish)"
