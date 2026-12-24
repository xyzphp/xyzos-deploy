# 面板安装包

三个安装包使用同一个镜像和同一组参数，数据都保存在容器的 `/var/lib/xyzos`。

| 目录 | 用途 | 提交前还需要 |
| --- | --- | --- |
| [1panel](1panel) | 1Panel 本地应用包 | 在 1Panel 上实测安装、升级和卸载 |
| [baota](baota) | 宝塔官方应用仓库格式 | 按官方仓库顺序填写 `appid`，在宝塔上实测 |
| [apphub](../apphub) | 宝塔「外部应用」，用法见[宝塔面板](../docs/baota.md) | 在宝塔上实测导入和安装 |
| [fnos](fnos) | 飞牛 fnOS 打包工程 | 在真机上确认容器用户、数据目录权限和卸载时的数据处理，再签名打包 |

`apphub/` 由 `baota/` 生成，不要直接修改。改完 `baota/` 后运行 `scripts/release.py sync`，两边不一致时检查会失败。

1Panel 安装包里不要放 `data` 目录：1Panel 会保留它的归属，容器没有特权，无法写入不属于 root 的目录。由 Docker 在启动时创建即可。

飞牛安装包用 `fnpack build` 打包，本机调试加 `--nosign`。它只接受纯数字的版本号，所以预发布版写成 `0.0.1` 这样的号，低于所有正式版，之后可以直接升级；镜像仍使用原来的版本号。

修改参数时三个安装包需要同步。飞牛签名用的私钥、CSR 和证书不能放进仓库。

## 发布新版本

版本号由脚本统一修改，不要手动逐个改。

1. 在 [CHANGELOG.md](../CHANGELOG.md) 的「未发布」中写好这个版本的变化，它会成为 Release 说明。
2. 等 `ghcr.io/xyzphp/xyzos-deploy:<版本号>` 和 `<版本号>-native` 发布并能公开拉取。后者只存放免 Docker 的程序。
3. 在 Actions 中运行 **Release**，填写同一个版本号。它核对镜像，修改所有模板的版本号，用 `compose.yml` 实际安装一遍，在 Linux 和 Windows 上各直接安装、升级并卸载一遍，然后打标签并生成 Release。
4. 把同版本的桌面客户端加进这个 Release，再推送 `client/update.json`，已安装的客户端才会提醒更新。
5. 向宝塔和 1Panel 仓库提交更新。飞牛安装包在本机签名后，在开发者中心提交。

`1.0.0-rc.1` 这样的预发布版本只有标签和 Release，不修改 `main`。只适用于新镜像的模板改动，要和对应版本一起合并，否则 `main` 上的模板会和已发布的镜像不匹配。

首个正式版本发布前，README 开头写着当前预发布版的版本号和安装命令。发布新的预发布版后手动更新这里，发布正式版时由脚本删除。

本地可以先检查：

```sh
scripts/release.py check       # 所有模板的版本号一致，apphub/ 与 baota/ 一致
scripts/check-templates.sh     # Compose 能读取每个模板
scripts/check-install.sh       # 实际安装 .env.example 中的版本
scripts/pack.py --installer DIR  # 生成 Release 中的单文件 install.sh
```
