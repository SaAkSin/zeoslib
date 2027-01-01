#!/bin/sh
# Compiles all units with the options of Arti Studio, and runs the tests with SQLite.
# Set FPC to the compiler to choose another one, and ZEOS_TESTS to test other databases too:
# tests/ZeosTests.dpr tells how.
# With ARTI_STUDIO as the folder of the sources of Arti Studio, the unit for its IDE is
# compiled and tested as well, and so is TZPageSource.
set -e
cd "$(dirname "$0")/.."
PACKAGE_PATHS=
for dir in core plain parsesql dbc component; do
  PACKAGE_PATHS="$PACKAGE_PATHS -Fusrc/$dir -Fisrc/$dir"
done
. scripts/fpc.sh
OUT=build/tests
rm -rf "$OUT"
mkdir -p "$OUT"
# A program that uses every unit of ZeosLib, so that none is forgotten
{
  echo 'program AllUnits;'
  echo 'uses'
  find src -name '*.pas' | sort | sed 's|.*/||; s|\.pas$||; $!s|$|,|; $s|$|;|'
  echo 'begin'
  echo 'end.'
} > "$OUT/AllUnits.dpr"
compile -v0e "-FU$OUT" "-FE$OUT" "$OUT/AllUnits.dpr"
"$OUT/AllUnits"
# The package for the palette has to name every unit.
sed -n "s|.* in '\.\./\(.*\)'.*|\1|p" packages/ZeosLib.dpk | sort > "$OUT/listed"
find src design arti -name '*.pas' | sort > "$OUT/found"
diff "$OUT/listed" "$OUT/found"
compile -v0e -gl "-FU$OUT" "-FE$OUT" tests/ZeosTests.dpr
"$OUT/ZeosTests"
if [ -n "$ARTI_STUDIO" ]; then
  mkdir -p "$OUT/design" "$OUT/pages"
  PACKAGE_PATHS="$PACKAGE_PATHS -Fuarti -dVCL_HEADLESS -Fudesign -Fu$ARTI_STUDIO/src/vcl
    -Fu$ARTI_STUDIO/src/lnet/src -Fi$ARTI_STUDIO/src/lnet/src -Fu$ARTI_STUDIO/src/ide
    -Fu$ARTI_STUDIO/src/packages -Fu$ARTI_STUDIO/src/terminal -Fu$ARTI_STUDIO/src/sql
    -Fu$ARTI_STUDIO/src/uml -Fu$ARTI_STUDIO/src/paravel/src -Fu$ARTI_STUDIO/src/mcp/src
    -Fu$ARTI_STUDIO/src/update -Fu$ARTI_STUDIO/src/misihi/tools"
  compile -v0e -gl "-FU$OUT/design" "-FE$OUT" tests/DesignTests.dpr
  VCL_HEADLESS=1 "$OUT/DesignTests" "$(pwd)/packages/ZeosLib.dpk"
  compile -v0e -gl "-FU$OUT/design" "-FE$OUT" tests/PageTests.dpr
  "$OUT/PageTests" "$OUT/pages"
fi
