#!/usr/bin/env bash
set -eu
flutter pub get
case "$1" in
 test) flutter analyze && flutter test ;;
 run) flutter run -d windows ;;
 build) flutter build windows ;;
 package)
 flutter pub run flutter_gizlet:flutter_gizlet build --arch=arm64 --cpu=generic --release
 mkdir -p dist; cp build/gizlet/*.gzl dist/ ;;
esac
