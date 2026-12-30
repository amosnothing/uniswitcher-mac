<p align="center"><img src="site/assets/uniswitch.png" width="100" alt="UniSwitch"></p>

<h1 align="center">UniSwitch for Mac</h1>

<p align="center"><strong>Switch Codex accounts, check usage, and manage API profiles from the Mac menu bar.</strong><br>
Free and open source · macOS 14+ · Apple Silicon</p>

<p align="center">
  <a href="https://github.com/amosnothing/uniswitcher-mac/releases/download/v1.1.0/Codex-Account-Switcher-macos-arm64.zip"><strong>Download for Mac ↓</strong></a> ·
  <a href="https://github.com/amosnothing/uniswitcher-mac/releases/latest">Release notes</a> ·
  <a href="README.zh-CN.md">简体中文</a>
</p>

<p align="center">
  <img src="site/assets/accounts.png" width="32%" alt="Codex accounts with five-hour and weekly usage and a selected API profile">
  <img src="site/assets/clients.png" width="32%" alt="Search and pin Codex, Claude Code, DeepSeek Harness and WorkBuddy">
  <img src="site/assets/claude.png" width="32%" alt="Switching between personal and work API profiles in Claude Code">
</p>

## Quick start

1. Quit any previous version, unzip the download, and open **UniSwitch.app**.
2. Click the menu bar icon, choose a client, and open **Manage Accounts** to save a login or add an API profile.
3. Save your work, then click **Switch**. Codex Desktop may restart.

This build is not notarized by Apple. If macOS blocks it, verify the download source before choosing **System Settings → Privacy & Security → Open Anyway**.

## Supported clients

| Client | What you can do |
| --- | --- |
| **Codex** | Switch ChatGPT accounts or API profiles. Check remaining five-hour and weekly usage and reset times. |
| **Claude Code** | Save a login or switch API profiles. Start a new session after switching. |
| **DeepSeek Harness** | Change the default desktop model. |
| **WorkBuddy** | Switch custom models. Existing chats may need you to select the model again. |

Bring your own accounts or API keys. Credentials stay on your Mac between sessions. Sign-in and usage checks contact the relevant services. Use only trusted API endpoints.

[Developer guide](docs/README.md) · [Storage and routing](docs/system-design.md) · [MIT license](LICENSE)

Based on [codex-account-switcher](https://github.com/liuzhao1225/codex-account-switcher) by Zhao Liu (刘朝).
