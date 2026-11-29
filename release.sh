#!/bin/zsh
# 發佈新版到 GitHub Releases：./release.sh 1.1.0 "這版改了什麼"
# 會改 app/Info.plist 的版本號並 commit、打包成 zip、打 tag、上傳到 GitHub Releases。
# 需要：gh（GitHub CLI）已登入。
set -e
cd "$(dirname "$0")"
VER="$1"
NOTES="${2:-Agent Bar $1}"
[ -z "$VER" ] && { echo "用法：./release.sh <版本號，例如 1.1.0> [這版的說明]"; exit 1; }
git diff --quiet && git diff --cached --quiet || { echo "還有沒 commit 的修改，先 commit 再發佈"; exit 1; }

/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VER" app/Info.plist
git diff --quiet || git commit -qam "Version $VER / 版本 $VER"   # 版本號已經是這版就不用另外 commit
TMP_STAGE=$(mktemp -d "${TMPDIR:-/tmp}/agent-bar-release.XXXXXX")
trap 'rm -rf "$TMP_STAGE"' EXIT
UNIVERSAL=1 ./scripts/bundle.sh "$TMP_STAGE/Agent Bar.app"   # M 系列＋Intel 都能用
mkdir -p dist
rm -rf dist/"Agent Bar.app"
ZIP="dist/Agent-Bar-$VER.zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$TMP_STAGE/Agent Bar.app" "$ZIP"
REPO=$(git remote get-url origin | sed -E 's#(git@github\.com:|https://github\.com/)##; s#\.git$##')
git tag "v$VER"
git push -q origin HEAD
git push -q origin "v$VER"
gh release create "v$VER" "$ZIP" --repo "$REPO" --title "Agent Bar $VER" --notes "$NOTES"
echo "已發佈 $VER：$(gh release view "v$VER" --repo "$REPO" --json url -q .url)"
