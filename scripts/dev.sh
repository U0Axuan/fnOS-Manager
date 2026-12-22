#!/usr/bin/env bash
set -eu
flutter pub get
case "$1" in
 test) flutter analyze && flutter test ;;
 run) flutter run -d windows ;;
 build) flutter build windows ;;
 package) flutter pub global activate flutter_gizlet 0.4.1
 flutter pub global run flutter_gizlet build --arch=arm64 --cpu=generic --release
 mkdir -p dist; cp build/gizlet/*.gzl dist/ ;;
esac
