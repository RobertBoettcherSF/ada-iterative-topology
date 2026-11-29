#!/bin/sh
# VERSION and the Ada constants must agree (the stamp reads the Ada ones).
set -e
cd "$(dirname "$0")/.."
MAJOR=$(sed -n 's/.*Version_Major : constant := \([0-9]*\);.*/\1/p' src/core/iterative_topology.ads)
MINOR=$(sed -n 's/.*Version_Minor : constant := \([0-9]*\);.*/\1/p' src/core/iterative_topology.ads)
if [ "$(tr -d '[:space:]' < VERSION)" != "$MAJOR.$MINOR" ]; then
  echo "VERSION ($(cat VERSION)) differs from src/core/iterative_topology.ads ($MAJOR.$MINOR)"
  exit 1
fi
