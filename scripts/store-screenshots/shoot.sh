#!/bin/zsh
#
# Retakes the App Store screenshots (#65) from nothing: builds the app, makes
# its own simulator, loads the sample people, captures every storyboard frame
# and composes the captioned set.
#
#   scripts/store-screenshots/shoot.sh [output-dir]
#
# Output (default ~/Pictures/KIT App Store Screenshots (Mail)):
#   mail/           the set, in store order, 1320 x 2868
#   options/        other drawings of some frames
#   plain/          the captures they are drawn from
#
# To redraw without retaking: compose.sh <output-dir>/plain <output-dir>
#
# Options, as environment variables:
#   RUNTIME      simulator runtime          (com.apple.CoreSimulator.SimRuntime.iOS-27-2)
#   KEEP_SIM=1   leave the simulator running afterwards
#   DERIVED      derived data folder        (a fresh temporary one)
#
# Frames and captions are in compose/. If a system screen moves (the widget
# gallery, the Lock Screen editor), the failing step's screenshot and element tree are in
# <output-dir>/results.xcresult.

set -euo pipefail

here=${0:A:h}
repo=${here:h:h}
out=${1:-$HOME/Pictures/KIT App Store Screenshots (Mail)}
runtime=${RUNTIME:-com.apple.CoreSimulator.SimRuntime.iOS-27-2}
sim_name="KIT Store Shots"
bundle=slavins.co.KeepInTouch
project=(-project "$repo/StayInTouch/StayInTouch.xcodeproj" -scheme "KeepInTouch Screenshots")

mkdir -p "$out/plain"
out=${out:A}
if [[ -n ${DERIVED:-} ]]; then
  derived=$DERIVED
else
  derived=$(mktemp -d "${TMPDIR:-/tmp}/kit-shots.XXXXXX")
fi
udid=""

finish() {
  [[ -n $udid && -z ${KEEP_SIM:-} ]] && xcrun simctl shutdown "$udid" 2>/dev/null || true
  [[ -z ${DERIVED:-} ]] && rm -rf "$derived" || true
}
trap finish EXIT
# zsh runs the EXIT trap on a signal only if the signal exits.
trap 'exit 130' INT
trap 'exit 143' TERM

step() { print -P "%B==> $1%b" }

step "Simulator"
# Only ever the simulator this script makes, by its own name.
xcrun simctl list devices | sed -n "s/^ *$sim_name (\([0-9A-F-]\{36\}\)).*/\1/p" | while read -r old; do
  xcrun simctl shutdown "$old" 2>/dev/null || true
  xcrun simctl delete "$old"
done
udid=$(xcrun simctl create "$sim_name" "iPhone 18 Pro Max" "$runtime")
xcrun simctl boot "$udid"

step "Build"
xcodebuild $project -destination "id=$udid" -derivedDataPath "$derived" -jobs 4 \
  build-for-testing > "$out/build.log" 2>&1 || { tail -20 "$out/build.log"; exit 1 }

app="$derived/Build/Products/Debug-iphonesimulator/StayInTouch.app"
step "Prepare"
xcrun simctl bootstatus "$udid" -b > /dev/null
# A 12-hour clock, so the status bar reads 9:41. Read at boot, so restart.
xcrun simctl spawn "$udid" defaults write -g AppleICUForce24HourTime -bool false
xcrun simctl shutdown "$udid"
xcrun simctl boot "$udid"
xcrun simctl bootstatus "$udid" -b > /dev/null
xcrun simctl ui "$udid" appearance light
xcrun simctl status_bar "$udid" override --time "$(date +%Y-%m-%d)T09:41:00.000$(date +%z | sed 's/..$/:&/')" \
  --dataNetwork wifi --wifiMode active --wifiBars 3 \
  --cellularMode active --cellularBars 4 --operatorName "" \
  --batteryState discharging --batteryLevel 100
xcrun simctl install "$udid" "$app"
xcrun simctl addmedia "$udid" "$here/people.vcf"

# shoot <test>: one UI test, writing into plain/. A busy Mac can starve a
# system prompt past its timeout, so a failed step gets one more try.
shoot() {
  local result="$out/results.xcresult" try
  for try in 1 2; do
    rm -rf "$result"
    TEST_RUNNER_KIT_SHOTS_DIR="$out/plain" xcodebuild $project \
      -destination "id=$udid" -derivedDataPath "$derived" -parallel-testing-enabled NO \
      -resultBundlePath "$result" \
      -only-testing:"StayInTouchUITests/StoreScreenshotTests/$1" \
      test-without-building > "$out/test.log" 2>&1 && return
    grep -E "error:" "$out/test.log" | head -5
  done
  exit 1
}

rm -f "$out"/{plain,mail,options}/*.png(N)
xcrun simctl privacy "$udid" grant contacts $bundle
step "Choosing people"; shoot testOnboardingPeople
step "Home, person, log, Stats"; shoot testAppScreens
step "Reminder"
# The app's own reminder, word for word (NotificationScheduler), delivered now
# rather than at the hour it is scheduled for. In large type, like the app
# screens.
xcrun simctl ui "$udid" content_size extra-extra-extra-large
xcrun simctl push "$udid" $bundle "$here/reminder.json" > /dev/null
shoot testLockScreenReminder
xcrun simctl ui "$udid" content_size large
step "Lock Screen widgets"; shoot testLockScreenWidgets
step "Home Screen widgets"; shoot testWidgets
# Taken here, once the test runner's icon is off the Home Screen.
xcrun simctl uninstall "$udid" slavins.co.KeepInTouchUITests.xctrunner
sleep 2
xcrun simctl io "$udid" screenshot "$out/plain/06-widgets.png" > /dev/null 2>&1

step "Reminder banner"
# The same reminder again as a banner. Over Settings, a plain page: it is glass.
xcrun simctl ui "$udid" content_size extra-extra-extra-large
xcrun simctl launch "$udid" com.apple.Preferences > /dev/null
sleep 5
probe=$out/probe
xcrun simctl io "$udid" screenshot "$probe-before.png" > /dev/null 2>&1
xcrun simctl push "$udid" $bundle "$here/reminder.json" > /dev/null
# The banner is up once the screen no longer matches.
for _ in {1..40}; do
  xcrun simctl io "$udid" screenshot "$probe.png" > /dev/null 2>&1
  cmp -s "$probe.png" "$probe-before.png" || break
done
sleep 1
xcrun simctl io "$udid" screenshot "$out/plain/05-reminder.png" > /dev/null 2>&1
cmp -s "$out/plain/05-reminder.png" "$probe-before.png" && { echo "The reminder never showed"; exit 1 }
rm -f "$probe.png" "$probe-before.png"
xcrun simctl terminate "$udid" com.apple.Preferences
xcrun simctl ui "$udid" content_size large

step "Compose"
"$here/compose.sh" "$out/plain" "$out"
rm -rf "$out/results.xcresult" "$out/build.log" "$out/test.log"

step "Done: $out"
