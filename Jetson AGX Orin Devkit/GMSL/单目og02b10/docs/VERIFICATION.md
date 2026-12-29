# 上板验证记录

- 日期：2026-12-29
- 平台：Jetson AGX Orin Devkit（P3737 A05 + P3701-0005）
- 系统：L4T R39.2.2（`nvidia-l4t-core 39.2.2-20261112230500`）/ Ubuntu 24.04.5
- 内核：`6.8.12-1029-tegra`
- 相机：1× MAX96712 + 4× MAX96717F + 4× OG02B10
- 同步：四路自由运行，不订阅 FSYNC，不宣称跨路曝光同步

## 1. 启动初始化与 GPIO

冷启动时间：`2026-12-29 18:45:11`（`uptime -s`）。开机后未手工执行
`gpioset`、`modprobe` 或 `i2ctransfer`，出流由启动脚本自动完成。

`/boot/extlinux/extlinux.conf`：

```text
DEFAULT max96712
...
LABEL max96712
      MENU LABEL Jetson AGX Orin Camera MAX96712 (GMSL2)
      LINUX /boot/Image
      FDT /boot/dtb/kernel_tegra234-p3737-0000+p3701-0005-nv.dtb
      INITRD /boot/initrd
      APPEND ...
      OVERLAYS /boot/tegra234-p3737-camera-og02b10-quad-overlay.dtbo
```

服务状态：`systemctl is-enabled` = `enabled`，`is-active` = `active`；
`systemctl status` 显示 `Active: active (exited)`，`ExecStart` 退出码 0。

服务日志（`journalctl -u zscamera-og02b10-init.service -b`）：

```text
12月 29 18:45:28 ... systemd[1]: Starting zscamera-og02b10-init.service ...
12月 29 18:45:28 ... zscamera-og02b10-init: MPQ77240FS 0x70 reg 0x01 <= 0x0F (readback: 0x0f)
12月 29 18:45:28 ... zscamera-og02b10-init: MPQ77240FS 0x77 reg 0x01 <= 0x0F (readback: 0x0f)
12月 29 18:45:29 ... zscamera-og02b10-init: nv_max96712 bound to 2-006b
12月 29 18:45:33 ... zscamera-og02b10-init: done
12月 29 18:45:33 ... systemd[1]: Finished zscamera-og02b10-init.service ...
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
nv_og02b10_single
```

四个 V4L2 节点名称与实测链路：

```text
/dev/video0 = vi-output, og02b10sgl 2-0014   (VC3)
/dev/video1 = vi-output, og02b10sgl 2-0013   (VC2)
/dev/video2 = vi-output, og02b10sgl 2-0012   (VC1)
/dev/video3 = vi-output, og02b10sgl 2-0011   (VC0)
```

短名 `og02b10sgl` 用于避免 Tegra VI 的 32 字节 `v4l2_capability.card` 限制。
节点格式由板端 V4L2 采集测试程序读取：

```text
Width/Height      : 1600/1301
Pixel Format      : 'YUYV' (YUYV 4:2:2)
Field             : None
Bytes per Line    : 3200
Size Image        : 4163200
```

单帧大小 4,163,200 字节（1600 × 1301 × 2）。高度是 1301，不是 1300。
测试板未安装 `v4l2-ctl`；`load_modules.sh` / `preflight.sh` 在缺少该工具时
会跳过格式打印并给出 WARN，节点与采集本身不受影响。

## 3. GMSL 链路与串行器地址

四条 GMSL link 全部锁定（当前启动 journal）：

```text
nv_max96712 2-006b: init done (phy_type=dphy, phy_speed=2500)
nv_max96712 2-006b: link 0x8 locked, lock time 0ms
nv_max96712 2-006b: link 0x4 locked, lock time 0ms
nv_max96712 2-006b: link 0x2 locked, lock time 0ms
nv_max96712 2-006b: link 0x1 locked, lock time 0ms
```

串行器上电地址为 `0x42`，probe 后重映射到 `0x43..0x46`：

```text
max96717 2-0043
max96717 2-0044
max96717 2-0045
max96717 2-0046
```

sensor 代理地址与 pipe/VC 映射（journal）：

```text
og02b10_single 2-0014: og02b10_single_probe end, 1600x1301, data_type=0x1e, lane_num=2, pipe=3, csi_port=0, link=3, stream_id=0
og02b10_single 2-0013: og02b10_single_probe end, 1600x1301, data_type=0x1e, lane_num=2, pipe=2, csi_port=0, link=2, stream_id=0
og02b10_single 2-0012: og02b10_single_probe end, 1600x1301, data_type=0x1e, lane_num=2, pipe=1, csi_port=0, link=1, stream_id=0
og02b10_single 2-0011: og02b10_single_probe end, 1600x1301, data_type=0x1e, lane_num=2, pipe=0, csi_port=0, link=0, stream_id=0
```

串行器 probe 阶段会出现一次按运行地址探测失败：

```text
max96717 2-0046: max96717_read_reg: error: reg=0x0000
```

随后 `set_address` 成功并完成 remap，属正常地址回退，不是链路故障。

## 4. 四路并发取流

四路同时各取 150 帧，全部完成：

| 节点 | 完成帧数 | 每帧字节数 | 帧率 | flags |
|---|---|---|---|---|
| `/dev/video0` | 150/150 | 4,163,200 | 29.8–30.0 fps | `0x2001` |
| `/dev/video1` | 150/150 | 4,163,200 | 29.8–30.0 fps | `0x2001` |
| `/dev/video2` | 150/150 | 4,163,200 | 29.8–30.0 fps | `0x2001` |
| `/dev/video3` | 150/150 | 4,163,200 | 29.8–30.0 fps | `0x2001` |

每帧实测 `bytesused == length == 4,163,200`，四路可并发稳定出流。
取流期间统计 dmesg：

```sh
sudo dmesg | grep -cE "corr_err|CHANSEL_FAULT|PIXEL_SHORT_LINE"
# 输出: 0
```

无 VI/CSI 错误、无 CHANSEL fault、无短行错误。

## 5. 图像内容

四路各抓取首帧原始 YUYV，转换为 PNG 后并排查看：

- 四路均为真实相机图像，不是测试图案或全黑/全灰；
- 四路画面内容互不相同，确认不是同一路数据重复输出；
- 图像方向与模组装配一致，未做软件翻转。

## 6. 出流模式说明

- OG02B10 模组在本连接上为自由运行，驱动只管理 GMSL 链路、地址翻译、
  寄存器初始化表合流和 V4L2 输出，不订阅 FSYNC 触发。
- 四路各自约 30 fps，**不保证跨路曝光同步**；需要硬件同步时使用带同步触发
  的模组/方案，不要在本包上宣称同步指标。

## 7. 已知现象

### 7.1 串行器 probe `read_reg ... reg=0x0000`

驱动先按运行地址探测串行器失败，随后通过 `set_address` 从 `0x42` 重映射到
`0x43..0x46`。只要 remap 成功且 link lock 置位，就不是故障。

### 7.2 `i2cdetect` / `i2ctransfer` 表现

驱动绑定后 I2C 地址由驱动占用：`i2cdetect` 可能看不到 `0x6b/0x43..0x46`，
`i2ctransfer` 访问 `0x6b` 返回 `Device or resource busy`。不要据此判定链路失败，
以 dmesg 为准。

### 7.3 `debugfs` 目录重复提示

probe 日志中可能出现：

```text
debugfs: Directory 'og02b10_single_a' with parent '/' already present!
```

不影响四个 sensor 节点绑定和取流。

### 7.4 测试板缺少 `v4l2-ctl`

验证板未安装 `v4l2-ctl`，格式和取流由板端 V4L2 采集测试程序确认；
交付脚本在缺少 `v4l2-ctl` 时只跳过格式打印并提示 WARN。

### 7.5 冷启动

本次冷启动（安装 dtbo 并接入开机初始化服务后重启）由 systemd 自动完成
电源开关打开、驱动加载和四路 probe，未出现首流超时或模块加载失败。

## 8. 发布二进制校验

上板验证使用未剥离的构建产物。发布前对四个 `.ko` 执行：

```sh
aarch64-linux-gnu-strip --strip-debug serdes_core.ko nv_max96712.ko nv_max96717.ko nv_og02b10_single.ko
```

主机复核结果：

| 模块 | 原始大小 | 剥离后大小 | 剥离后 SHA256 |
|---|---|---|---|
| `serdes_core.ko` | 30,608 B | 6,616 B | `a43bceee333784f957e371ef622a1d9f7dcc82c6724d8ef01314c16c4981e5ae` |
| `nv_max96712.ko` | 106,440 B | 31,104 B | `2baea378459580b7e3290ea81fc169ac73f4dff6cf74f053219ed97ea480831a` |
| `nv_max96717.ko` | 80,224 B | 22,704 B | `84e8ce3cc298911de660ec3cefd5b00f93e0c12ec7ef7d3182975e5553618f4a` |
| `nv_og02b10_single.ko` | 68,256 B | 22,912 B | `96100d2a1bc937d3878861e59e521c5d33d9cbabec32993892a906c9390fd874` |

校验结果：

- 剥离产物与 `aarch64-linux-gnu-objcopy --strip-debug` 的原件**逐字节相同**
  （四个模块均通过 `cmp`）；
- 所有非调试段（`.text`、`.rodata`、`.data`、`.modinfo`、`__versions` 等）
  逐段 SHA256 与原始构建一致：四个模块分别比对 25 / 32 / 35 / 32 个段，
  无差异；
- 无 `.debug_*` 段；
- 无内部构建路径字符串（如构建机用户目录、源码树路径等）；
- `modinfo` 的 vermagic 和依赖关系不变：

```text
vermagic: 6.8.12-1029-tegra SMP preempt mod_unload modversions aarch64
serdes_core:        depends （空）
nv_max96712:        depends serdes_core
nv_max96717:        depends serdes_core
nv_og02b10_single:  depends v4l2-async,tegra-camera,serdes_core,videodev,mc,v4l2-fwnode
```

dtbo SHA256：

```text
8d1a4c0812f20041e88974726cefe72b5fddb5f8c5bb3a4d44e420552b5f9c2b  driver/dtb/tegra234-p3737-camera-og02b10-quad-overlay.dtbo
```

## 9. 交付包校验范围

本交付目录在主机完成：

- `sha256sum -c checksums.txt` 全量校验；
- `bash -n` 检查 `preflight.sh`、`driver/install.sh`、`driver/load_modules.sh`、
  `driver/uninstall.sh` 和 `driver/boot/zscamera-og02b10-init.sh`；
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
