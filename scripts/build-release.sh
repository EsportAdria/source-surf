#!/usr/bin/env bash
# Builds the release zips that CS:GO and CS:S servers install from the panel.
# Usage: scripts/build-release.sh <sourcemod dir> <version> <output dir>
# <sourcemod dir> is addons/sourcemod of a SourceMod 1.12 package.
set -euo pipefail
sm=$(realpath "$1") version=$2; mkdir -p "$3"; out=$(realpath "$3")
root=$(realpath "$(dirname "$0")/..")
stage=$(mktemp -d); trap 'rm -rf "$stage"' EXIT
plugins=(core zones wr misc hud checkpoints timelimit mapchooser stats)
for game in csgo css; do
  tree=$stage/$game base=$stage/$game/addons/sourcemod
  mkdir -p "$base"/{plugins,scripting,configs,gamedata,translations,data} "$tree/cfg/sourcemod/surf"
  cd "$root/addons/sourcemod"
  if [ "$game" = csgo ]; then
    (cd scripting; for plugin in "${plugins[@]/#/shavit-}" surf_setup; do
      strict=(); [ "$plugin" = surf_setup ] && strict=(-E)  # the timer has warnings of its own
      "$sm/scripting/spcomp64" "$plugin.sp" "${strict[@]}" -i include -i . -i "$sm/scripting/include" -o "$base/plugins/$plugin.smx"
    done)
    cat "$root/cfg/sourcemod/surf/surf_game.cfg" "$root/cfg/sourcemod/surf/surf_game_csgo.cfg" >"$tree/cfg/sourcemod/surf/surf_game.cfg"
  else
    cp "$stage"/csgo/addons/sourcemod/plugins/*.smx "$base/plugins/"
    cp "$root/cfg/sourcemod/surf/surf_game.cfg" "$tree/cfg/sourcemod/surf/"
  fi
  for plugin in "${plugins[@]/#/shavit-}" surf_setup; do cp "scripting/$plugin.sp" "$base/scripting/"; done
  cp -r scripting/include "$base/scripting/"
  cp "$root/LICENSE" "$base/scripting/"
  cp configs/surf_settings.cfg configs/shavit-{advertisements,messages,styles,zones}.cfg configs/shavit-prefix.txt "$base/configs/"
  cp gamedata/* "$base/gamedata/"
  cp translations/shavit-{common,core,hud,misc,stats,wr,zones}.phrases.txt "$base/translations/"
  cp -r data/surf-zones "$base/data/"
  cp "$root/README.md" "$base/scripting/"  # says where the zones come from
  find "$tree" -exec touch -d "@$(git -C "$root" log -1 --format=%ct)" {} +
  zip=$out/$game-surf-$version.zip; rm -f "$zip"
  (cd "$tree" && find addons cfg -type f | LC_ALL=C sort | zip -q -X "$zip" -@)
  sha256sum "$zip"; stat -c %s "$zip"
done
