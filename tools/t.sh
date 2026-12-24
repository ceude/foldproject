#!/bin/bash
# Builds and runs the tests; one line per kind of failure.
export PATH=/opt/swift-dl/usr/bin:$PATH; cd "$(dirname "$0")/.."
swift build --build-tests 2>&1 | grep -E "error|Build comp" | head -20
swift test --skip-build --parallel 2>&1 | grep -E " error: |Executed" | sed 's/.*FoldCoreTests\///' | cut -c1-420 | awk '{match($0,/(StyleID|test[A-Za-z]+)[^,]*/); k=substr($0,1,60); if (match($0,/StyleID\.[a-z]+/)) k=k substr($0,RSTART,RLENGTH)} !s[k]++' | head -${1:-25}
