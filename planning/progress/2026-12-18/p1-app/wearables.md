# 手环接入可行性与真机验证单

2026-12-18 · 已查公开资料，未扫描、配对或读取真实设备。型号只代表首轮研究样本，零款获准上线。优先验证小米、华为。Polar Verity Sense 为光学心率臂带，用来检查手机接收链路。

| 型号与证据范围 | 已有依据 | 需要验证 | 活动消耗 |
|---|---|---|---|
| [Xiaomi Smart Band 10 国际版页面](https://www.mi.com/global/product/xiaomi-smart-band-10/) | Heart rate broadcast 段及脚注明确手动开启、蓝牙实时传输与 BLE 接收端兼容条件 | 优先直连。核对国行 SKU、固件、模式、与小米运动健康同时连接时的限制，不能把国际版资料外推到国行 | 未证实第三方可获得本次实时活动千卡 |
| [华为手环 10 中国官网](https://consumer.huawei.com/cn/wearables/band10/) | 实用工具列出心率广播。[运动健康服务](https://developer.huawei.com/consumer/cn/hms/huaweihealth/) 介绍授权数据接口 | 先查广播开启入口、标准服务与通知。平台接口另查开发者准入、具体数据类型、地域、更新延迟和系统差异 | 平台可读数据不保证该型号输出活动消耗，尚待验证 |
| [Polar Verity Sense 官方手册](https://support.polar.com/e_manuals/verity-sense/polar-verity-sense-user-manual-english/training-in-heart-rate-mode.htm) · [双端 SDK](https://github.com/polarofficial/polar-ble-sdk) | 心率模式默认通过 Bluetooth 和 ANT+ 发射，可配置双蓝牙接收 | 只测 Bluetooth。用同部手机、同一接收程序做对照，检查心率模式及可用连接槽位 | 仅作心率通道对照，不能证明目标手环热量能力 |

## 先分清数据来源

- **标准心率**：经用户选择设备并授权后发现 GATT Heart Rate Service `0x180D`，订阅 Heart Rate Measurement `0x2A37` 通知。广播里不一定列出服务，设备名称不能作为匹配或放行依据。收到有效通知才算有读数。若只拿到手机接收时刻，不能声称测得传感器到显示的端到端延迟。
- **能量**：心率包可不含 Energy Expended。即使有，也不能仅凭该累计字段推导本次活动千卡。需证实来源、单位、活动与静息区分、会话起止、暂停、重置及延后补传语义。不用心率估算。实时、结束后汇总与不可用分别留证，来源冲突不相加。
- **健康平台**：[HealthKit](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data) 读取为空不能判定拒绝授权。[Health Connect](https://developer.android.google.cn/health-and-fitness/health-connect/read-data?hl=zh-cn) 读取已写入记录，先确认目标手机服务可用、厂商实际写入和来源。无明确活动映射时不归并。验证前不启用平台读取。
- **后台**：[iOS Core Bluetooth](https://developer.apple.com/library/archive/documentation/NetworkingInternetWeb/Conceptual/CoreBluetooth_concepts/CoreBluetoothBackgroundProcessingForIOSApps/PerformingTasksWhileYourAppIsInTheBackground.html) 评估 bluetooth-central 和状态恢复。[Android BLE 后台](https://developer.android.google.cn/develop/connectivity/bluetooth/ble/background?hl=zh-cn) 评估 connectedDevice 类型前台服务、启动时机及省电限制。后台声明不保证连续采样。
- **协议依据**：[Zephyr UUID 定义](https://github.com/zephyrproject-rtos/zephyr/blob/main/include/zephyr/bluetooth/uuid.h)、[Web Bluetooth 示例](https://github.com/WebBluetoothCG/demos/blob/gh-pages/heart-rate-sensor/heartRateSensor.js)、[特征字段镜像](https://github.com/oesmith/gatt-xml/blob/master/org.bluetooth.characteristic.heart_rate_measurement.xml)。本次 [Bluetooth SIG 正文](https://www.bluetooth.com/specifications/specs/heart-rate-service-1-0/) 返回 HTTP 403，正式适配前复核规范版本。离线样本仅验证字段边界。

## 真机执行顺序

[六组验证单](device-matrix.csv) 每行独立判定。更换手机型号、固件或地区后另建记录。测试须经 GH 授权，在隔离测试环境执行。保留机型、系统版本、固件、App 构建号、地区、模式与匿名统计，禁止提交个人心率序列、蓝牙地址、账号或凭据。

1. **空白与对照**。先测拒绝授权和无设备。确认仍可开始运动、无订阅和上传。授权后在每个手机平台先测 Polar，再换同地区目标手环。对照失败先排查手机权限、可用连接槽、蓝牙开关及程序。对照成功且手环失败，再查手环型号、模式及厂商 App 占用。
2. **连接**。分别测试广播关和开、厂商 App 已连接和未占用。记录能否发现服务、订阅结果、首条有效通知等待、有效包数及无接触状态。不要求解除用户原有绑定。失败保留错误分类，不跳转到未经允许的私有接口。
3. **稳定性**。建议每组重复 3 轮，每轮前台 5 分钟、锁屏 5 分钟、后台切换，加入音频并发。用单调时钟统计连续阶段通知间隔 P50/P95、最长空档、丢失段数。主动断开 30 秒后恢复，记录恢复时间。对无源时间戳的帧不补画断点。暂停不计时，蓝牙断开不清空已确认计时。上述为试验设计，产品实时阈值另批。
4. **热量核验**。同一次运动对照运动中、刚结束及结束后 5/30 分钟的设备报告、官方 App 与授权接口。记录来源和更新时刻，核对活动口径、重复投递、重连、暂停及脱腕。不明字段或仅有全天总量时保持不可用。仅结束后可靠时提议标注“结束后同步”，未批准不发布。
5. **隐私与退出**。撤回读取、撤回保存、切号、蓝牙关闭、进程重建后验证无越权重订阅、无旧账号回包入库、无敏感日志。检查同一次运动经直连与平台到达不会重复计时或授奖。
6. **判定**。按手机、地区、型号、固件、指标分别记录「前台可用 / 后台可用 / 仅延后 / 不可用 / 未验证」。只有达到获批阈值且隐私及回归用例通过才可申请开放对应组合。任一证据缺失保持关闭，缺失读数显示“—”，保留基础计时。
