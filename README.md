# fnOS Manager
Independent client for fnOS owners on Windows and Gizlet ARM64. Version 0.7.0 covers HTTPS device profiles, WSS login with optional TOTP, system, network and storage monitoring. Confirmed application operations can change NAS state. Use the final HTTPS origin of your own NAS. The web target is deferred until cross-origin NAS access can be verified.

Flutter 3.47.0, flutter_gizlet 0.4.1. On Windows install Visual Studio Desktop C++ tools and Flutter. Run flutter create --platforms=windows --no-pub . then flutter pub get and flutter run -d windows. Use scripts/dev.sh test, run, build or package from Bash. Keyboard Tab/Enter, mouse and handheld D-pad/A/B are target inputs. See the beta notes below.

Copyright 2026 U0Axuan. GPL-3.0-only. See LICENSE. Unofficial client. Protocol references include https://github.com/Timandes/pyfnos and user-run compatibility tests.
Windows can remember a password after successful login using current-user DPAPI. Enable only on a private Windows account. Anyone using that account can access its saved password. Clearing the local profile does not revoke NAS sessions. Gizlet remembers only address and username when its home directory is writable.

## 使用说明

完整解压 Windows x64 ZIP 后运行 fnos_manager.exe。先选「离线体验」查看模拟数据。真机请用低权限测试账号，确认地址属于自己的设备。支持可信 HTTPS、设备 ID 和 FN Connect 短链接。安装、升级与启动需要账号具备相应权限。

登录成功才更新本地记录。Windows 密码保存默认关闭，仅在个人电脑上勾选。断开仅关闭本地连接，清除记录需点「清除本机登录信息」。虚拟键盘提供英文和符号，中文请使用系统输入法。网络与磁盘读写保留设备原始数值。

验收时检查双重验证、重启回填、切换设备、断网重连和清除记录。反馈请附版本、操作系统、步骤和脱敏报错。不要提交登录信息、抓包或原始日志。

## 下载和更新

[正式版](https://github.com/U0Axuan/fnOS-Manager/releases/latest) · [开发版及公测包](https://github.com/U0Axuan/fnOS-Manager/releases) · [Gizlet Store](https://gizlet.io/github.com/u0axuan/fnos-manager)

正式版使用 vX.Y.Z 标签，开发版使用 vX.Y.Z-dev.N 标签。开发版在 Releases 中标为 Pre-release。Windows 便携包附 SHA256SUMS.txt。使用 PowerShell 执行 Get-FileHash .\fnOS-Manager-Windows-x64.zip 核对下载文件。更新时退出客户端并解压到新文件夹。

Gizlet 通过启动器选择更新频道。Windows 便携版需自行下载目标版本。没有内置静默更新。
在 Windows 顶栏选择「更新频道」，默认为 Stable，切换 Dev 后点击「检查更新」。仅查询公开 GitHub 版本，不传输 NAS 信息。复制下载页链接后在浏览器下载并核对校验值。

## 0.4 文件下载

登录后点顶栏「文件」，进入个人目录，点击文件，确认本机保存目录。默认使用用户目录下的 Downloads/fnOS，可编辑为其他本地绝对路径。重复名称自动编号，关闭文件页会取消未完成的传输。下载链接仅在内存中使用，限制为同源 HTTPS，不跟随跳转。暂不支持文件夹打包或断点续传。可在离线体验中保存示例文本。

协议互操作参考 Timandes/pyfnos 的 file.ls 和 XDORG-N1/fnOSTV 的 file.download。目标系统 1.2.1202 尚需实际账号验证目录、下载和掌机保存路径。

## 0.5 应用中心

点击「应用」查看已安装应用、应用商店和可升级版本。网页入口只打开同一台 NAS 的 HTTPS 地址，不传递会话凭据。没有浏览器的设备可复制地址。原生桌面组件、仅 HTTP 服务请从飞牛桌面打开。

1. 启动已停止应用前确认应用标识。启动后刷新状态，再点击打开。
2. 安装或升级前核对应用来源、版本和真实卷号。若未返回原卷号，请先在 NAS 上确认，不能确定时请取消。可升级列表仅比较数字版本。
3. 「下载并检查」会让 NAS 下载软件包。若需额外授权、向导或处理依赖，请转到飞牛应用中心。请先阅读软件许可，确认后才提交任务。升级可能中断服务，建议先备份。
4. 仅在任务成功且已安装版本匹配时报告完成。停止等待或断线不会撤销已提交任务，重试前先到飞牛桌面检查。

当前采用社区互操作资料 Blue-Mink/moo、upchr/meow 和 fnOS 应用中心接口参考。未在 fnOS 1.2.1202 上验证写入操作。测试只使用模拟应用与任务。

## 0.6 界面与操作

首次启动时，Windows 聚焦设备地址，掌机优先聚焦屏幕键盘按钮。方向键移动，A 选择，B 返回，屏幕键盘 X 退格。使用 Tab、Enter 和鼠标也可操作。系统明暗模式决定配色。登录后从顶栏进入文件或应用，监控页顶部固定概览、硬件、存储分组。

进入离线体验 → 文件 → 示例目录 → 示例文件 → 保存。搜索仅过滤当前目录，清空搜索可恢复列表。离线示例由本机生成。真实数据来自当前 NAS 账号，查看文件需要读取权限。下载会写入本机，安装升级另需 NAS 管理权限和确认。应用查询失败时可刷新或打开飞牛桌面。退出后不保存搜索和监控数据，登录信息与更新频道按本机设置保留。

## 0.7.0
卡片点击标题查看可滚动详情。应用和桌面跳转前可取消、复制地址或扫码。二维码只编码目标 HTTPS 地址，请勿公开分享。系统升级入口支持读取当前版本、剩余空间和运行时间，固件检查和安装由飞牛桌面完成。
「应用 → 详情」可直接查看版本、安装卷和状态。若商店返回介绍和变更说明，也会在客户端内显示。
