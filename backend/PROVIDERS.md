# APP-09 · 微信、Apple 与邮件通道

## 准入与配置

本仓库仍只允许隔离环境。全部通道默认关闭，配置凭据本身不会开通通道。只有在另获授权并使用隔离应用、隔离邮箱时才注入测试配置。禁止把真实密钥、授权码、身份令牌、邮件正文或完整请求地址写入仓库和证据。

| 能力 | 原有开关 | 新增的可选环境变量 |
|---|---|---|
| 微信小程序确认 | `MOCHI_AUTH_WECHAT_ENABLED` | `MOCHI_WECHAT_APP_ID`、`MOCHI_WECHAT_APP_SECRET` |
| iOS Apple 登录 | `MOCHI_AUTH_APPLE_ENABLED` | `MOCHI_APPLE_CLIENT_ID`，对应原生 App 的受众标识 |
| 绑定邮箱和找回密码 | `MOCHI_AUTH_PASSWORD_ENABLED` 与 `MOCHI_EMAIL_DELIVERY_ENABLED` | `MOCHI_SMTP_HOST`、`MOCHI_SMTP_PORT`（默认 465）、`MOCHI_SMTP_USERNAME`、`MOCHI_SMTP_PASSWORD`、`MOCHI_SMTP_SENDER` |

应用工厂在开关启用但必要配置缺失时继续拒绝请求。测试显式注入的实现仍受开关控制。无新增 API、Schema、事件或生产开关。Python 运行依赖新增 `PyJWT[crypto]`，锁定版本见 [uv.lock](uv.lock)。

## 实现与边界

- [外部适配器](app/providers.py)只请求固定的 HTTPS 主机，不跟随重定向。微信仅处理小程序 `jscode2session` 换码，不回传或保存 `session_key`。账号按小程序 openid 区分，不按 unionid、昵称或邮件合号。真实小程序授权、回跳和换码仍待平台联调。
- 两个首次登录请求同时为同一通道、同一身份创建账号时，唯一约束确定归属。发生冲突的事务整体回滚，返回可重试的 `503 SERVICE_UNAVAILABLE`，不暴露身份或数据库错误。客户端重新发起有效登录后复用已建账号。[并发回归](tests/test_auth_consent_app09.py)使用独立 MySQL 连接和 Apple 校验替身，核对重试后仅保留一个账号及一条身份映射。
- Apple 使用官方 `appleid.apple.com/auth/keys` 的 RS256 签名公钥。按 kid、签名、签发者、单一受众、签发及过期时间、sub 和 nonce 验证。与 [iOS 发起逻辑](../frontend/ios/Runner/AppDelegate.swift) 一致，原始 nonce 由 Flutter 传给服务端，Apple 声明应为对应 SHA-256 小写十六进制值。密钥最多缓存 300 秒，刷新尝试间隔至少 30 秒。过期且刷新失败时拒绝登录。当前契约未设置服务端 Apple 一次性挑战，不能承诺已实现跨实例的身份令牌重放防护。正式启用前需要复核。
- SMTP 仅支持隐式 TLS，校验证书和主机名，认证后投递。邮件正文给出一次性令牌及北京时间有效期，供 App 复制粘贴。投递成功表示 SMTP 服务受理，实际收件、退信和垃圾邮件拦截仍需外部验证。
- [账号服务](app/auth_service.py)先刷新事务，再同步发信。绑定发信失败回滚令牌和幂等记录，返回可重试的 503。原请求号在成功后重放不会再次投递。密码找回统一返回 202，投递失败回滚并保留原有效令牌。换绑成功后旧邮箱重置令牌失效。发信前按授权、账号、凭据顺序重新核对归属，注销后不能重新创建该邮箱的找回令牌。
- 限制包括 SMTP 往返期间占用事务和连接，套接字超时为每次操作 5 秒。已知邮箱的发信耗时可能与未知邮箱不同。若邮件服务器已受理而本地事务未提交，收件人可能收到无效令牌。当前没有持久化发件队列，不提供投递恰好一次保证。启用真实服务前需评审限流、防时差枚举、持久异步投递及数据保留，涉及新表或契约应先走 CCR。

## 本地复验

在 `backend/` 运行，使用独立临时 MySQL 8.4 或仓库既有 CI 的隔离库，勿指向真实业务库。

```powershell
uv sync --frozen
uv run --frozen pytest tests/test_providers.py tests/test_auth_consent_app09.py -v
```

[适配器测试](tests/test_providers.py)覆盖固定微信换码请求和异常响应、Apple 本地生成的签名令牌与轮转公钥、回环 TLS SMTP 服务、缺配置时关闭、投递失败后的事务回滚与重试、邮箱换绑及注销并发。微信传输和 Apple 公钥响应由本地替身提供，测试不访问平台。微信、Apple、真实邮件服务和双端真机仍待验收。

回滚时先关闭对应开关，重启隔离服务并核实通道返回 503，再回退适配器及依赖提交，无需回退数据库迁移。
