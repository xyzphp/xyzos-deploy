# 备份与升级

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
