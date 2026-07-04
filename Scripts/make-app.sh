#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release

APP="AgentMonitor.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp .build/release/AgentMonitor "$APP/Contents/MacOS/AgentMonitor"
cp Info.plist "$APP/Contents/Info.plist"

echo "Built $APP"
