#!/bin/bash
# What one round on the build machine does. Prints what matters; long output goes to a file.
xcodebuild -version | head -1; ls -d /Applications/Xcode_2*.app 2>/dev/null | tr '\n' ' '
N=$(xcrun simctl list devices available | grep -oE 'iPhone 1[78] Pro \(' | sed 's/ ($//' | tail -1); echo "on $N"
D="platform=iOS Simulator,name=$N"
xcodebuild build-for-testing -project PulseCore.xcodeproj -scheme PulseCore -destination "$D" -derivedDataPath ../dd CODE_SIGN_IDENTITY=- COMPILER_INDEX_STORE_ENABLE=NO ONLY_ACTIVE_ARCH=YES -IDEBuildingContinueBuildingAfterErrors=YES > ../log.txt 2>&1; r=$?
grep -E '(error|warning): ' ../log.txt | grep -v 'appintents\|SwiftCompile' | sed "s#$PWD/##" | sort -u | head -260
echo "build ended with $r"; tail -5 ../log.txt
exit $r
