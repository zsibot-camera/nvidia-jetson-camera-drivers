# 上板验证记录

- 日期：2026-12-30
- 平台：Jetson AGX Orin Devkit（P3737 A05 + P3701-0005）
- 系统：L4T R39.2.2（`nvidia-l4t-core 39.2.2-20261112230500`）/ Ubuntu 24.04.5
- 内核：`6.8.12-1029-tegra`
- 相机：1× MAX96712 + 1× MAX9295D + 2× FH833X ISP（0x20/0x30）+ 2× OG02D10
- 链路：GMSL2 link C（link-port 2，lock bit `0x4`）；4-lane CSI-2 → Orin CSI port A，VC0/VC1
- 同步：MAX96712 内部 FSYNC 30 Hz（25 MHz 晶振，GPIO ID 8），无外部触发

## 1. 启动初始化与 GPIO

冷启动时间：`2026-12-30 15:05:04`（`uptime -s`）。开机后未手工执行
`gpioset`、`modprobe` 或 `i2ctransfer`，双路出流由启动脚本自动完成。

`/boot/extlinux/extlinux.conf`：

```text
DEFAULT og02d10dual
...
LABEL og02d10dual
	MENU LABEL Jetson AGX Orin Camera Dual-OG02D10 (GMSL2)
	LINUX /boot/Image
	FDT /boot/dtb/kernel_tegra234-p3737-0000+p3701-0005-nv.dtb
	INITRD /boot/initrd
	APPEND ...
	OVERLAYS /boot/tegra234-p3737-camera-og02d10-dual-overlay.dtbo
```

旧的 `LABEL max96712`（四目 OG02B10 overlay）、`LABEL isx031`（四目 ISX031
overlay）和 `LABEL primary` 保留作为回退启动项，当前 `DEFAULT` 指向
`og02d10dual`，一个启动周期只启用双目 OG02D10 拓扑。

服务状态：`systemctl is-enabled` = `enabled`，`is-active` = `active`；
`systemctl status` 显示 `Active: active (exited)`，`ExecStart` 退出码 0。

服务日志（`journalctl -u zscamera-og02d10-dual-init.service -b`）：

```text
12月 30 15:05:23 ... zscamera-og02d10-dual-init: MPQ77240FS 0x70 reg 0x01 <= 0x0F (readback: 0x0f)
12月 30 15:05:23 ... zscamera-og02d10-dual-init: MPQ77240FS 0x77 reg 0x01 <= 0x0F (readback: 0x0f)
12月 30 15:05:25 ... zscamera-og02d10-dual-init: nv_max96712 bound to 2-006b
12月 30 15:05:25 ... zscamera-og02d10-dual-init: nv_max9295d bound to 2-0040
12月 30 15:05:28 ... zscamera-og02d10-dual-init: og02d10 sensor 2-0020 bound
12月 30 15:05:28 ... zscamera-og02d10-dual-init: og02d10 sensor 2-0030 bound
12月 30 15:05:28 ... zscamera-og02d10-dual-init: done
12月 30 15:05:28 ... systemd[1]: Finished zscamera-og02d10-dual-init.service ...
```

GPIO（`gpioinfo`）：

```text
line 138: "PAC.00" "pwdn"     output active-high [used]
line 139: "PAC.01" "cam1-rst" output active-high [used]
```

- line 138（CAM1_PWDN）由 overlay 的 `pwdn-gpios` 交给 `nv_max96712` 驱动；
- line 139（CAM1_RST）由 overlay fragment@1 的 `cam1-rst-hog` 在启动早期拉高；
- 两个 MPQ77240FS 开关（0x70、0x77，i2c-2）均回读 `0x0f`；
- 载板 `CAM_AVDD_EN` / `CAM_VDD_SYS_EN` 未被占用，适配器为外部供电；
- 外部供电必须为 **12V**（19V 会触发 MPQ77240FS 输入过压保护约 17V 关断 PoC）。

## 2. 驱动与节点

加载的相机相关模块：

```text
serdes_core
nv_max9295d
nv_max96712
nv_og02d10
```

模块安装路径均为 `/lib/modules/6.8.12-1029-tegra/updates/drivers/media/i2c/`。

两个 V4L2 节点名称与实测映射：

```text
/dev/video0 = vi-output, og02d10 2-0030   (VC1, B)
/dev/video1 = vi-output, og02d10 2-0020   (VC0, A)
```

节点格式由板端 V4L2 采集测试程序读取：

```text
Width/Height      : 1920/1280
Pixel Format      : 'YUYV' (YUYV 4:2:2)
Bytes per Line    : 3840
Size Image        : 4915200
```

单帧大小 4,915,200 字节（1920 × 1280 × 2），30 帧 147,456,000 字节。测试板
未安装 `v4l2-ctl`；`load_modules.sh` / `preflight.sh` 在缺少该工具时会跳过格式
打印并给出 WARN，节点与采集本身不受影响。

## 3. GMSL 链路、串行器与数据通路

单条 GMSL2 链路锁定在 link C / link-port 2（lock bit `0x4`）：

```text
nv_max96712 2-006b: init done (phy_type=dphy, phy_speed=1500)
nv_max96712 2-006b: link 0x4 locked, lock time 0ms
max9295d 2-0040: serializer reachable after 0ms
max9295d 2-0040: max9295_set_pipe_ex pipe1, phy_index1 datatype=0x1e, 2lane, src_vc0 dst_vc1
nv_max96712 2-006b: port2 pipe1, data_type 0x1e, src_vc0, dst_vc1
max9295d 2-0040: max9295_set_pipe_ex pipe0, phy_index0 datatype=0x1e, 2lane, src_vc0 dst_vc0
nv_max96712 2-006b: port2 pipe0, data_type 0x1e, src_vc0, dst_vc0
tegra-camrtc-capture-vi tegra-capture-vi: subdev og02d10 2-0030 bound
tegra-camrtc-capture-vi tegra-capture-vi: subdev og02d10 2-0020 bound
```

- MAX9295D 运行地址 `0x40`；两个 FH833X ISP 地址 `0x20`、`0x30`；
- 两颗 sensor 共用 4-lane CSI-2 port A（`serial_a`），每颗 `lane_num=2`、
  `data_type=0x1e`（YUV422 8-bit），通过 `dst_vc0`/`dst_vc1` 区分；
- overlay 中串行器 `link-port=<2>`；本 Orin J509 适配器模块接在 link C。
  （Thor 台架模组锁定 link B / link-port 1，不可直接复用其 dtbo。）

## 4. FSYNC 同步

同步由解串器内部 FSYNC 产生，日志证据：

```text
nv_max96712 2-006b: frame sync from the internal generator, 25000000 Hz
nv_max96712 2-006b: tx_mode port2, gpio_index2, gpio_id8
nv_max96712 2-006b: deser FSYNC period 33333000 ns (833325 xtal cycles), GPIO ID 8
nv_max96712 2-006b: deser FSYNC trigger on (1 user(s))
nv_max96712 2-006b: deser FSYNC trigger on (2 user(s))
```

- `frame sync from the internal generator` 行在早期启动日志中带有系统时钟同步前
  的旧 RTC 时间戳（`7月 28`），与 12 月 30 日验证为同一次启动；
- 同步路径：MAX96712 内部 25 MHz 晶振 → 30 Hz FSYNC（GPIO ID 8）→ GMSL2
  backchannel → MAX9295D MFP3（`mfp-trigger=3`）→ 两颗 FH833X ISP 共享
  FSIN → 两颗 OG02D10；
- 没有 FSIN 时 ISP 不出流；overlay 使用 `nvidia,fsync-internal`、
  `nvidia,fsync-xtal-hz=<25000000>`、`soc_trig_pin=<2>`；
- 双路并发取流时 trigger 用户计数达到 2，在 15:06:21、15:16:32、15:29:43、
  15:49:52、15:54:50 多次观测到 `deser FSYNC trigger on (2 user(s))`。

## 5. 双路并发取流

两路同时各取 150 帧，全部完成：

| 节点 | 完成帧数 | 每帧字节数 | 帧率 |
|---|---|---|---|
| `/dev/video0`（2-0030，VC1/B） | 150/150 | 4,915,200 | 29.7 fps |
| `/dev/video1`（2-0020，VC0/A） | 150/150 | 4,915,200 | 29.7 fps |

- 稳态实测约 29.7 fps（标称 30 fps）；
- 双路首帧时间戳分别为 `101.274642` 与 `101.274625`，偏差约 17 µs；
- 取流验证期间统计 dmesg：

```sh
grep -cE "corr_err|CHANSEL_FAULT|PIXEL_SHORT_LINE" <dmesg 输出>
# 输出: 0
```

无 VI/CSI 错误、无 CHANSEL fault、无短行错误。

## 6. 图像内容

双路分别抓取原始 YUYV 帧，转换为 1920×1280 RGB PNG 后查看：

| 抓帧 | 节点 | 亮度均值 Y | 亮度标准差 | U 均值 | V 均值 |
|---|---|---|---|---|---|
| cam A（2-0020） | `/dev/video1` | 100.33 | 67.87 | 127.42 | 127.89 |
| cam B（2-0030） | `/dev/video0` | 104.26 | 69.90 | 127.48 | 128.08 |

两路亮度平面平均绝对差为 30.29（整帧字节平均绝对差 16.43），确认：

- 两路均为真实相机图像，不是测试图案或全黑/全灰；
- 两路为不同视角的双目画面，不是同一路数据重复输出；
- 原始抓帧每个 4,915,200 字节，PNG 为 1920×1280 RGB。

## 7. 出流模式与已知现象

### 7.1 上电初期帧率瞬态

取流前 5 帧测试报告约 21 fps（启动初期缓冲/AE 收敛瞬态）；连续采集 150 帧
进入稳态后为 29.7 fps。验收应以 150 帧连续采集为准，不要用 5 帧短采集判断
帧率。

### 7.2 `debugfs` 目录已存在日志

probe 期间内核出现：

```text
debugfs: Directory 'og02d10_a' with parent '/' already present!
```

两个 sensor（`2-0020`、`2-0030`）均正常绑定并出流，该日志为已知无害现象。

### 7.3 测试板缺少 `v4l2-ctl`

验证板未安装 `v4l2-ctl`，格式和取流由板端 V4L2 采集测试程序确认；
交付脚本在缺少 `v4l2-ctl` 时只跳过格式打印并提示 WARN。

### 7.4 外部供电与 MPQ77240FS 复位

- 适配器外部供电必须使用 **12V**；19V 会触发 MPQ77240FS 输入过压保护
  （约 17V）并关闭 PoC 输出；
- 开机服务仅在启动时向 0x70/0x77 写 `0x01=0x0F` 并回读 `0x0f`；
- 验证结束后对外部 12V 电源重新上电，读取 0x70/0x77 寄存器 0x01 回到
  `0x00`，PoC 输出关闭；模组/串行器同时掉电重启，驱动仍保持绑定状态。
  仅重跑初始化脚本只能恢复寄存器回读，无法让 sensor 重新 probe（2026-12-30
  18:00 复验实测两路仍为 0/5 帧），需整机重启恢复；该现象属外部电源循环后的
  预期状态，不涉及 serdes 驱动重载或解绑。恢复复验见第 10 节。

### 7.5 `i2cdetect` / `i2ctransfer` 表现

驱动绑定后 I2C 地址由驱动占用：`i2cdetect` 可能看不到 `0x6b/0x40/0x20/0x30`，
`i2ctransfer` 访问 `0x6b` 返回 `Device or resource busy`。不要据此判定链路
失败，以 dmesg 的 `nv_max96712 2-006b`、`max9295d 2-0040` 和 link lock 为准。

## 8. 发布二进制校验

上板验证使用未剥离的构建产物。发布前对四个 `.ko` 执行：

```sh
aarch64-linux-gnu-strip --strip-debug serdes_core.ko nv_max9295d.ko nv_max96712.ko nv_og02d10.ko
```

主机复核结果：

| 模块 | 原始大小 | 剥离后大小 | 剥离后 SHA256 |
|---|---|---|---|
| `serdes_core.ko` | 30,608 B | 6,616 B | `a43bceee333784f957e371ef622a1d9f7dcc82c6724d8ef01314c16c4981e5ae` |
| `nv_max9295d.ko` | 86,840 B | 24,752 B | `e347c233f132bc5b48092408c465370471ae71f6c23fbd2adcdd844c62afafbc` |
| `nv_max96712.ko` | 106,440 B | 31,104 B | `2baea378459580b7e3290ea81fc169ac73f4dff6cf74f053219ed97ea480831a` |
| `nv_og02d10.ko` | 67,208 B | 22,008 B | `4e5955b9ba4a04def87b9e94d76c7d2f6ca0028a25581cddf93ca2db0f663dd0` |

校验结果：

- 剥离产物与 `aarch64-linux-gnu-objcopy --strip-debug` 的原件**逐字节相同**
  （四个模块均通过 `cmp`）；
- 四个模块均无 `.debug_*` 段（原始构建每个含 8 个 `.debug_*` 段）；
- 四个模块的非调试、非重定位段的段数与逐段 SHA256 与原始构建一致
  （`mismatch []`）；
- 四个模块均无内部构建路径字符串（如构建机用户目录、源码树路径等）；
- `modinfo` 的 vermagic 和依赖关系不变：

```text
vermagic: 6.8.12-1029-tegra SMP preempt mod_unload modversions aarch64
serdes_core:        depends （空）
nv_max9295d:        depends serdes_core
nv_max96712:        depends serdes_core
nv_og02d10:         depends v4l2-async,tegra-camera,serdes_core,videodev,mc,v4l2-fwnode
```

dtbo SHA256：

```text
444ddbd6bba3ccc2d4cf35d11d26a592f9acbd5b329a8498f5e57508a4ec060a  driver/dtb/tegra234-p3737-camera-og02d10-dual-overlay.dtbo
```

启动初始化文件 SHA256：

```text
232a4109d0b2a34ca754a105fb15feb3e628521c77eeae84763b77d71be1bd95  driver/boot/zscamera-og02d10-dual-init.sh
fba4d38760b008514ccc4099b9730198a6db883eda380b75e45d0368ef51ee66  driver/boot/zscamera-og02d10-dual-init.service
8011fcbec134d10d49b478a612696dc2d801b9ad55e9ae5588a091ff44b6040a  driver/boot/zscamera-og02d10-dual.conf
```

## 9. 交付包校验范围

本交付目录在主机完成：

- `sha256sum -c checksums.txt` 全量校验；
- `bash -n` 检查 `preflight.sh`、`driver/install.sh`、`driver/load_modules.sh`、
  `driver/uninstall.sh`，`sh -n` 检查 `driver/boot/zscamera-og02d10-dual-init.sh`；
- 二进制剥离等价性检查（见第 8 节）；
- 包内无源码、内部头文件、测试、构建脚本、调试符号和主机路径。

上板验证使用同一构建产物；交付包在板端只读复检（不修改系统）：

```sh
sha256sum -c checksums.txt
./preflight.sh
sudo ./driver/install.sh --check
sudo ./driver/load_modules.sh
```

只读检查结果：打包文件校验全部通过；`install.sh --check` 通过；`load_modules.sh`
在模块已加载状态下返回 0，并列出 2 个 `og02d10` 节点（`/dev/video0` = `2-0030`，
`/dev/video1` = `2-0020`）；`preflight.sh` 在复检时给出 WARN（测试板缺少可选
`v4l2-ctl`，且节点被复检时仍在运行的采集进程占用），0 项 FAIL、退出码 0
（`--strict` 会因告警而失败，属预期）。这些只读命令不会修改板端配置。

## 10. 2026-12-30 18:00 外部断电恢复复验

验证后的外部 12V 电源循环使 MPQ77240FS `0x70/0x77` 的 `reg 0x01` 回到 `0x00`，
驱动仍保持绑定。停止卡住的采集进程并释放节点后，重新执行
`zscamera-og02d10-dual-init.sh`，`0x70/0x77` 回读恢复 `0x0f`，但两路各 5 帧测试
均为 0/5（poll timeout）。说明外部电源循环后仅重跑初始化脚本不能恢复已绑定
sensor 的 probe/链路状态，需要整机重启。

用户确认后执行 `sudo reboot`（启动时间 `2026-12-30 18:00:17`）。重启后未手工
执行 `gpioset`、`modprobe` 或 `i2ctransfer`：

- `zscamera-og02d10-dual-init.service` 为 enabled/active；18:00:36–18:00:41 日志
  含两次 `MPQ77240FS ... (readback: 0x0f)`、`nv_max96712 bound to 2-006b`、
  `nv_max9295d bound to 2-0040`、`og02d10 sensor 2-0020 bound`、
  `og02d10 sensor 2-0030 bound` 和 `done`；
- `0x70/0x77` 均回读 `0x0f`；节点 `/dev/video0` = `vi-output, og02d10 2-0030`、
  `/dev/video1` = `vi-output, og02d10 2-0020`；`DEFAULT og02d10dual`，
  `LABEL og02d10dual` 仅启用双目 OG02D10 overlay；
- dmesg 含 `link 0x4 locked, lock time 0ms`、
  `port2 pipe0/pipe1 ... dst_vc0/dst_vc1`；
- 交付包板端只读复检：`sha256sum -c checksums.txt` 17 项全部 OK；
  `preflight.sh` 0 FAIL / 1 WARN（仅缺可选 `v4l2-ctl`）；`install.sh --check`
  返回 0；`load_modules.sh` 返回 0；
- 双路并发各 150 帧：两路均 150/150，5061 ms，29.6 fps；首帧时间戳
  `310.915316`（video0）与 `310.915298`（video1），偏差约 18 µs；共 300 个
  帧文件，每个 4,915,200 字节；dmesg
  `corr_err|CHANSEL_FAULT|PIXEL_SHORT_LINE` 计数为 0；FSYNC 日志出现
  `deser FSYNC trigger on (2 user(s))`；
- 第 0 帧图像统计：video0 Y 均值 144.24 / 标准差 62.06，U 均值 87.31 / V 均值
  124.73；video1 Y 均值 113.26 / 标准差 55.34，U 均值 92.27 / V 均值 123.79；
  Y 平面平均绝对差 48.24、整帧字节平均绝对差 27.82，两路图像内容不同且非黑帧。

结论：外部 12V 电源循环后需整机重启恢复；重启后开机服务自动完成供电和驱动
probe，双路出流、FSYNC 同步与双路并发取流均正常。
