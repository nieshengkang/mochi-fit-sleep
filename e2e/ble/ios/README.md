# APP-05 · iOS 心率通知离线回放

这个独立 Swift Package 只回放固定的合成通知。它不导入 CoreBluetooth，不扫描、配对、读取或上传数据，也不接入 Flutter 发布工程。输出中的 `deviceTest` 固定为 `NOT_RUN`。GH 签核、iOS 编译签名和三组物理设备验证仍待完成。

## 运行

在仓库根目录运行，使用 Swift 5.9 或更高版本，无第三方包。

```sh
swift test --package-path e2e/ble/ios
swift test -c release -Xswiftc -warnings-as-errors --package-path e2e/ble/ios
swift run --package-path e2e/ble/ios ios-hrs-replay
```

默认样本与 [Android 验证工程](../android/) 同步。六次合成通知中，四次产生有效读数，一次无接触，一次标志冲突。刻意不给最后一条有效通知回执，期望原生接收 4、模拟桥接确认 3、未确认 1。有效到达间隔依次为 150、750、300 毫秒，P50 为 300 毫秒，P95 和最大间隔均为 750 毫秒。这些数值仅用于验证算法。

在同时提供 Swift、JDK 和 Python 的环境中，可在仓库根目录直接比较两端输出。请使用独立的临时构建目录，避免将生成文件归档。

```python
from json import loads
from subprocess import check_output

ios = check_output(["swift", "run", "--package-path", "e2e/ble/ios", "ios-hrs-replay"])
android = check_output(["python", "-B", "-X", "utf8", "e2e/ble/android/verify.py"])
if loads(ios) != loads(android):
    raise SystemExit("Synthetic replay summaries differ")
```

## 验证边界

- `Measurement` 按小端解析 8/16 位心率、接触标志、可选累计能量和 RR 间隔。保留位、矛盾的接触标志、缺少声明字段和残留字节均判为结构无效。无接触或零读数不进入桥接。能量字段只计出现次数，不计算活动消耗。
- `ReplayProbe` 在单个串行事件流中工作。默认无权限。明确模拟选择、连接、读取、蓝牙授权、中央管理器开启、服务 `0x180D`、特征 `0x2A37` 及通知开启后才可订阅。锁屏或后台需显式提供模拟后台能力。撤权、断连或状态恢复时调用 `stop`，蓝牙异常调用 `centralChanged`。切号与进程重建使用全新实例。旧订阅的通知与未确认回执失效。
- `Receipt` 仅模拟异步回执。重复回执不增加计数，跨阶段回执归属原阶段。实际原生和 Flutter 通道的对照仍待真机验证。
- 使用接收端单调毫秒。每次订阅和阶段切换都开始新段，间隔不跨段。各阶段分开汇总，P50/P95 使用最近秩。首等和最近首等只覆盖有读数的段，从该段开始计算，不代表端到端延迟或完整重连耗时。缺样本的数值不输出。只有显式给出正阈值时才统计严格超过阈值的间隔数，默认不作产品达标判定。

[签核前置条件](../../../planning/progress/2026-12-20/gh/signoff-checklist.md) · [真机验证步骤](../../../planning/progress/2026-12-18/p1-app/wearables.md) · [设备矩阵](../../../planning/progress/2026-12-18/p1-app/device-matrix.csv)

XCTest 另用虚拟时钟重放三轮各 5 分钟前台和 5 分钟锁屏，轮间断连 30 秒。合成结果不能填写设备矩阵。任何真实指标结论均需按型号、地区、固件与手机系统单独验证。
