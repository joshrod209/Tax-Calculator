#!/bin/sh
# Sets the build number (CFBundleVersion) to the current local date and time,
# YYYYMMDDHHMM, so each upload sorts above the last one in TestFlight.
# Run before archiving. Pass a number to use that instead.
#   ./scripts/set-build-number.sh
#   ./scripts/set-build-number.sh 202612051200
set -eu

cd "$(dirname "$0")/.."

build="${1:-$(date +%Y%m%d%H%M)}"
case "$build" in
  ''|*[!0-9]*) echo "Build number must be digits only: $build" >&2; exit 1 ;;
esac

current=$(sed -n 's/.*CURRENT_PROJECT_VERSION: "\([0-9]*\)".*/\1/p' project.yml)
if [ -n "$current" ] && [ "$build" -le "$current" ]; then
  echo "Build $build is not higher than the current $current." >&2
  exit 1
fi

# project.yml is the source; the .xcodeproj is updated too so it matches
# without running xcodegen.
sed -i '' "s/CURRENT_PROJECT_VERSION: \"[0-9]*\"/CURRENT_PROJECT_VERSION: \"$build\"/" project.yml
sed -i '' "s/CURRENT_PROJECT_VERSION = [0-9]*;/CURRENT_PROJECT_VERSION = $build;/" TaxCalculator.xcodeproj/project.pbxproj

echo "Build number set to $build"
