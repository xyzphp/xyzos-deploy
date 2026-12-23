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

新版本可能升级数据库结构。旧版本不能打开升级后的数据库，退回旧版本时需要同时恢复升级前的备份。
