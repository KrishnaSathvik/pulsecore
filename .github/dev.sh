#!/bin/bash
# What one round on the build machine does. Prints what matters; long output goes to a file.
# .github/round.txt says what to do after the build: tall (whole-screen pictures), ui (flow tests), watch.
xcodebuild -version | sed -n 1p
N=$(xcrun simctl list devices available | grep -oE 'iPhone 1[78] Pro \(' | sed 's/ ($//' | tail -1); echo "on $N"
D="platform=iOS Simulator,name=$N"; [ -z "$ROLE" ] && [ "$(uname -m)" = arm64 ] && ROLE=arm; ROUND=$(cat .github/round${ROLE:+-$ROLE}.txt 2>/dev/null)
lim() { local t=$1; shift; "$@" & local p=$!; ( sleep $t; kill $p 2>/dev/null ) & local w=$!; wait $p; local r=$?; kill $w 2>/dev/null; return $r; }
xcodebuild build-for-testing -project PulseCore.xcodeproj -scheme PulseCore -destination "$D" -derivedDataPath ../dd CODE_SIGN_IDENTITY=- COMPILER_INDEX_STORE_ENABLE=NO ONLY_ACTIVE_ARCH=YES SWIFT_OPTIMIZATION_LEVEL=-O -IDEBuildingContinueBuildingAfterErrors=YES > ../log.txt 2>&1; r=$?
grep -E '(error|warning): ' ../log.txt | grep -v 'appintents\|SwiftCompile\|^@__swiftmacro\|not stripping' | sed "s#$PWD/##" | sort -u | head -260
echo "build ended with $r"; tail -5 ../log.txt
[ $r = 0 ] || exit 0
B=app.pulsecore.ios
P=../dd/Build/Products/Debug-iphonesimulator
part() { rm -rf ../now; mkdir ../now; for f in "$c"/Documents/tall/*.jpg; do [ -f ../sent-$1/$(basename "$f") ] || { cp "$f" ../now/; touch ../sent-$1/$(basename "$f"); }; done; bash .github/post.sh part-$1 ../now; }
tall() { # name, then launch arguments
  local n=$1; shift; rm -rf ../sent-$n; mkdir ../sent-$n; xcrun simctl terminate "$U" $B 2>/dev/null
  local c=$(xcrun simctl get_app_container "$U" $B data); rm -rf "$c/Documents/tall"
  xcrun simctl launch "$U" $B -test -tall "$@" >/dev/null
  local e=$(( $(date +%s) + 900 )); while [ ! -f "$c/Documents/tall/done" ] && [ $(date +%s) -lt $e ]; do sleep 3; [ $(ls "$c"/Documents/tall/*.jpg 2>/dev/null | wc -l) -gt $(( $(ls ../sent-$n 2>/dev/null | wc -l) + 14 )) ] && part $n; xcrun simctl spawn "$U" launchctl list 2>/dev/null | grep -q $B || { echo "app stopped during $n"; break; }; done
  part $n; echo "$n: $(ls "$c"/Documents/tall/*.jpg 2>/dev/null | wc -l) pictures"
}
if [[ $ROUND == *tall* ]]; then
  U=$(xcrun simctl list devices available -j | jq -r --arg n "$N" '[.devices[][]|select(.name==$n)]|last.udid'); xcrun simctl boot "$U" 2>/dev/null; xcrun simctl bootstatus "$U" -b >/dev/null
  xcrun simctl install "$U" $P/PulseCore.app && for w in $ROUND; do case $w in
    tall-light*) tall light $(echo "$w" | grep -q : && echo -only "${w#*:}");;
    tall-dark*) tall dark -dark $(echo "$w" | grep -q : && echo -only "${w#*:}");;
    tall-big*) tall big -big $(echo "$w" | grep -q : && echo -only "${w#*:}");; esac; done
  find ~/Library/Logs/DiagnosticReports -name 'PulseCore*' -newer ../log.txt 2>/dev/null | head -1 | xargs -I{} sh -c 'cut -c1-3500 "{}"'
fi
if [[ $ROUND == *store* ]]; then
  U=$(xcrun simctl list devices available -j | jq -r --arg n "$N" '[.devices[][]|select(.name==$n)]|last.udid'); xcrun simctl boot "$U" 2>/dev/null; xcrun simctl bootstatus "$U" -b >/dev/null; xcrun simctl install "$U" $P/PulseCore.app; mkdir -p ../out/store
  xcrun simctl status_bar "$U" override --time 9:41 --batteryState discharging --batteryLevel 100 --wifiBars 3 --cellularBars 4 2>/dev/null
  snap() { local n=$1; shift; xcrun simctl terminate "$U" $B 2>/dev/null; xcrun simctl launch "$U" $B -test -clean -now 2026-12-30T07:24 "$@" >/dev/null; sleep 12; xcrun simctl io "$U" screenshot --type=png ../out/store/$n.png >/dev/null 2>&1; }
  snap welcome; for n in today sleep pattern energy training labs privacy; do snap $n -example everyday -nobar -shot $n; done; snap no-watch -case phone -stand; ls ../out/store
fi
newer() { [ "$(git ls-remote origin "refs/heads/$GITHUB_REF_NAME" | cut -f1)" != "$(git rev-parse HEAD)" ]; }
if [[ $ROUND == *ui* ]]; then
  O=''; for w in $ROUND; do case $w in ui:*) O="$O -only-testing:PulseCoreUITests/${w#ui:}";; esac; done
  : > ../ui.txt; ( n=0; while sleep 45; do newer && pkill -f test-without-building; k=$(grep -cE "Test Case.*(passed|failed)" ../ui.txt); [ $k -gt $n ] && { n=$k; rm -rf ../now; mkdir ../now; grep -E "Test Case.*(passed|failed)|error: |AUDIT" ../ui.txt | sed "s#$PWD/##" > ../now/ui-so-far.txt; bash .github/post.sh part-ui ../now; }; done ) & SO=$!
  rm -rf ../r.xcresult; lim 2700 xcodebuild test-without-building -project PulseCore.xcodeproj -scheme PulseCore -destination "$D" -derivedDataPath ../dd -resultBundlePath ../r.xcresult $O > ../ui.txt 2>&1
  kill $SO 2>/dev/null
  grep -E "Test Case.*(passed|failed)|error: |AUDIT|Executed" ../ui.txt | sed "s#$PWD/##" | sort -u | head -200
  rm -rf ../att; mkdir -p ../out/ui; xcrun xcresulttool export attachments --path ../r.xcresult --output-path ../att >/dev/null 2>&1
  jq -r '.[].attachments[]|[.exportedFileName,.suggestedHumanReadableName]|@tsv' ../att/manifest.json 2>/dev/null | while IFS=$'\t' read -r a b; do case $a in *.png|*.jpg|*.jpeg|*.heic) sips -s format jpeg -s formatOptions 85 "../att/$a" --out "../out/ui/${b%.*}.jpg" >/dev/null 2>&1;; esac; done; ls ../out/ui | wc -l
fi
if [[ $ROUND == *watch* ]]; then
  W=$(xcrun simctl list devices available -j | jq -r '[.devices[][]|select(.name|test("Apple Watch.*(46mm|Ultra)"))]|last.udid'); echo "watch $W"
  xcodebuild build -project PulseCore.xcodeproj -scheme PulseCoreWatch -destination "id=$W" -derivedDataPath ../ddw CODE_SIGN_IDENTITY=- COMPILER_INDEX_STORE_ENABLE=NO > ../w.txt 2>&1; tail -2 ../w.txt; grep 'error: ' ../w.txt | sort -u | head
  xcrun simctl boot "$W" 2>/dev/null; xcrun simctl bootstatus "$W" -b >/dev/null
  A=$(ls -d ../ddw/Build/Products/Debug-watchsimulator/*.app | head -1); xcrun simctl install "$W" "$A"; I=$(plutil -extract CFBundleIdentifier raw "$A/Info.plist"); mkdir -p ../out/watch
  for p in 0 1 2 3; do xcrun simctl terminate "$W" $I 2>/dev/null; xcrun simctl launch "$W" $I -example -page $p >/dev/null; sleep 9; xcrun simctl io "$W" screenshot ../out/watch/watch-$p.png >/dev/null 2>&1; done
  # A run is started, the app is closed in the middle, and opened again.
  xcrun simctl terminate "$W" $I 2>/dev/null; xcrun simctl launch "$W" $I -example -run >/dev/null; sleep 14; xcrun simctl io "$W" screenshot ../out/watch/run-1.png >/dev/null 2>&1; xcrun simctl terminate "$W" $I; sleep 10; xcrun simctl launch "$W" $I -example >/dev/null; sleep 9; xcrun simctl io "$W" screenshot ../out/watch/run-2-back.png >/dev/null 2>&1; ls ../out/watch
fi
exit 0
