#!/bin/zsh
# 編譯測試版，換裝 /Applications 中的 Agent Bar，並清理舊版 Agent Island，再重新打開。
set -eu
cd "$(dirname "$0")"

app='/Applications/Agent Bar.app'
old_apps=(
  '/Applications/Agent Island.app'
  "$HOME/Applications/Agent Island.app"
  "$HOME/Applications/Agent Bar.app"
)
tmp_build=$(mktemp -d "${TMPDIR:-/tmp}/agent-bar-build.XXXXXX")
bundle="$tmp_build/Agent Bar.app"
staging=''
cleanup() {
  rm -rf "$tmp_build"
  [[ -n "$staging" && -d "$staging" ]] && rm -rf "$staging"
}
trap cleanup EXIT

if [[ -e "$app" ]]; then
  identifier=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")
  if [[ "$identifier" != 'com.rayhu.agentbar' && "$identifier" != 'com.jean.claudeisland' ]]; then
    print -u2 "另一個應用程式已佔用 $app"
    exit 1
  fi
fi

rm -rf build "dist/Agent Bar.app"
DEV=1 ./scripts/bundle.sh "$bundle"
staging=$(mktemp -d /Applications/.agent-bar-install.XXXXXX)
incoming="$staging/Agent Bar.app"
ditto "$bundle" "$incoming"
codesign --verify --strict --deep "$incoming"

while IFS= read -r pid; do
  [[ -n "$pid" ]] || continue
  executable=$(ps -p "$pid" -o comm= | sed 's/^ *//' || true)
  if [[ "$executable" == *"/Contents/MacOS/AgentBar" ||
        "$executable" == *"/Contents/MacOS/AgentIsland" ]]; then
    kill -TERM "$pid" 2>/dev/null || true
    for attempt in {1..30}; do
      if ! kill -0 "$pid" 2>/dev/null; then break; fi
      sleep 0.1
    done
  fi
done < <(pgrep -x AgentBar 2>/dev/null || true; pgrep -x AgentIsland 2>/dev/null || true)

backup_root="$HOME/Library/Application Support/Agent Bar"
mkdir -p "$backup_root"

for old in "${old_apps[@]}"; do
  if [[ -e "$old" ]]; then
    rm -rf "$old"
  fi
done

previous=''
backup=''
if [[ -e "$app" ]]; then
  backup=$(mktemp -d "$backup_root/development.XXXXXX")
  previous="$backup/Agent Bar.previous"
  mv "$app" "$previous"
fi

if ! mv -n "$incoming" "$app" || [[ -e "$incoming" ]]; then
  if [[ -n "$previous" && ! -e "$app" ]]; then mv "$previous" "$app"; fi
  print -u2 "安裝未完成，安裝包位於 $incoming"
  exit 1
fi
[[ -n "$backup" && -d "$backup" ]] && rm -rf "$backup"
rmdir "$staging"
staging=''
touch "$app"
open -a "$app"
print "Agent Bar 已安裝至 $app"
