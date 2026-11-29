#!/bin/sh
# VERSION and the Ada constants must agree (the stamp reads the Ada ones).
set -e
cd "$(dirname "$0")/.."
MAJOR=$(sed -n 's/.*Version_Major : constant := \([0-9]*\);.*/\1/p' src/core/iterative_topology.ads)
MINOR=$(sed -n 's/.*Version_Minor : constant := \([0-9]*\);.*/\1/p' src/core/iterative_topology.ads)
PATCH=$(sed -n 's/.*Version_Patch : constant := \([0-9]*\);.*/\1/p' src/core/iterative_topology.ads)
# D-005: vX.Y when the patch is 0, else vX.Y.Z.
if [ "$PATCH" = 0 ]; then WANT="$MAJOR.$MINOR"; else WANT="$MAJOR.$MINOR.$PATCH"; fi
if [ "$(tr -d '[:space:]' < VERSION)" != "$WANT" ]; then
  echo "VERSION ($(cat VERSION)) differs from src/core/iterative_topology.ads ($WANT)"
  exit 1
fi
