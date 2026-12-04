#!/bin/sh
# Builds the web app and publishes it to the gh-pages branch, which GitHub
# Pages serves at https://<user>.github.io/<repo>/.
#
#   tool/deploy_web.sh
#
# Run from a clean, pushed working tree so the site matches a known commit.
set -eu

cd "$(dirname "$0")/.."
repo_name=$(basename -s .git "$(git remote get-url origin)")
sha=$(git rev-parse --short HEAD)
out=build/pages
tree=build/gh-pages-clone

flutter build web --release --no-web-resources-cdn \
  --base-href "/$repo_name/" --output "$out"
cp store/privacy-policy.html "$out/privacy.html"
touch "$out/.nojekyll"

# A throwaway clone of just the gh-pages branch (works with old git versions).
rm -rf "$tree"
mkdir -p "$tree"
git -C "$tree" init -q
git -C "$tree" remote add origin "$(git remote get-url origin)"
if git -C "$tree" fetch -q --depth 1 origin gh-pages 2>/dev/null; then
  git -C "$tree" checkout -q -b gh-pages FETCH_HEAD
else
  git -C "$tree" checkout -q --orphan gh-pages
fi

# Replace the branch contents with the new build.
find "$tree" -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
cp -R "$out"/. "$tree"/
git -C "$tree" add -A
if git -C "$tree" diff --cached --quiet; then
  echo "No changes to deploy."
else
  git -C "$tree" commit -q -m "Deploy $sha"
  git -C "$tree" -c http.postBuffer=157286400 push -q origin gh-pages
  echo "Deployed $sha to gh-pages."
fi
rm -rf "$tree"
