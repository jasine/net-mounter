# NetMounter Launch & Promotion Kit

## Core links

- Website: https://mounter.context-tech.com
- Direct DMG: https://github.com/jasine/net-mounter/releases/latest/download/NetMounter.dmg
- Releases: https://github.com/jasine/net-mounter/releases/latest
- GitHub: https://github.com/jasine/net-mounter
- Homebrew: `brew tap jasine/tap && brew install --cask netmounter`

## One-line positioning

**English:** NetMounter is a free macOS menu bar app that auto-mounts SMB, NFS, AFP and WebDAV network drives based on your network, VPN routing, and sleep/wake state.

**中文:** NetMounter 是一款免费的 macOS 菜单栏工具，能根据网络环境、VPN 路由和睡眠唤醒状态，自动挂载 SMB、NFS、AFP 和 WebDAV 网络共享。

## Audience

- Mac users with a NAS at home
- People who need to access team file shares on office networks
- Developers/sysadmins using VPN, Tailscale, SMB/NFS/WebDAV
- Anyone tired of manually remounting drives after network changes or sleep

## High-intent keywords

- macOS auto mount network drive
- macOS mount SMB automatically
- macOS NFS mount permission
- WebDAV mount macOS
- VPN mount network drive macOS
- mount NAS after sleep macOS
- menu bar network drive mounter

## Reddit post — r/macapps

**Title:** NetMounter — free macOS menu bar app for auto-mounting SMB/NFS/AFP/WebDAV shares

I kept reconnecting to the same NAS and team shares after changing networks or waking my Mac, so I built a small native macOS menu bar tool around that workflow.

It can auto-mount by Wi-Fi/network, detect VPN routing, reconnect after sleep/wake, heal stale mounts, discover servers via Bonjour/mDNS, and keep credentials in macOS Keychain. It supports SMB, AFP, NFS, and WebDAV.

Website: https://mounter.context-tech.com  
GitHub: https://github.com/jasine/net-mounter  
Download: https://github.com/jasine/net-mounter/releases/latest/download/NetMounter.dmg  
Homebrew: `brew tap jasine/tap && brew install --cask netmounter`

Happy to answer setup questions, especially NAS/VPN/network-mount related ones.

## Hacker News — Show HN

**Title:** Show HN: NetMounter – auto-mount SMB/NFS/AFP/WebDAV on macOS

Hi! I built NetMounter, a native macOS menu bar app for automatically mounting network shares when they are actually reachable.

It handles network-based rules, VPN routing awareness, sleep/wake recovery, Bonjour discovery, Keychain credentials, and server configuration sharing via `netmounter://` links.

It is free and open source:  
https://github.com/jasine/net-mounter

More details: https://mounter.context-tech.com

Feedback welcome, especially around NFS permission edge cases and multi-network workflows.

## Chinese post — V2EX / 少数派评论

**标题:** 做了个免费的 macOS 菜单栏工具：按网络环境自动挂载 NAS / 团队共享盘

最近把 NetMounter 更新到了 v1.4.4。它主要解决 macOS 上反复连接 SMB/NFS/AFP/WebDAV 共享的问题：  
- 根据当前 Wi-Fi/有线网络自动挂载  
- VPN 路由变化时自动挂载/断开  
- 睡眠唤醒后自动恢复连接  
- 支持 Bonjour/mDNS 发现、子网扫描、Keychain 存密码  
- 支持 `netmounter://` 链接分享配置

安装：  
```bash
brew tap jasine/tap && brew install --cask netmounter
```

官网：https://mounter.context-tech.com  
GitHub：https://github.com/jasine/net-mounter

## X / Twitter thread

**Post 1:**  
macOS has great network file sharing support, but the “connect again every time” experience is painful.

So I built NetMounter — a free menu bar app that auto-mounts SMB, NFS, AFP and WebDAV shares based on your network, VPN route, and sleep/wake state.

https://mounter.context-tech.com

**Post 2:**  
It can discover servers on your LAN, keep credentials in macOS Keychain, reconnect after sleep, recover stale mounts, and share server configs via `netmounter://` links.

Free & open source: https://github.com/jasine/net-mounter

## Launch checklist

1. Post on Reddit, V2EX, 少数派, X/LinkedIn using the copy above.
2. Submit to Product Hunt / AlternativeTo / MacUpdate when ready.
3. Add the website to Google Search Console and Bing Webmaster Tools.
4. Submit the sitemap: https://mounter.context-tech.com/sitemap.xml
5. Add the GitHub social preview image (`docs/assets/social-card.png`).
6. Answer relevant Stack Overflow / Super User questions about macOS mounts.
7. Ask early users for GitHub stars only after they have actually used the app.

## Channel notes

- **Reddit:** focus on r/macapps and r/MacOS. Lead with the workflow, not the tool name.
- **HN:** frame as a Show HN post; be available to answer technical questions.
- **V2EX / 少数派:** emphasize NAS, 团队共享盘, VPN, 自动挂载, macOS 14+.
- **SEO:** target “auto mount”, “network drive”, “macOS”, and each protocol name.
- **Homebrew:** the tap is already live; make sure releases stay notarized and stable.
