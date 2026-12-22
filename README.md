# fnOS Manager
Independent read-only client for fnOS owners on Windows and Gizlet ARM64. Target 0.1.0 covers HTTPS device profiles, WSS login with optional TOTP, system, network and storage monitoring. No system or file changes. No credential persistence. Use the final HTTPS origin of your own NAS. The web target is deferred until cross-origin NAS access can be verified.

Flutter 3.47.0, flutter_gizlet 0.4.1. On Windows install Visual Studio Desktop C++ tools and Flutter. Run flutter create --platforms=windows --no-pub . then flutter pub get and flutter run -d windows. Use scripts/dev.sh test, run, build or package from Bash. Keyboard Tab/Enter, mouse and handheld D-pad/A/B are target inputs. See TASKS.md for outstanding validation.

Copyright 2026 U0Axuan. GPL-3.0-only. See LICENSE. Unofficial client. Protocol references include https://github.com/Timandes/pyfnos and user-run compatibility tests.
Windows can remember a password after successful login using current-user DPAPI. Enable only on a private Windows account. Anyone using that account can access its saved password. Clearing the local profile does not revoke NAS sessions. Gizlet remembers only address and username when its home directory is writable.
