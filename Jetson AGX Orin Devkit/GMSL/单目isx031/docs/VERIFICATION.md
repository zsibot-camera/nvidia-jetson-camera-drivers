# 上板验证记录

- 日期：2026-12-29
- 平台：Jetson AGX Orin Devkit（P3737 A05 + P3701-0005）
- 系统：L4T R39.2.2（`nvidia-l4t-core 39.2.2-20261112230500`）/ Ubuntu 24.04.5
- 内核：`6.8.12-1029-tegra`
- 相机：1× MAX96712 + 4× MAX96717 + 4× ISX031
- 同步：MAX96712 内部 FSYNC 30 Hz（GPIO ID 8），无外部触发

## 1. 启动初始化与 GPIO

冷启动时间：`2026-12-29 20:06:27`（`uptime -s`）。开机后未手工执行
`gpioset`、`modprobe` 或 `i2ctransfer`，出流由启动脚本自动完成。

`/boot/extlinux/extlinux.conf`：

```text
DEFAULT isx031
...
LABEL isx031
	MENU LABEL Jetson AGX Orin Camera Quad-ISX031 (GMSL2)
	LINUX /boot/Image
	FDT /boot/dtb/kernel_tegra234-p3737-0000+p3701-0005-nv.dtb
	INITRD /boot/initrd
	APPEND ...
	OVERLAYS /boot/tegra234-p3737-camera-isx031-quad-overlay.dtbo
```

旧的 `LABEL max96712`（四目 OG02B10 overlay）保留作为回退启动项，当前
`DEFAULT` 指向 `isx031`，一个启动周期只启用 ISX031 拓扑。

服务状态：`systemctl is-enabled` = `enabled`，`is-active` = `active`；
`systemctl status` 显示 `Active: active (exited)`，`ExecStart` 退出码 0。

服务日志（`journalctl -u zscamera-isx031-init.service -b`）：

```text
12月 29 20:06:45 ... systemd[1]: Starting zscamera-isx031-init.service ...
12月 29 20:06:45 ... zscamera-isx031-init: MPQ77240FS 0x70 reg 0x01 <= 0x0F (readback: 0x0f)
12月 29 20:06:45 ... zscamera-isx031-init: MPQ77240FS 0x77 reg 0x01 <= 0x0F (readback: 0x0f)
12月 29 20:06:46 ... zscamera-isx031-init: nv_max96712 bound to 2-006b
12月 29 20:06:53 ... zscamera-isx031-init: isx031 sensor 2-0011 bound
12月 29 20:06:53 ... zscamera-isx031-init: isx031 sensor 2-0012 bound
12月 29 20:06:53 ... zscamera-isx031-init: isx031 sensor 2-0013 bound
12月 29 20:06:53 ... zscamera-isx031-init: isx031 sensor 2-0014 bound
12月 29 20:06:53 ... zscamera-isx031-init: done
12月 29 20:06:53 ... systemd[1]: Finished zscamera-isx031-init.service ...
```

GPIO（`gpioinfo`）：

```text
line 138: "PAC.00" "pwdn"     output active-high [used]
line 139: "PAC.01" "cam1-rst" output active-high [used]
```

- line 138（CAM1_PWDN）由 overlay 的 `pwdn-gpios` 交给 `nv_max96712` 驱动；
- line 139（CAM1_RST）由 overlay fragment@1 的 `cam1-rst-hog` 在启动早期拉高；
- 两个 MPQ77240FS 开关（0x70、0x77，i2c-2）均回读 `0x0f`。

## 2. 驱动与节点

加载的相机相关模块：

```text
serdes_core
nv_max96712
nv_max96717
nv_isx031_single
```

四个 V4L2 节点名称与实测链路：

```text
/dev/video0 = vi-output, isx031sgl 2-0014   (VC3)
/dev/video1 = vi-output, isx031sgl 2-0013   (VC2)
/dev/video2 = vi-output, isx031sgl 2-0012   (VC1)
/dev/video3 = vi-output, isx031sgl 2-0011   (VC0)
```

短名 `isx031sgl` 用于避免 Tegra VI 的 32 字节 `v4l2_capability.card` 限制。
节点格式由板端 V4L2 采集测试程序读取：

```text
Width/Height      : 1920/1536
Pixel Format      : 'YUYV' (YUYV 4:2:2)
Field             : None
Bytes per Line    : 3840
Size Image        : 5898240
```

单帧大小 5,898,240 字节（1920 × 1536 × 2）。测试板未安装 `v4l2-ctl`；
`load_modules.sh` / `preflight.sh` 在缺少该工具时会跳过格式打印并给出 WARN，
节点与采集本身不受影响。

## 3. GMSL 链路与串行器地址

四条 GMSL link 全部锁定（当前启动 journal）：

```text
nv_max96712 2-006b: link 0x8 locked, lock time 20ms
nv_max96712 2-006b: link 0x4 locked, lock time 0ms
nv_max96712 2-006b: link 0x2 locked, lock time 0ms
nv_max96712 2-006b: link 0x1 locked, lock time 0ms
```

串行器上电初始化地址为 `0x40`，probe 后运行地址为 `0x41..0x44`：

```text
max96717 2-0041
max96717 2-0042
max96717 2-0043
max96717 2-0044
```

sensor 代理地址与 pipe/VC 映射（journal）：

```text
isx031_single 2-0014: isx031_single_probe end, 1920x1536, data_type=0x1e, lane_num=4, pipe=3, csi_port=0, link=3, mfp flash/reset/trigger=3/0/-1
isx031_single 2-0013: isx031_single_probe end, 1920x1536, data_type=0x1e, lane_num=4, pipe=2, csi_port=0, link=2, mfp flash/reset/trigger=3/0/-1
isx031_single 2-0012: isx031_single_probe end, 1920x1536, data_type=0x1e, lane_num=4, pipe=1, csi_port=0, link=1, mfp flash/reset/trigger=3/0/-1
isx031_single 2-0011: isx031_single_probe end, 1920x1536, data_type=0x1e, lane_num=4, pipe=0, csi_port=0, link=0, mfp flash/reset/trigger=3/0/-1
```

串行器 probe 阶段会出现一次按运行地址探测失败：

```text
max96717 2-0044: max96717_read_reg: error: reg=0x0000
```

随后 `max96717_set_pipe` 正常执行并完成配置，属正常地址探测回退，不是链路故障。

## 4. FSYNC 同步

同步由解串器内部 FSYNC 产生，dmesg 证据：

```text
nv_max96712 2-006b: deser FSYNC period 33333000 ns (833325 xtal cycles), GPIO ID 8
nv_max96712 2-006b: deser FSYNC trigger on (1 user(s))
nv_max96712 2-006b: deser FSYNC trigger on (2 user(s))
nv_max96712 2-006b: deser FSYNC trigger on (3 user(s))
nv_max96712 2-006b: deser FSYNC trigger on (4 user(s))
```

- 同步路径：MAX96712 内部 FSYNC 30 Hz（GPIO ID 8）→ GMSL2 backchannel →
  4× MAX96717 MFP8（默认 RX ID 8）→ ISX031；
- 串行器触发引脚保持默认配置，驱动不重写（probe 日志 `trigger=-1`）；
- 模组保持 `SG_MODE=1`（外部脉冲同步）；
- 四路并发取流时 trigger 用户计数达到 4。

## 5. 四路并发取流

四路同时各取 150 帧，全部完成：

| 节点 | 完成帧数 | 每帧字节数 | 帧率 | 实测耗时 |
|---|---|---|---|---|
| `/dev/video0` | 150/150 | 5,898,240 | 29.7 fps | 5.047 s |
| `/dev/video1` | 150/150 | 5,898,240 | 29.7 fps | 5.047 s |
| `/dev/video2` | 150/150 | 5,898,240 | 29.7 fps | 5.047 s |
| `/dev/video3` | 150/150 | 5,898,240 | 29.7 fps | 5.047 s |

- 每帧实测字节数为 5,898,240，四路可并发稳定出流；
- 稳态帧时间戳间隔 33.333 ms，对应 30 fps；
- 四路首帧时间戳相互偏差约 15 µs 以内，与 FSYNC 内部 30 Hz 同步一致；
- 取流期间统计 dmesg：

```sh
sudo dmesg | grep -cE "corr_err|CHANSEL_FAULT|PIXEL_SHORT_LINE"
# 输出: 0
```

无 VI/CSI 错误、无 CHANSEL fault、无短行错误。

## 6. 图像内容

四路各抓取原始 YUYV 帧（跳过上电首帧，取第 8 帧稳定画面），转换为 PNG 后
并排查看：

| 节点 | 亮度均值 Y | 亮度标准差 | 色度均值 U |
|---|---|---|---|
| `/dev/video0` | 103.21 | 59.76 | 128.07 |
| `/dev/video1` | 100.30 | 62.08 | 128.36 |
| `/dev/video2` | 109.20 | 55.72 | 128.14 |
| `/dev/video3` | 118.47 | 57.83 | 128.06 |

四路两两平均绝对差为 35.90–86.42，确认：

- 四路均为真实相机图像，不是测试图案或全黑/全灰；
- 四路画面内容互不相同，确认不是同一路数据重复输出；
- 图像方向与模组装配一致，未做软件翻转。

## 7. 出流模式与已知现象

### 7.1 同步模式

ISX031 在本连接上使用外部脉冲同步（`SG_MODE=1`），由 MAX96712 内部 FSYNC
30 Hz（GPIO ID 8）经 GMSL2 backchannel 和串行器 MFP8 触发，不依赖外部触发
引脚。四路 FSYNC 同源，实测首帧时间戳对齐在约 15 µs 以内。

### 7.2 首帧全灰

冷启动或单路首次 STREAMON 后，第一帧可能为平场（验证中观测到一次，亮度
总和 `sum97 = 4,378,048`）；从后续帧开始正常。验收和图像抓取建议跳过首帧，
取第 2 帧以后。

### 7.3 上电初期帧率瞬态

模组刚上电 AE 收敛阶段，单路或并发取流初期可能瞬时低于 30 fps 或出现
20 fps 间隔；150 帧连续并发测试进入稳态后为 30 fps（帧间隔 33.333 ms），
属上电瞬态而非持续掉帧。

### 7.4 串行器 probe `read_reg ... reg=0x0000`

驱动在串行器 probe 阶段打印一次 `max96717_read_reg: error: reg=0x0000`，
随后 `max96717_set_pipe` 正常执行、link lock 置位。属正常探测回退，不是故障。

### 7.5 `i2cdetect` / `i2ctransfer` 表现

驱动绑定后 I2C 地址由驱动占用：`i2cdetect` 可能看不到 `0x6b/0x41..0x44`，
`i2ctransfer` 访问 `0x6b` 返回 `Device or resource busy`。不要据此判定链路失败，
以 dmesg 为准。

### 7.6 测试板缺少 `v4l2-ctl`

验证板未安装 `v4l2-ctl`，格式和取流由板端 V4L2 采集测试程序确认；
交付脚本在缺少 `v4l2-ctl` 时只跳过格式打印并提示 WARN。

### 7.7 冷启动

本次冷启动（安装新 dtbo、isx031 启动项和开机初始化服务后重启）由 systemd
自动完成电源开关打开、驱动加载、四路 sensor probe 和 FSYNC 配置，未出现
模块加载失败或链路锁定失败。

## 8. 发布二进制校验

上板验证使用未剥离的构建产物。发布前对四个 `.ko` 执行：

```sh
aarch64-linux-gnu-strip --strip-debug serdes_core.ko nv_max96712.ko nv_max96717.ko nv_isx031_single.ko
```

主机复核结果：

| 模块 | 原始大小 | 剥离后大小 | 剥离后 SHA256 |
|---|---|---|---|
| `serdes_core.ko` | 30,608 B | 6,616 B | `a43bceee333784f957e371ef622a1d9f7dcc82c6724d8ef01314c16c4981e5ae` |
| `nv_max96712.ko` | 106,440 B | 31,104 B | `2baea378459580b7e3290ea81fc169ac73f4dff6cf74f053219ed97ea480831a` |
| `nv_max96717.ko` | 80,224 B | 22,704 B | `84e8ce3cc298911de660ec3cefd5b00f93e0c12ec7ef7d3182975e5553618f4a` |
| `nv_isx031_single.ko` | 78,952 B | 28,640 B | `fa6b001245f994d37d89baa04a21dedaf4dd8f4951acca54fc579bde409cb6e5` |

校验结果：

- 剥离产物与 `aarch64-linux-gnu-objcopy --strip-debug` 的原件**逐字节相同**
  （四个模块均通过 `cmp`）；
- `nv_isx031_single.ko` 的 22 个非调试、非重定位段（`.text`、`.rodata`、`.data`、
  `.modinfo`、`__versions` 等）逐段 SHA256 与原始构建一致；8 个 `.rela.*`
  重定位段在剥离后符号索引重编号，但解析后的重定位目标符号序列与原始构建
  完全一致；
- 四个模块均无 `.debug_*` 段；
- 四个模块均无内部构建路径字符串（如构建机用户目录、源码树路径等）；
- `modinfo` 的 vermagic 和依赖关系不变：

```text
vermagic: 6.8.12-1029-tegra SMP preempt mod_unload modversions aarch64
serdes_core:        depends （空）
nv_max96712:        depends serdes_core
nv_max96717:        depends serdes_core
nv_isx031_single:   depends v4l2-async,tegra-camera,serdes_core,videodev,mc,v4l2-fwnode
```

dtbo SHA256：

```text
a50820dc5fe34bcb8c7436496331e47fdf965cb77899f7b5d2ab77335858137e  driver/dtb/tegra234-p3737-camera-isx031-quad-overlay.dtbo
```

## 9. 交付包校验范围

本交付目录在主机完成：

- `sha256sum -c checksums.txt` 全量校验；
- `bash -n` 检查 `preflight.sh`、`driver/install.sh`、`driver/load_modules.sh`、
  `driver/uninstall.sh` 和 `driver/boot/zscamera-isx031-init.sh`；
- 二进制剥离等价性检查（见第 8 节）；
- 包内无源码、内部头文件、测试、构建脚本、调试符号和主机路径。

上板验证使用同一构建产物；交付包在板端只读复检（不修改系统）：

```sh
sha256sum -c checksums.txt
./preflight.sh
sudo ./driver/install.sh --check
```

只读检查结果：打包文件校验全部通过；`install.sh --check` 通过；`preflight.sh`
在测试板缺少可选 `v4l2-ctl` 时给出 1 项 WARN、退出码 0（`--strict` 会因可选工具
告警而失败，属预期）。这些只读命令不会修改板端配置。
