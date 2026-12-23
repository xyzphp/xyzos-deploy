# 反向代理

公网访问必须使用 HTTPS。代理到 `http://127.0.0.1:12781`，并转发以下请求头。

```nginx
location / {
    proxy_pass http://127.0.0.1:12781;
    proxy_http_version 1.1;
    proxy_set_header Host $http_host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    # 聊天和实时更新使用 WebSocket。
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection $http_connection;
    # 上传大文件时按需调大。
    client_max_body_size 1g;
}
```

- `proxy_read_timeout` 保持默认的 60 秒或更长。
- 更换域名前，先在 XYZOS 的「账号设置 → 登录入口 → 访问地址」中添加新域名。
- 首个公开版本发布前，会补充面板反向代理下获取真实用户 IP 的设置。
