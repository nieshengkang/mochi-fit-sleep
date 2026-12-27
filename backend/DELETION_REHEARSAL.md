# 隔离库注销演练与日志复核

## 准入与范围

`app/deletion_worker.py` 只接受已受理的注销单号，从数据库解析账号。没有新增 HTTP 路由、定时任务或线上开关。默认调用会拒绝执行。测试须显式传入 `enable_isolated_rehearsal=True`，配置为 test 或 ci、独立分项数据库配置、`mochi_test_isolated` 和 `draft-v0.1-isolated`。执行时复核会话实际绑定的地址、端口、库、用户及服务器当前库。

**Q02 仍阻断真实用户数据处理。** 演练仅使用自动创建的合成账号。法务确认前不推断保留例外、完成时限、备份消除周期、外部身份撤销与审计要求。禁止将测试入口接入正式环境或以此证明已满足合规要求。

## 执行与失败恢复

1. 原 API 受理后置账号为 deleting 并撤销会话，注销单为 pending。工作器依次锁定授权、账号及其注销单，拒绝所有权、状态、单据数量或政策版本异常的请求。独立提交 processing，便于诊断中断。
2. 再次按相同顺序锁定并复核，在一个事务里清理该账号的运动、助眠、晨记（含已删除记录）、穿戴、奖励、授权、凭据、会话、单次令牌、幂等响应和外部身份。微信挑战仅匹配已消费账号或本人精确 OpenID 的未消费确认，不用 UnionID 关联他人。
3. 演练保留 accounts 的 deleted 墓碑及注销单，写入同一完成时间并清空查询令牌摘要和有效期。按 [D6](../planning/ccr/CCR-20261220-APP-09-auth-login-contract.md) 完成后原查询令牌失效。客户端不能把 401 解释为已完成。
4. 失败时清理事务回滚。InnoDB 锁超时和死锁按既有上限用新事务重试，其他数据库错误只返回固定诊断。保留原单号复跑可恢复 processing，已完成的单据返回 False。禁止人工将状态改成 completed 代替清理，也不要通过重开账号恢复数据。

## 复验

在 backend 目录执行下列命令。使用本机临时 MySQL 8.4 或专用 CI 服务，禁止将测试管理连接指向共享环境。测试包含建库与迁移回退。

```powershell
uv run --frozen python -B -X utf8 -m pytest tests/test_deletion_worker.py tests/test_privacy_logging.py -v
uv run --frozen pytest tests/test_auth_consent_app09.py tests/test_activity_wardrobe_app11.py -k "rechecks_credential or during_account_lock_wait or restores_pool_isolation" -v
```

- 注销测试通过 FastAPI 注册两个账号并提交注销，核对同名记录及共享 UnionID 的账号隔离。使用 SQLAlchemy 事件模拟写入中断和锁错误，验证真实 MySQL 事务回滚、重试预算与双连接并发恢复。锁错误为故障注入。
- [登录和授权测试](tests/test_auth_consent_app09.py)用第二个连接在读取与加锁之间提交改密、注销清理、登出或相同请求。慢哈希校验后按授权、账号、凭据的顺序加锁，若凭据已失效，丢弃这次校验结果，不签发会话或回写旧密码。
- [运动写入测试](tests/test_activity_wardrobe_app11.py)确认会话在等待期间被撤销时，无运动记录或奖励写入。以会话查找开始的授权写事务单独使用 READ COMMITTED，按账号授权行串行化，重新读取会话及幂等结果，避免首次查询的快照遮蔽新提交。测试复用同一连接，核对回滚后恢复原隔离级别。未变更全局隔离设置。
- 日志检查覆盖应用子日志、异常堆栈、Uvicorn 访问日志、记录路径、查询串、邮箱、身份及通道凭据。访问日志保留 HTTP 方法和状态，遮盖客户端地址。数据库引擎隐藏绑定参数。脱敏只作纵深防护，代码仍应避免记录原始请求体、凭据、第三方响应和敏感标识。
- 未修改数据库结构、业务契约或事件。移除测试入口不会回写已处理的隔离数据。数据恢复仅可使用新的合成测试集。
