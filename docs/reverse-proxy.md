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
- 首次安装也要用域名和 HTTPS 打开，安装时使用的地址会自动加入访问地址。
- 模板已设置 `TRUSTED_PROXIES=gateway`：宿主机上的代理经容器网络的网关访问 XYZOS，登录限速和日志使用 `X-Forwarded-For` 中的用户地址。代理必须自己写入这个请求头，不能原样转发用户发来的值。
- 只经代理提供服务时，端口保持只发布到 `127.0.0.1`。代理在另一台服务器时，把 `gateway` 换成代理的 IP。
