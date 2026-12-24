#!/bin/sh
# Replaces src with a release of ZeosLib.
# Usage: scripts/update.sh 8.0.0
# Then look at the changes with git diff, run tests/run.sh, and compare packages/ZeosLib.dpk
# with the units. When arti.patch no longer fits, look at each change again.
set -e
if [ $# -ne 1 ]; then
  echo "Usage: $0 <version of ZeosLib>" >&2
  exit 2
fi
VERSION=$1
cd "$(dirname "$0")/.."
PATCH=$(pwd)/scripts/arti.patch
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
trap 'exit 1' HUP INT TERM
NAME=zeosdbo-$VERSION-stable
curl -fsSL -o "$WORK/zeos.zip" \
  "https://downloads.sourceforge.net/project/zeoslib/Zeos%20Database%20Objects/$NAME/$NAME.zip"
unzip -q "$WORK/zeos.zip" -d "$WORK/zeos"
FROM=$WORK/zeos/src
mkdir -p "$WORK/new/src"
cp "$FROM/Zeos.inc" "$FROM/ZeosLazarus.inc" "$WORK/new/src/"
# Free Pascal finds a unit in small letters whatever a program calls it. In the sources some
# names differ from the files in their capitals, which does not work on Linux.
for dir in core plain parsesql dbc component; do
  mkdir "$WORK/new/src/$dir"
  cp "$FROM/$dir"/*.inc "$WORK/new/src/$dir/"
  for file in "$FROM/$dir"/*.pas; do
    cp "$file" "$WORK/new/src/$dir/$(basename "$file" | tr '[:upper:]' '[:lower:]')"
  done
done
# The editors for the IDE of Delphi or Lazarus. design/zeosartireg.pas takes their place.
for unit in zcomponentreg zpropertieseditor zpropertyeditor zquerysqleditor zrosqleditor \
  zsqltestform zupdatesqleditor; do
  rm "$WORK/new/src/component/$unit.pas"
done
# Belongs to no package for Lazarus, and does not compile on Linux
rm "$WORK/new/src/component/zmethodinthread.pas"
(cd "$WORK/new" && GIT_CEILING_DIRECTORIES="$WORK" git apply --whitespace=nowarn "$PATCH")
rm -rf src
mv "$WORK/new/src" src
cp "$FROM/component/ZComponent.dcr" design/ZComponent.dcr
echo "src has ZeosLib $VERSION."
