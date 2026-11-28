#!/bin/zsh
# 編譯測試版，換裝 /Applications 中的 Agent Island，再重新打開。
set -eu
cd "$(dirname "$0")"

app='/Applications/Agent Island.app'
legacy_app="$HOME/Applications/Agent Island.app"
bundle='build/Agent Island.app'

if [[ -e "$app" ]]; then
  identifier=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")
  if [[ "$identifier" != 'com.jean.claudeisland' ]]; then
    print -u2 "另一個應用程式已佔用 $app"
    exit 1
  fi
fi

DEV=1 ./scripts/bundle.sh "$bundle"
staging=$(mktemp -d /Applications/.agent-island-install.XXXXXX)
incoming="$staging/Agent Island.app"
ditto "$bundle" "$incoming"
codesign --verify --strict --deep "$incoming"

while IFS= read -r pid; do
  [[ -n "$pid" ]] || continue
  executable=$(ps -p "$pid" -o comm= | sed 's/^ *//' || true)
  if [[ "$executable" == "$app/Contents/MacOS/AgentIsland" ||
        "$executable" == "$legacy_app/Contents/MacOS/AgentIsland" ]]; then
    kill -TERM "$pid"
    for attempt in {1..30}; do
      if ! kill -0 "$pid" 2>/dev/null; then break; fi
      sleep 0.1
    done
    if kill -0 "$pid" 2>/dev/null; then
      print -u2 "Agent Island 尚未結束，安裝包位於 $incoming"
      exit 1
    fi
  fi
done < <(pgrep -x AgentIsland || true)

previous=''
if [[ -e "$app" ]]; then
  backup_root="$HOME/Library/Application Support/Agent Island"
  mkdir -p "$backup_root"
  backup=$(mktemp -d "$backup_root/development.XXXXXX")
  previous="$backup/Agent Island.previous"
  mv "$app" "$previous"
fi

mv -n "$incoming" "$app"
if [[ -e "$incoming" ]]; then
  if [[ -n "$previous" && ! -e "$app" ]]; then mv "$previous" "$app"; fi
  print -u2 "安裝未完成，安裝包位於 $incoming"
  exit 1
fi
rmdir "$staging"
open -a "$app"
print "Agent Island 已安裝至 $app"
