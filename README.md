# fnOS Manager
Independent client for fnOS owners on Windows and Gizlet ARM64. Version 0.12.0 covers HTTPS device profiles, WSS login with optional TOTP, system, network and storage monitoring. Confirmed application operations can change NAS state. Use the final HTTPS origin of your own NAS. The web target is deferred until cross-origin NAS access can be verified.

Flutter 3.47.0, flutter_gizlet 0.4.1. On Windows install Visual Studio Desktop C++ tools and Flutter. Run flutter create --platforms=windows --no-pub . then flutter pub get and flutter run -d windows. Use scripts/dev.sh test, run, build or package from Bash. Keyboard Tab/Enter, mouse and handheld D-pad/A/B are target inputs. See the beta notes below.

Copyright 2026 U0Axuan. GPL-3.0-only. See LICENSE. Unofficial client. Protocol references include https://github.com/Timandes/pyfnos and user-run compatibility tests.
Windows can remember a password after successful login using current-user DPAPI. Enable only on a private Windows account. Anyone using that account can access its saved password. Clearing the local profile does not revoke NAS sessions. Gizlet stores the address, username and optional device identifier in a private profile when supported. No password is stored there.

## 使用说明

完整解压 Windows x64 ZIP 后运行 fnos_manager.exe。先选「离线体验」查看模拟数据。真机请用低权限测试账号，确认地址属于自己的设备。支持可信 HTTPS、设备 ID 和 FN Connect 短链接。安装、升级与启动需要账号具备相应权限。

登录成功才更新本地记录。Windows 密码保存默认关闭，仅在个人电脑上勾选。断开仅关闭本地连接，清除记录需点「清除本机登录信息」。虚拟键盘提供英文和符号，中文请使用系统输入法。网络与磁盘读写保留设备原始数值。

验收时检查双重验证、重启回填、切换设备、断网重连和清除记录。反馈请附版本、操作系统、步骤和脱敏报错。不要提交登录信息、抓包或原始日志。

## 下载和更新

[正式版](https://github.com/U0Axuan/fnOS-Manager/releases/latest) · [开发版及公测包](https://github.com/U0Axuan/fnOS-Manager/releases) · [Gizlet Store](https://gizlet.io/github.com/u0axuan/fnos-manager)

正式版使用 vX.Y.Z 标签，开发版使用 vX.Y.Z-dev.N 标签。开发版在 Releases 中标为 Pre-release。Windows 便携包附 SHA256SUMS.txt。使用 PowerShell 执行 Get-FileHash .\fnOS-Manager-Windows-x64.zip 核对下载文件。更新时退出客户端并解压到新文件夹。

Gizlet 通过启动器选择更新频道。Windows 便携版可从客户端获取目标版本。没有内置静默更新。
在 Windows 顶栏选择「更新频道」，默认为 Stable，切换 Dev 后点击「检查更新」。仅查询公开 GitHub 版本，不传输 NAS 信息。可在客户端直接下载并校验，也可复制下载页链接。

## 0.4 文件下载

登录后点导航栏「文件」，进入个人目录，点击文件，确认本机保存目录。默认使用用户目录下的 Downloads/fnOS，可编辑为其他本地绝对路径。重复名称自动编号，离开文件页后仍继续下载。下载链接仅在内存中使用，限制为同源 HTTPS，不跟随跳转。暂不支持文件夹打包。续传条件见 0.12.0。可在离线体验中保存示例文本。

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

## 0.8.0 文件管理

进入「文件」中的个人目录后，顶栏提供新建、上传和下载队列。点文件名下载，眼睛按钮预览，右侧菜单可以重命名、复制、移动或移入回收站。选中复制或移动后，进入目标目录点「粘贴」，核对来源和目标再确认。根目录只提供浏览入口。

- 所有 NAS 写入操作逐次确认，取消不发送写入请求。上传可浏览本机目录或手填绝对路径，遇到同名文件停止。复制和移动请求保留两者。上传需要支持直接上传的登录会话，网络异常后请刷新目录核实，避免重复提交。
- 「移入回收站」只创建和使用同目录的普通文件夹「fnOS Manager 回收站」，不调用删除或清空接口。进入该文件夹，点对应项目的菜单选择「还原」。该目录占用原有存储空间并继承 NAS 权限，不等同于系统回收站。请勿把已有的工作目录取为该名称。
- 图片支持 JPG、PNG、GIF、WebP，上限 8 MiB、2400 万像素。UTF-8 文本、Markdown 源文、JSON、日志和字幕上限 512 KiB。内容仅在本地解析，不打开网页或远程资源。PDF 请下载后查看。
- 下载与恢复条件见 0.12.0。
- 「离线体验」可演练新建、复制、移动、重命名、回收与还原。离线上传不发送文件，保存示例文件会写入本机。

接口兼容性参考 [FNOSP/fnnas-api](https://github.com/FNOSP/fnnas-api) 和 [fnOS 文件接口整理](https://github.com/iranee/fnos-hermes-agent/blob/main/config/prompts/skills/fnos/reference/file.md)。写入和传输仅以模拟目录和本机回环服务测试，尚待 fnOS 1.2.1202 真机验收。建议先用独立测试目录和无关紧要的小文件。

## 0.9.0 只读监控与诊断

- 首页「趋势」展示 CPU、内存、网络收发和磁盘读写的最新值、峰值和均值。保留本次连接最近 120 轮采样，断开清空。默认每 30 秒刷新，可选 15 秒、60 秒或手动。打开文件、应用等页面时可能暂停采样。
- 网络和磁盘使用各接口的原始数值之和，虚拟网卡可能重复统计。数据不完整时留空，不补零。折线横轴为采样时间，没有后台常驻服务。
- 首页「诊断」汇总已读取项目、系统分区剩余空间及各盘温度。点击「查看健康」手动请求 stor.diskHealth 和 stor.diskSmart，显式指定 wakeup=false。已知休眠盘不发起查询，不启用 SMART、不执行自检。只显示可识别字段，未返回数据不能视为健康。
- 存储使用率达到 90%、磁盘温度达到 55 °C，或自动刷新下 CPU 或内存连续 3 次达到 90% 时给出本地提示。阈值仅作排查参考，请核对设备厂商规格。
- 应用中心「已安装」显示运行状态分布和已发现的可升级数。未匹配到状态的项目只计入总数。版本比较受商店返回结果限制。
- 离线预览中的曲线和诊断均为模拟示例。本次没有新增写入权限。磁盘协议参考 [存储接口记录](https://github.com/iranee/fnos-hermes-agent/blob/4ebbe0b5ffb8093f011f618c1d05491ddbf96124/config/prompts/skills/fnos/reference/stor.md)，待 fnOS 1.2.1202 实机核验。

## 0.10.0 游戏资源和存档

登录后点导航栏「游戏资源」，进入存放自己游戏文件的 NAS 目录。可在当前目录按名称、扩展名对应的平台或容器类别筛选。星标收藏当前目录，书签按钮打开收藏。收藏的目录路径按设备地址和账号分开保存在本机，取消收藏可移除。资源仅下载，不解压、不运行。格式按扩展名推断，共用扩展名可能误判。

- 方向键移动焦点，A 确认，B 返回上级，X 切换游戏和存档。点文件后选择本机目录并确认。页面打开期间分别记住游戏、存档下载和备份来源目录。
- 先退出游戏。在 NAS 个人目录下选择「存档 → 备份存档」，从本机选择单个非空存档（最大 128 MiB），核对文件和目标后确认上传。支持 SAV、SRM、STATE、DSV、MCR、DAT 等，暂不支持整个存档目录。每次生成独立快照，使用普通文件上传，请选择私有目录。
- 选择带日期的备份并点「恢复」，选择本机目录。SHA-256 校验通过才会保存，已有同名文件时另存为编号副本。如果模拟器要求固定文件名，请先保管当前文件，再将恢复副本改为模拟器所需的文件名。未带版本信息的存档仅提供普通下载。
- 请保留 fnsv1 开头的完整备份名。文件名中的摘要用于检测内容损坏，不能验证来源。只恢复自己信任的存档。离线体验不读写真实游戏文件。

## 0.11.0 信任当前设备

1. 登录后在两步验证页输入六位验证码，勾选「信任当前设备」再点「验证」。仅在私人设备上使用。此选项会一并记住地址和用户名，记住密码需单独勾选。
2. 下次保持「记住设备和用户名」开启，使用相同 HTTPS 地址、端口和账号登录。飞牛认可该设备时可免输验证码。有效期由服务端决定。如果再次收到验证请求，请正常验证，需要继续信任时重新勾选。
3. 断开连接后可在登录页选择「清除本机信任标识」，或选择「清除本机登录信息」清除整个登录记录。清除本地记录不会撤销服务器上的设备授权。设备丢失时请在飞牛端处理设备授权和活动会话。

客户端只保留最近一次成功登录的配置。Windows 使用当前用户的 DPAPI 保护配置，Linux 仅在配置文件可限制为当前用户读写时保存标识。请勿分享或复制配置目录。不会保存验证码、验证器密钥或登录会话令牌。兼容性参考 [pyfnos 两步验证接口说明](https://github.com/Timandes/pyfnos/blob/c6f7a27b8767d46ce4d0653d8d0b2d2104105b5e/specs/twofa-login-spec.md)。已通过模拟认证测试，尚待 fnOS 1.2.1202 实机验证。

## 0.12.0 单设备连接和任务中心

- 小屏底栏、宽屏侧栏提供首页、文件、游戏资源、应用、任务和设置。Ctrl + 1 至 6 对应六个入口。L1、R1 在前四页间切换。切换页面会重新载入目录或应用列表。NAS 写入过程中请等待当前操作结束。
- 文件、普通游戏资源下载共用串行队列，返回首页或进入其他页面仍会传输。客户端关闭、断开连接后不在系统后台运行。上传、备份和校验恢复在原页完成。
- 「任务」可暂停、继续、取消或重新下载，显示最近 50 条本次连接消息。监控在首页刷新，离开时暂停。新出现的监控提醒、下载和存档结果会写入消息列表。
- 勾选记住设备和用户名后，同一地址和账号可以恢复队列、收藏、最近访问与上次保存路径。重启客户端后登录，进入「任务」点恢复。仅在有文件大小、强 ETag 和服务器支持 Range 时可跨进程接续。无可用标识时从头下载，服务器拒绝接续或版本变化时请核对后点「从头下载」。未完成文件在目标目录以 .fnos- 开头、.part 结尾。任务记录保存路径、大小和版本标识，不保存下载凭据。请使用私人设备和目录。
- 「设置」可选填同一台 NAS 的另一条可信 HTTPS 地址。优先线路需能通过系统证书校验，且设备公钥与主线路一致。优先地址连接失败时，登录前回到主地址，不重放已提交的操作。Windows 记住密码后可主动开启监控断线时的一次重连。会话失效或需要验证码时按提示登录。
- 「游戏资源 → 存档」中点击目录增量备份按钮，选择本机目录，递归检查支持的存档格式。每次最多 100 个存档、10000 个目录项，单个上限 128 MiB，跳过链接。按相对路径对比最近备份名中的 SHA-256 和文件大小。逐次确认创建子目录与上传；取消时已完成的版本仍保留。没有定时同步或删除。
- Windows 顶栏「更新频道 → 检查更新 → 下载并校验 Windows 更新包」将 ZIP 保存到当前用户 Downloads 目录。校验值来自同一 GitHub Release，验证完整性，不代替数字签名。退出客户端后手动解压至新目录。
