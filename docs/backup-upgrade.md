# 备份与升级

下面的命令用于 Docker Compose。其他安装方式：

| 安装方式 | 备份前停止 | 要备份的内容 | 升级 |
| --- | --- | --- | --- |
| Linux `install.sh` | `sudo xyzosctl stop` | `/opt/xyzos` 整个目录 | `sudo xyzosctl update` |
| Windows 服务 | 在「服务」中停止 XYZOS | `C:\ProgramData\XYZOS` 和 `C:\Program Files\XYZOS\xyzos.env` | 解压新版本，双击 `install.cmd` |

## 备份

停止服务后备份整个 `data` 目录。数据库、文件和会话密钥必须一起保存，缺少会话密钥时，已保存的凭据无法解密。

```sh
docker compose stop
tar -czf "xyzos-$(date +%Y%m%d).tar.gz" data .env
docker compose start
```

备份包含账号数据和密钥，请限制访问权限，并另存到其他设备。

系统内的「系统设置 → 运维 → 数据库管理」也可以开启每天自动备份。保存在 S3 的文件需要另外备份。

## 升级

1. 查看[更新日志](../CHANGELOG.md)并完成备份。
2. 修改 `.env` 中的 `XYZOS_VERSION`。
3. 运行 `docker compose pull && docker compose up -d`。

新版本可能升级数据库结构。使用默认的 SQLite 时，程序会先把数据库复制到 `data/backups/releases/`，保留最近 3 份；复制失败时不升级，旧版本仍可使用。它不含文件和会话密钥，不能代替上面的备份。

## 退回旧版本

旧版本不能打开升级后的数据库，需要同时恢复升级前的副本。升级后写入的数据会丢失。

```sh
docker compose stop
ls data/backups/releases
docker compose run --rm --entrypoint /xyzos-migrate xyzos release-restore -snapshot 副本文件名
```

再把 `.env` 中的 `XYZOS_VERSION` 改回旧版本，运行 `docker compose up -d`。被替换的数据库保留为 `data/accounts.sqlite.failed-时间`，确认不需要后手动删除。

直接安装的版本保留了上一个程序 `xyzos.previous`。停止服务后恢复数据库副本，再用它替换当前程序：

```sh
sudo xyzosctl stop
sudo ls /opt/xyzos/data/backups/releases
sudo runuser -u xyzos -- /opt/xyzos/xyzos release-restore -snapshot 副本文件名
sudo mv /opt/xyzos/xyzos.previous /opt/xyzos/xyzos
sudo xyzosctl start
```
