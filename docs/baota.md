# 宝塔面板

宝塔面板 10.0 及以上版本可以把 XYZOS 作为「外部应用」导入，需要先在面板中安装 Docker。

## 导入

打开「Docker → 应用商店 → 更多 → 外部应用」，点击「导入应用」，选择一种方式：

- **Git 仓库**：地址填 `https://github.com/xyzphp/xyzos-deploy.git`，分支填 `main`。试用预发布版本时，分支处填版本标签，例如 `v1.0.0-rc.2`。
- **从文件导入**：服务器访问 GitHub 较慢时，从 [Releases](https://github.com/xyzphp/xyzos-deploy/releases) 下载 `xyzos-baota-版本号.tar.gz` 再上传。不要上传 GitHub 自动生成的源码压缩包，面板无法识别它的目录。

## 安装

在外部应用列表中选择 XYZOS，填写以下参数：

| 参数 | 填写方式 |
| --- | --- |
| 安装码 | 必填，至少 8 位，只用字母和数字。首次打开网页时输入一次 |
| 域名 | 公网访问时填写，安装后在面板的网站设置中开启 HTTPS |
| 允许外部访问 | 仅在局域网直接用 IP 和端口访问时勾选 |

公网使用时，先开启 HTTPS，再用域名打开并完成安装。

## 数据与升级

应用目录是 `/www/dk_project/dk_app/xyzos/服务名称`，数据在其中的 `data` 目录。卸载时勾选删除数据会清空整个目录。

外部应用不会在面板中提示升级。先按[备份与升级](backup-upgrade.md)备份，再在应用目录中把 `.env` 的 `VERSION` 改为新版本号，然后运行：

```sh
docker compose pull && docker compose up -d
```
