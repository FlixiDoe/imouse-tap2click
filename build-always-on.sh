#!/bin/zsh
# Build the always-on variant without modifying the upstream checkout.
set -eu
cd "${0:A:h}"
mkdir -p .build
stage=$(mktemp -d "$PWD/.build/always-on.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
cp -R Package.swift Sources build_app.sh "$stage/"
cp MouseConnection.swift "$stage/Sources/ImouTap2Click/MultitouchMonitor.swift"
cp HoldGesture.swift "$stage/Sources/ImouTap2Click/"
cd "$stage"
cat >> Sources/MultitouchSupport/MultitouchSupport.h <<'HEADER'

#include <IOKit/IOKitLib.h>
CFArrayRef MTDeviceCreateList(void) CF_RETURNS_RETAINED;
io_service_t MTDeviceGetService(MTDeviceRef device);
HEADER
sourceFile=Sources/ImouTap2Click/main.swift
# Make the checked menu entries read-only. Keep double-click configurable.
sed -i '' -E '
  /private let hidMonitor = HIDMonitor\(\)/d
  /hidMonitor\.start\(\)/d
  s/private var (leftEnabled|rightEnabled) = false .*/private let \1 = true/
  s/action: #selector\(toggle(Left|Right)\)/action: nil/
  /^(        )(leftItem|rightItem)\.target = self$/d
  /@objc private func toggleLeft\(/, /^    }$/d
  /@objc private func toggleRight\(/, /^    }$/d
  /^        updateChecks\(\)$/a\
        if requestAccessibilityIfNeeded() { updateEventTap() }
' "$sourceFile"
for side in left right; do
    grep -Fq "private let ${side}Enabled = true" "$sourceFile" || {
        echo "Unexpected upstream source for ${side} tap" >&2
        exit 1
    }
done
grep -Fq 'if requestAccessibilityIfNeeded() { updateEventTap() }' "$sourceFile"
# A separate identity keeps local permissions distinct from the signed release.
sed -i '' -e 's/com.imou.imouse-clicker/io.github.flixidoe.imouse-always-on/' \
          -e 's/<string>1.0.0<\/string>/<string>1.0.3<\/string>/' \
          -e 's|.build/arm64-apple-macosx/release/ImouTap2Click|"$(swift build -c release --show-bin-path)/ImouTap2Click"|' build_app.sh
zsh build_app.sh
codesign --verify --strict "Imouse Clicker.app"
mkdir -p ../../dist
ditto "Imouse Clicker.app" "../../dist/Imouse Clicker.app"
