#!/bin/zsh
# Run only from the project root. The seed test refuses any device except the two created here.
set -euo pipefail
src="$PWD/docs/国际化-2026-12-15/upgrade"
old="$PWD/DerivedData/MigraineOptimizationQA/Upgrade-20261215"
target="$1"
bundle=com.xxl.migraine-note
function verifyMigraineSimBundle() {
    local plist="$1/Info.plist"
    [[ "$(plutil -extract CFBundleIdentifier raw -o - "$plist")" == "$bundle" ]] || return 1
    [[ "$(plutil -extract CFBundleShortVersionString raw -o - "$plist")" == "$2" ]] || return 1
    [[ "$(plutil -extract CFBundleVersion raw -o - "$plist")" == "$3" ]] || return 1
    [[ "$(plutil -extract DTPlatformName raw -o - "$plist")" == iphonesimulator ]] || return 1
}
verifyMigraineSimBundle "$target" 1.9.2 4
suffix=Build/Products/Release-iphonesimulator/migraine_note.app
verifyMigraineSimBundle "$old/Old/$suffix" 1.9 2
verifyMigraineSimBundle "$old/New/$suffix" 1.9.1 3
work=$(mktemp -d "$PWD/DerivedData/InternationalizationQA/upgrade-XXXXXXXX")
echo "Output $work"
git archive 15cf36b8e900c53ec08648afc2aacd88d05a0363 migraine_note | tar -x -C "$work"
for stage in Old New; do
    xcrun simctl create "Migraine-$stage-${work:t}" com.apple.CoreSimulator.SimDeviceType.iPhone-16 com.apple.CoreSimulator.SimRuntime.iOS-27-0 > "$work/$stage-device"
done
sed -e "s/FIXTURE_DEVICE_1/$(cat "$work/Old-device")/" -e "s/FIXTURE_DEVICE_2/$(cat "$work/New-device")/" \
    "$src/UpgradeSeedTests.swift.in" > "$work/migraine_note/migraine_noteTests/UpgradeSeedTests.swift"
for stage in Old New; do
    sim="$(cat "$work/$stage-device")"
    xcrun simctl bootstatus "$sim" -b > "$work/$stage-boot.log"
    xcodebuild -project "$work/migraine_note/migraine_note.xcodeproj" -scheme migraine_note \
        -configuration Debug -destination "platform=iOS Simulator,id=$sim" -derivedDataPath "$work/Build" -jobs 2 \
        -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 test \
        -only-testing:migraine_noteTests/UpgradeSeedTests -resultBundlePath "$work/$stage-seed.xcresult" > "$work/$stage-seed.log" 2>&1
    xcrun simctl install "$sim" "$old/$stage/$suffix"
    xcrun simctl privacy "$sim" revoke location "$bundle"
    before=$(xcrun simctl get_app_container "$sim" "$bundle" data)
    pref="$before/Library/Preferences/$bundle.plist"
    xcrun simctl spawn "$sim" defaults write "$pref" hasCompletedOnboarding -bool YES
    xcrun simctl spawn "$sim" defaults write "$pref" recording_comfort_mode -bool YES
    xcrun simctl spawn "$sim" defaults write "$pref" app_theme -string 深色模式
    for combo in before:zh_CN zh-Hans:zh_CN en:en_GB zh-Hant:zh_TW ja:ja_JP fr:fr_FR zh-Hans:en_US; do
        lang="${combo%:*}"
        region="${combo#*:}"
        prefix="$work/$stage-$lang-$region"
        if [[ "$lang" == before ]]; then
            lang=zh-Hans
        elif [[ "$combo" == zh-Hans:zh_CN ]]; then
            xcrun simctl install "$sim" "$target"
            verifyMigraineSimBundle "$(xcrun simctl get_app_container "$sim" "$bundle" app)" 1.9.2 4
        fi
        xcrun simctl launch "$sim" "$bundle" -AppleLanguages "($lang)" -AppleLocale "$region"
        sleep 5
        xcrun simctl io "$sim" screenshot "$prefix.png" >/dev/null 2>&1
        xcrun simctl terminate "$sim" "$bundle"
        data="$(xcrun simctl get_app_container "$sim" "$bundle" data)"
        python3 -B "$src/check.py" "$data" > "$prefix.json"
        diff -u "$work/$stage-before-zh_CN.json" "$prefix.json"
        echo "$stage $combo 9 tables + prefs OK"
    done
    xcrun simctl shutdown "$sim"
done
