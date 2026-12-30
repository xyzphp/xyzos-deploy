# XYZOS 部署

<img src="assets/icons/xyzos-256.png" alt="XYZOS" width="96">

XYZOS 是给前线部署工程师（FDE）的全栈交付工作台。接上客户的数据，做成表单、报表和接口，和 AI 智能体一起写代码，再部署到客户的服务器上运维。团队和多个智能体共用一张好看的桌面，从需求到上线都在这里做完。

本仓库提供安装脚本、安装模板、面板安装包和[桌面客户端](#桌面客户端试用版)，不包含 XYZOS 源码。

<!-- before-first-release -->
> [!IMPORTANT]
> **服务器版目前是预发布版 `1.0.0-rc.3`，适合试用，不建议用于正式环境。** 下文的一键安装命令、升级命令和 `main` 分支的模板，要等首个正式版本发布后才能使用。现在请这样安装：
>
> **Linux**
>
> ```sh
> curl -fsSL https://github.com/xyzphp/xyzos-deploy/releases/download/v1.0.0-rc.3/install.sh -o install.sh
> sudo bash install.sh
> ```
>
> **Docker Compose**：克隆时指定版本，其余步骤与[下文](#使用-docker-compose-安装)相同。
>
> ```sh
> git clone --branch v1.0.0-rc.3 https://github.com/xyzphp/xyzos-deploy.git
> ```
>
> **Windows、宝塔和 1Panel**：在 [1.0.0-rc.3](https://github.com/xyzphp/xyzos-deploy/releases/tag/v1.0.0-rc.3) 下载对应的安装包，桌面客户端也在同一页。
>
> The server is available as the preview `1.0.0-rc.3`, for trials only. Use the commands above: the ones below work once the first stable version is released.

<!-- /before-first-release -->

## 支持的平台

| 平台 | 安装包 | 状态 |
| --- | --- | --- |
| Linux 一键安装 | [install.sh](linux/install.sh) | 可选 Docker 或直接安装，每个版本发布前都经过安装检查 |
| Windows | [windows](windows) | 不需要 Docker，每个版本发布前都经过安装检查 |
| Windows、macOS 桌面客户端 | [Releases](https://github.com/xyzphp/xyzos-deploy/releases) | 试用版，可以在本机使用，也可以连接服务器 |
| Docker Compose | [compose.yml](compose.yml) | 每个版本发布前都经过安装检查 |
| 宝塔面板 | [外部应用](docs/baota.md) | 可以导入，未在面板上实测，未提交官方商店 |
| 1Panel | [packages/1panel](packages/1panel) | 预发布版已在面板上试装，未提交官方商店 |
| 飞牛 fnOS | [packages/fnos](packages/fnos) | 草案，未提交应用中心 |

Linux 支持 amd64 与 arm64，Windows 支持 64 位的 Windows 10、11 和 Windows Server 2019 以上版本。各版本的更新内容见 [Releases](https://github.com/xyzphp/xyzos-deploy/releases)。

## Linux 一键安装

```sh
curl -fsSL https://github.com/xyzphp/xyzos-deploy/releases/latest/download/install.sh -o install.sh
sudo bash install.sh
```

脚本会询问安装方式、端口和访问范围。服务器没有 Docker 时，可以直接安装为系统服务，也可以确认后由脚本安装 Docker。直接安装需要 systemd。

安装后用 `xyzosctl` 管理：

| 命令 | 作用 |
| --- | --- |
| `sudo xyzosctl status` | 查看运行状态和版本 |
| `sudo xyzosctl logs` | 查看日志 |
| `sudo xyzosctl login-entry` | 显示登录入口 |
| `sudo xyzosctl reset-password` | 重置管理员密码 |
| `sudo xyzosctl update` | 升级，之前先[备份](docs/backup-upgrade.md) |
| `sudo xyzosctl uninstall` | 卸载程序，保留数据 |

服务器连接 GitHub 较慢时，在其他电脑下载 [Releases](https://github.com/xyzphp/xyzos-deploy/releases) 中的 `install.sh` 和对应架构的程序包，上传后运行：

```sh
sudo bash install.sh --mode native --package xyzos-版本号-linux-amd64.tar.gz
```

`bash install.sh --help` 列出全部选项。

## Windows 安装

1. 在 [Releases](https://github.com/xyzphp/xyzos-deploy/releases) 下载 `xyzos-版本号-windows-amd64.zip` 并解压。
2. 双击 `install.cmd`，选择谁可以使用和访问端口。
3. 在打开的网页中创建管理员账号。

XYZOS 会作为 Windows 服务在开机后自动运行。只想试用时，直接双击 `xyzos.exe`。程序暂时没有代码签名，Windows 可能提示「未知发布者」。

## 桌面客户端（试用版）

用独立窗口打开 XYZOS，可以直接在自己的电脑上运行，也可以连接已经部署好的服务器。客户端和服务器使用同一个版本号，安装包放在 [Releases](https://github.com/xyzphp/xyzos-deploy/releases) 的同一页，按系统下载：

| 系统 | 文件 |
| --- | --- |
| 64 位 Windows 10、11 | `XYZOS-版本号-windows-x64-setup.exe` |
| macOS（Apple 芯片） | `XYZOS-版本号-macos-arm64.dmg` |
| macOS（Intel） | `XYZOS-版本号-macos-x64.dmg` |

- 首次打开时选择「本地用」或「联机用」。联机用时填写管理员提供的完整登录地址。
- 安装包还没有代码签名。Windows 提示「已保护你的电脑」时，点「更多信息 → 仍要运行」。macOS 第一次打开时，到「系统设置 → 隐私与安全性」点「仍要打开」。
- 有新版本时客户端会提醒，Windows 可以一键更新。[`client/update.json`](client/update.json) 是它读取的版本信息，`client/latest.json` 只供 0.3.0 更新到新版使用。

## 不使用 Docker 的区别

直接安装的版本默认不能在本机运行 Docker 应用、容器管理和云端智能体，其他功能相同。云端智能体可以运行在另一台有 Docker 的服务器上，在「系统设置 → AI → 沙箱设置」中添加。

Linux 上可以运行 `sudo xyzosctl docker on` 使用本机 Docker，这相当于给 XYZOS 服务器的 root 权限。

## 使用 Docker Compose 安装

需要 Docker Engine 与 Compose 插件。`main` 分支始终对应最新的正式版本。

```sh
git clone https://github.com/xyzphp/xyzos-deploy.git
cd xyzos-deploy
cp .env.example .env
# 按需编辑 .env
docker compose up -d
```

启动后马上打开访问地址，创建管理员账号，并保存页面显示的登录入口。先完成的人会成为管理员。安装页只接受内网和反向代理的访问，拒绝从公网直接连接。

默认以 root 用户运行，但去掉了全部能力，根文件系统只读。此时不要提前创建 `data` 目录，让 Docker 自动创建。要用普通用户运行时，先创建目录并设置所有者，再填写 `XYZOS_USER`：

```sh
mkdir data && sudo chown 10001:10001 data
```

## 选择访问方式

| 场景 | 设置 |
| --- | --- |
| 公网或云服务器 | 绑定域名并开启 HTTPS，由反向代理转发到 `127.0.0.1:12781`，见[反向代理](docs/reverse-proxy.md) |
| 仅局域网 | `XYZOS_BIND` 填服务器的内网 IP，用 `http://内网IP:12781` 打开。密码会明文经过局域网 |

XYZOS 不接受 `http://公网IP:端口` 这种访问方式，避免密码在公网明文传输。

## 忘记密码或登录入口

用 `install.sh` 安装时运行 `sudo xyzosctl reset-password` 和 `sudo xyzosctl login-entry`。使用 Compose 时：

```sh
docker compose exec xyzos /xyzos-migrate reset-password
docker compose exec xyzos /xyzos-migrate login-entry
```

第一条显示一个新的随机密码，有多个管理员时用 `-user 账号名` 指定。第二条显示登录入口。

## 数据与升级

账号、文件、设置和会话密钥都在 `data` 目录。升级前先备份，见[备份与升级](docs/backup-upgrade.md)。

安装模板默认不挂载 `docker.sock`。需要由 XYZOS 管理容器或运行本机沙箱时须另行配置，挂载后 XYZOS 等同于拥有宿主机的 root 权限。

## 反馈

使用问题和安装包问题请提交 [Issue](https://github.com/xyzphp/xyzos-deploy/issues)。安全问题请按[安全策略](SECURITY.md)私下报告。

## 许可

本仓库的模板、脚本和文档采用 [MIT 许可证](LICENSE)。XYZOS 程序和镜像、名称与标识不在 MIT 许可范围内，使用条款见[用户协议](https://xyzphp.com/website/legal/terms.html)，数据处理方式见[隐私说明](https://xyzphp.com/website/legal/privacy.html)。

---

**English**

XYZOS is a full-stack delivery workbench for forward deployed engineers (FDEs). Connect customer data, turn it into forms, reports and APIs, write code with AI agents, then deploy and run it on the customer’s server. Your team and its agents share one beautiful desktop from the first request to launch.

Install it with Docker, or directly as a service on Linux and Windows. A trial of the desktop client for Windows and macOS is in the [releases](https://github.com/xyzphp/xyzos-deploy/releases). This repository holds the installers, deployment templates and panel packages, not the XYZOS source code. The templates and documentation are MIT licensed. The XYZOS program, image, name and logo are not covered by that license. See the [terms of use](https://xyzphp.com/website/legal/terms.html) and the [privacy notice](https://xyzphp.com/website/legal/privacy.html).
