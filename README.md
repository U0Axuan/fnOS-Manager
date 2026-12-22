# fnOS Manager
Independent read-only client for fnOS owners on Windows and Gizlet ARM64. Version 0.3.0 covers HTTPS device profiles, WSS login with optional TOTP, system, network and storage monitoring. No system or file changes. Use the final HTTPS origin of your own NAS. The web target is deferred until cross-origin NAS access can be verified.

Flutter 3.47.0, flutter_gizlet 0.4.1. On Windows install Visual Studio Desktop C++ tools and Flutter. Run flutter create --platforms=windows --no-pub . then flutter pub get and flutter run -d windows. Use scripts/dev.sh test, run, build or package from Bash. Keyboard Tab/Enter, mouse and handheld D-pad/A/B are target inputs. See the beta notes below.

Copyright 2026 U0Axuan. GPL-3.0-only. See LICENSE. Unofficial client. Protocol references include https://github.com/Timandes/pyfnos and user-run compatibility tests.
Windows can remember a password after successful login using current-user DPAPI. Enable only on a private Windows account. Anyone using that account can access its saved password. Clearing the local profile does not revoke NAS sessions. Gizlet remembers only address and username when its home directory is writable.

## 0.3.0 公测说明

完整解压 Windows x64 ZIP 后运行 fnos_manager.exe。先选「离线体验」查看模拟数据。真机请用低权限测试账号，确认地址属于自己的设备。支持可信 HTTPS、设备 ID 和 FN Connect 短链接。仅支持只读状态查询。

登录成功才更新本地记录。Windows 密码保存默认关闭，仅在个人电脑上勾选。断开仅关闭本地连接，清除记录需点「清除本机登录信息」。虚拟键盘提供英文和符号，中文请使用系统输入法。网络与磁盘读写保留设备原始数值。

验收时检查双重验证、重启回填、切换设备、断网重连和清除记录。反馈请附版本、操作系统、步骤和脱敏报错。不要提交登录信息、抓包或原始日志。

## 下载和更新

[正式版](https://github.com/U0Axuan/fnOS-Manager/releases/latest) · [开发版及公测包](https://github.com/U0Axuan/fnOS-Manager/releases) · [Gizlet Store](https://gizlet.io/github.com/u0axuan/fnos-manager)

正式版使用 vX.Y.Z 标签，开发版使用 vX.Y.Z-dev.N 标签。首个正式版发布前，请在 Releases 中选择带 Pre-release 标记的公测版。Windows 便携包附 SHA256SUMS.txt。使用 PowerShell 执行 Get-FileHash .\fnOS-Manager-Windows-x64.zip 核对下载文件。更新时退出客户端并解压到新文件夹。

Gizlet 通过启动器选择更新频道。Windows 便携版需自行下载目标版本。没有内置静默更新。
在 Windows 顶栏选择「更新频道」，默认为 Stable，切换 Dev 后点击「检查更新」。仅查询公开 GitHub 版本，不传输 NAS 信息。复制下载页链接后在浏览器下载并核对校验值。

## 0.4 文件下载

登录后点顶栏「文件」，进入个人目录，点击文件，确认本机保存目录。默认使用用户目录下的 Downloads/fnOS，可编辑为其他本地绝对路径。重复名称自动编号，关闭文件页会取消未完成的传输。下载链接仅在内存中使用，限制为同源 HTTPS，不跟随跳转。暂不支持文件夹打包或断点续传。可在离线体验中保存示例文本。

协议互操作参考 Timandes/pyfnos 的 file.ls 和 XDORG-N1/fnOSTV 的 file.download。目标系统 1.2.1202 尚需实际账号验证目录、下载和掌机保存路径。
