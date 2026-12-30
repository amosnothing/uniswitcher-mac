<p align="center"><img src="site/assets/uniswitch.png" width="100" alt="UniSwitch"></p>

<h1 align="center">UniSwitch for Mac</h1>

<p align="center"><strong>在 Mac 菜单栏切换 Codex 账号、查看剩余额度、管理 API 配置。</strong><br>
免费开源 · macOS 14 及以上 · Apple Silicon</p>

<p align="center">
  <a href="https://github.com/amosnothing/uniswitcher-mac/releases/download/v1.1.0/Codex-Account-Switcher-macos-arm64.zip"><strong>下载 Mac 版 ↓</strong></a> ·
  <a href="https://github.com/amosnothing/uniswitcher-mac/releases/latest">更新说明</a> ·
  <a href="README.md">English</a>
</p>

<p align="center">
  <img src="site/assets/accounts-zh.png" width="32%" alt="Codex 多账号列表、剩余额度、重置时间和当前 API 配置">
  <img src="site/assets/clients-zh.png" width="32%" alt="搜索和固定常用客户端">
  <img src="site/assets/claude-zh.png" width="32%" alt="在 Claude Code 中切换个人和工作 API 配置">
</p>

## 快速上手

1. 退出旧版，解压下载的 ZIP，打开 **UniSwitch.app**。
2. 点击菜单栏图标，选择客户端，在「管理账号」中保存登录信息或添加 API 配置。
3. 保存手头的工作，再点「切换」。Codex 桌面端可能会重启。

当前版本未经 Apple 公证。若 macOS 拦截，请先确认下载来源，再到「系统设置 → 隐私与安全性」选择「仍要打开」。

## 支持的客户端

| 客户端 | 功能 |
| --- | --- |
| **Codex** | 切换 ChatGPT 账号或 API 配置，查看 5 小时和每周剩余额度及重置时间 |
| **Claude Code** | 保存登录信息或切换 API 配置，切换后新建会话 |
| **DeepSeek Harness** | 切换桌面端默认模型 |
| **WorkBuddy** | 切换自定义模型，已有会话可能需要重新选择 |

请自备账号或 API 密钥。凭据保存在本机，登录和额度查询会访问相关服务。请只使用可信的 API 地址。

[开发指南](docs/README.md) · [数据存储与请求转发](docs/system-design.md) · [MIT 许可证](LICENSE)

基于刘朝（Zhao Liu）的 [codex-account-switcher](https://github.com/liuzhao1225/codex-account-switcher) 开发。
