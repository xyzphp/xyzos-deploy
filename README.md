# XYZOS 部署

<img src="assets/icons/xyzos-256.png" alt="XYZOS" width="96">

XYZOS 是部署在自己服务器上的 AI 协作桌面。界面好看，团队和智能体在同一个桌面上聊天、排任务、交付成果，它也是前线部署工程师（FDE）的现场工作台。

本仓库提供安装模板和面板安装包，不包含 XYZOS 源码。

<!-- before-first-release -->
> [!IMPORTANT]
> **首个公开版本还在准备中。** 模板引用的镜像尚未发布，目前不能安装，参数在发布前可能调整。发布后会在 [Releases](https://github.com/xyzphp/xyzos-deploy/releases) 公布。
>
> The first public image has not been released yet, so the templates cannot be installed today.

<!-- /before-first-release -->

## 支持的平台

| 平台 | 安装包 | 状态 |
| --- | --- | --- |
| Docker Compose | [compose.yml](compose.yml) | 每个版本发布前都经过安装检查 |
| 宝塔面板 | [外部应用](docs/baota.md) | 可以导入，未在面板上实测，未提交官方商店 |
| 1Panel | [packages/1panel](packages/1panel) | 草案，未提交 |
| 飞牛 fnOS | [packages/fnos](packages/fnos) | 草案，未提交 |

镜像支持 `linux/amd64` 与 `linux/arm64`。各版本的更新内容见 [Releases](https://github.com/xyzphp/xyzos-deploy/releases)。

## 使用 Docker Compose 安装

需要 Docker Engine 与 Compose 插件。`main` 分支始终对应最新的正式版本。

```sh
git clone https://github.com/xyzphp/xyzos-deploy.git
cd xyzos-deploy
cp .env.example .env
# 编辑 .env，填写 SETUP_CODE
docker compose up -d
```

然后打开访问地址，输入安装码，创建管理员账号，并保存页面显示的登录入口。没有填写 `SETUP_CODE` 时，安装页只在容器内部可用。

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

本仓库的模板、脚本和文档采用 [MIT 许可证](LICENSE)。XYZOS 程序和镜像、名称与标识不在 MIT 许可范围内，使用条款随首个公开版本发布。

---

**English** · XYZOS is a beautiful AI desktop that runs on your own server. Teammates and agents chat, plan and deliver in one place, and forward deployed engineers (FDEs) use it as their on-site workbench. This repository holds the deployment templates and panel packages, not the XYZOS source code. The templates and documentation are MIT licensed. The XYZOS program, image, name and logo are not covered by that license.
