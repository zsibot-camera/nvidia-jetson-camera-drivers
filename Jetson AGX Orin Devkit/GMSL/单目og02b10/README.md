# Orin 四目 OG02B10 驱动包

Jetson AGX Orin Devkit 上的四目 OG02B10 GMSL2 相机驱动交付包：

- 拓扑：1× MAX96712 解串器 + 4× MAX96717F 串行器 + 4× OG02B10
- 输出：四路 1600×1301 YUYV422，约 30 fps，可同时出流
- 出流模式：四路模组**自由运行**，不订阅 FSYNC，**不保证跨路曝光同步**
- 形式：**二进制驱动包**，不含源码、SDK、ROS2 节点、深度算法或标定文件

彩色流通过标准 V4L2 输出，客户可用 `v4l2-ctl`、GStreamer 或自研程序采集。

> 交付目录按仓库槽位命名为 `单目og02b10`；本包实际验证的是四路 OG02B10 同时出流。

## 1. 包内容

| 路径 | 说明 |
|---|---|
| `driver/ko/serdes_core.ko` | SerDes 公共核心模块，Orin 源码树内重编 |
| `driver/ko/nv_max96712.ko` | MAX96712 解串器驱动，Orin 源码树内重编 |
| `driver/ko/nv_max96717.ko` | MAX96717F 串行器驱动，Orin 源码树内重编 |
| `driver/ko/nv_og02b10_single.ko` | OG02B10 sensor 驱动，Orin 源码树内重编 |
| `driver/dtb/tegra234-p3737-camera-og02b10-quad-overlay.dtbo` | 四目设备树 overlay（含 CAM1_RST gpio-hog） |
| `driver/boot/zscamera-og02b10-init.sh` | 开机初始化脚本：打开 0x70/0x77 电源开关后加载驱动 |
| `driver/boot/zscamera-og02b10-init.service` | 开机初始化 systemd 服务 |
| `driver/boot/zscamera-og02b10.conf` | modprobe 黑名单，避免 sensor 驱动被过早自动加载 |
| `driver/install.sh` | 检查、备份、安装模块/dtbo/开机服务，写入 extlinux 启动项 |
| `driver/load_modules.sh` | 执行开机初始化并确认四个 video 节点 |
| `driver/uninstall.sh` | 用安装备份回滚，或移除本包文件并清理启动项与服务 |
| `preflight.sh` | 只读预检：平台、文件、vermagic、依赖、启动项/服务、运行态 |
| `checksums.txt` | 本包文件 SHA256 |
| `docs/VERSION.md` | 版本、绑定关系、兼容与升级约束 |
| `docs/VERIFICATION.md` | 上板验证记录与证据 |

校验：

```sh
sha256sum -c checksums.txt
```

## 2. 系统要求

| 项目 | 要求 |
|---|---|
| 平台 | Jetson AGX Orin Devkit（P3737 A05 + P3701-0005） |
| JetPack / L4T | L4T R39.2.2（`nvidia-l4t-core 39.2.2-20261112230500`） |
| 内核 | `6.8.12-1029-tegra`（`uname -r` 必须一致） |
| 系统依赖 | `nvidia-l4t-camera`、`nvidia-l4t-core`、`i2c-tools`（`i2ctransfer`） |
| 工具 | `python3`、`systemd`、`depmod`、`modinfo`；建议 `v4l2-ctl` |

本包自带 `serdes_core`、`nv_max96712`、`nv_max96717`、`nv_og02b10_single`
四个模块，四个模块必须同批安装；与系统中其他相机包的旧构建 `.ko` 混用可能
出现符号 CRC 不一致。

`.ko` 与内核版本绑定，dtbo 与 Orin Devkit 的 compatible 绑定。系统或内核升级后
必须用目标版本的 Orin L4T 源码树重新编译，不能直接复用本包。

## 3. 快速开始

### 3.1 预检

```sh
cd 单目og02b10
./preflight.sh
./driver/install.sh --check
```

`preflight.sh` 只读；`install.sh --check` 也只检查平台、文件、依赖和工具，不写系统。

### 3.2 安装

```sh
sudo ./driver/install.sh
```

脚本会：

1. 校验 aarch64、内核 `6.8.12-1029-tegra`、L4T R39.2.2、系统依赖和包文件；
2. 把原模块、dtbo、`extlinux.conf`、开机初始化文件备份到
   `driver/backup/<时间戳>/`，首次安装另存一份 `driver/backup/pre-install/`；
3. 安装 4 个 `.ko` 到
   `/lib/modules/6.8.12-1029-tegra/updates/`（`serdes_core.ko`、`nv_max96712.ko`
   在 `drivers/media/i2c/` 子目录）；
4. 安装 dtbo 到 `/boot/`；
5. 安装开机初始化脚本、systemd 服务和 modprobe 黑名单，并启用
   `zscamera-og02b10-init.service`；
6. 在 `/boot/extlinux/extlinux.conf` 中维护 `LABEL max96712`：确保包含 `FDT`
   和仅本包的 `OVERLAYS`，并设为 `DEFAULT max96712`；
7. 执行 `depmod -a 6.8.12-1029-tegra`。

如果启动项由外部工具管理，可用：

```sh
sudo ./driver/install.sh --no-extlinux
```

然后手工确保默认启动项包含（FDT 以本板实际 DTB 为准）：

```text
DEFAULT max96712

LABEL max96712
      LINUX /boot/Image
      FDT /boot/dtb/kernel_tegra234-p3737-0000+p3701-0005-nv.dtb
      INITRD /boot/initrd
      APPEND ...
      OVERLAYS /boot/tegra234-p3737-camera-og02b10-quad-overlay.dtbo
```

### 3.3 重启并加载

```sh
sudo reboot
sudo ./driver/load_modules.sh
```

重启时 `zscamera-og02b10-init.service` 会先等待 `/dev/i2c-2`，向 MPQ77240FS
（0x70、0x77）写 `0x01=0x0F` 并回读，随后加载 `serdes_core`、`nv_max96717`
和 `nv_og02b10_single`。`load_modules.sh` 会检查并补齐缺失模块，等待最多
20 秒，确认至少有 4 个 `og02b10` 视频节点，并在有 `v4l2-ctl` 时打印格式。

### 3.4 验证四路出流

```sh
for d in /dev/video0 /dev/video1 /dev/video2 /dev/video3; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

并发采集各 30 帧：

```sh
for i in 0 1 2 3; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1600,height=1301,pixelformat=YUYV \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.yuv" &
done
wait
ls -l /tmp/cam*.yuv
```

每帧 1600×1301×2 = 4,163,200 字节；30 帧应为 124,896,000 字节。
四路内容应互不相同。

若板端未安装 `v4l2-ctl`，可先看节点名称与格式是否被驱动接受：

```sh
for f in /sys/class/video4linux/video*/name; do
    echo "$f: $(cat "$f")"
done
```

GStreamer 单路预览/落盘示例：

```sh
gst-launch-1.0 v4l2src device=/dev/video0 num-buffers=30 \
    ! 'video/x-raw,format=YUY2,width=1600,height=1301,framerate=30/1' \
    ! fakesink
```

## 4. 节点映射

本机实测的物理链路映射：

| 链路 | 串行器代理地址 | 串行器运行地址 | VC | 实测 devnode |
|---|---|---|---|---|
| A（link0） | 0x11 | 0x43 | 0 | `/dev/video3` |
| B（link1） | 0x12 | 0x44 | 1 | `/dev/video2` |
| C（link2） | 0x13 | 0x45 | 2 | `/dev/video1` |
| D（link3） | 0x14 | 0x46 | 3 | `/dev/video0` |

节点名形如 `vi-output, og02b10sgl 2-0014`（短名 `og02b10sgl` 受 32 字节
`v4l2_capability.card` 限制）。OG02B10 真实 sensor 地址为 `0x20`，四颗共用；
驱动通过串行器地址翻译使用 `0x11..0x14` 代理。串行器上电地址为 `0x42`，
probe 后重映射到 `0x43..0x46`。

`/dev/videoN` 编号由 Linux 分配，**不等于**设备树里的 A/B/C/D 顺序。换载板、
换接插件或改 overlay 后，以 dmesg 的 `VI capture setup ... vc=N` 或
`og02b10_single 2-001x: ... probe end` 为准，不要按节点编号假定相机字母。

## 5. 开机初始化与供电时序

Orin 本板拓扑需要在上电后、sensor probe 前完成以下动作：

```text
zscamera-og02b10-init.service（开机 oneshot）
  ├─ 等待 /dev/i2c-2
  ├─ MPQ77240FS 0x70、0x77 写 0x01 = 0x0F（回读 0x0f；电源开关上电默认 0x00）
  ├─ modprobe serdes_core、nv_max96717
  ├─ 等待 2-006b 上的 nv_max96712 绑定（其 probe 拉高 CAM1_PWDN）
  └─ modprobe nv_og02b10_single
```

- `nv_max96712` 由设备树节点经 udev 自动加载；`zscamera-og02b10.conf`
  将 `nv_og02b10_single`、`nv_og02d10_single` 加入黑名单，防止 sensor 在
  电源开关打开前被自动 probe。
- overlay 中的 `cam1-rst-hog` 在启动早期将 CAM1_RST（PAC.01，line 139）
  拉高；CAM1_PWDN（PAC.00，line 138）由 `nv_max96712` 的 `pwdn-gpios` 驱动。
- 服务日志可用 `journalctl -u zscamera-og02b10-init.service -b` 查看，
  预期出现两次 `MPQ77240FS ... (readback: 0x0f)`、`nv_max96712 bound to 2-006b`
  和 `done`。

## 6. 上板验证摘要（2026-12-29）

验证板：Jetson AGX Orin Devkit（P3737 + P3701-0005），L4T R39.2.2，
内核 `6.8.12-1029-tegra`。

| 项目 | 实测结果 |
|---|---|
| 启动初始化 | 冷启动自动执行 service；0x70/0x77 回读 `0x0f`；`nv_max96712 bound to 2-006b`；服务 `active (exited)` 且 `enabled` |
| GPIO | `gpioinfo` line 138 (`PAC.00`, `pwdn`) 与 line 139 (`PAC.01`, `cam1-rst`) 均为 `output active-high [used]` |
| 节点 | `/dev/video0..3` = `vi-output, og02b10sgl 2-0014/0013/0012/0011`（VC3/VC2/VC1/VC0） |
| 格式 | 四路均 1600×1301 YUYV，Bytes per Line 3200，Size Image 4,163,200 B |
| GMSL link | 四路全部锁定：`link 0x1/0x2/0x4/0x8 locked, lock time 0ms` |
| 串行器 | 上电 0x42，运行 0x43..0x46 |
| 四路并发 | 每路 150 帧全部完成，29.8–30.0 fps；每帧 `bytesused=len=4,163,200`，flags `0x2001` |
| 错误计数 | 取流期间 dmesg 中 `corr_err` / `CHANSEL_FAULT` / `PIXEL_SHORT_LINE` 计数为 0 |
| 图像 | 四路首帧转 PNG 后确认画面真实且互不相同 |

完整证据见 [docs/VERIFICATION.md](docs/VERIFICATION.md)。

## 7. 回滚

```sh
sudo ./driver/uninstall.sh
sudo reboot
```

优先用 `driver/backup/pre-install/`（首次安装前快照）恢复原模块、dtbo、
`extlinux.conf` 和开机初始化文件；没有该快照时用最近一次
`driver/backup/<时间戳>/`；都没有时删除本包安装的文件、停用开机服务，并从
`OVERLAYS` 行移除 OG02B10。

回滚脚本不会 `rmmod`/重载 `nv_max96712`、`nv_max9295d`，也不会操作 sysfs
unbind/rebind。

## 8. 故障排查

| 现象 | 处理 |
|---|---|
| `insmod`/`modprobe` 报 `Invalid module format` | 内核不是 `6.8.12-1029-tegra`，或系统已升级；用对应源码树重编 |
| 重启后没有 `/dev/video0..3` | 检查 `DEFAULT max96712` 与 `LABEL max96712` 的 `FDT`/`OVERLAYS`；`systemctl status zscamera-og02b10-init.service`；`dmesg \| grep -Ei 'og02b10\|max96717\|max96712\|nvcsi'` |
| 开机服务日志报 `MPQ77240FS ... did not accept` | 检查 `/dev/i2c-2`、`i2ctransfer` 是否可用、0x70/0x77 供电开关和模组供电；不要绕过初始化直接反复加载 |
| 只有部分节点 | 用 dmesg 的 link lock 位（0x1/0x2/0x4/0x8）确认四条 GMSL 链路；检查模组/线束；不要重载 serdes 驱动 |
| 节点在但取流超时 | 检查是否有其他进程占用（`fuser /dev/videoN`）；看 dmesg 的 CSI/VI 错误 |
| `max96717_read_reg ... reg=0x0000` | 正常回退：先按运行地址探测失败，随后 `set_address` 重映射到 0x43..0x46 |
| `i2cdetect` 看不到 0x6b/0x43..0x46 | 驱动绑定后属正常；`i2ctransfer` 访问 0x6b 报 `Device or resource busy` 也正常，以 dmesg 为准 |
| 板端没有 `v4l2-ctl` | 可选安装 `v4l2-utils`；`load_modules.sh` 会跳过格式打印并提示 WARN，节点和取流仍可用其他 V4L2 程序验证 |
| 画面方向与安装朝向不符 | 画面方向由模组装配决定；需要旋转时在应用端处理或调整装配，不要改驱动/overlay 的翻转字段 |
| 四路同时取流时帧率不足 | 确认使用 `--stream-mmap` 且没有其他进程占用；四路 1600×1301@30 总带宽约 4.0 Gbps |

**禁止** `rmmod`/重载 `nv_max96712`、`nv_max9295d`，禁止 sysfs unbind/rebind；
相机停帧时重启采集服务或整机。

## 9. 已知风险与禁令

- **不要把本包的 OG02B10 overlay 与 OG02D10/ISX031/MAX96712 相机 overlay
  同时启用。** 它们都使用 MAX96712 `0x6b` 和同一路 CAM I2C，会互相覆盖。
  一个启动周期只保留一种相机拓扑。
- **不要把 Thor 的 `.ko`/dtbo 拿到 Orin 复用，反之亦然。** 本包四个 `.ko`
  均在 Orin L4T `6.8.12-1029-tegra` 源码树内重编。
- 本包四个模块必须同批安装。与仓库中其他相机包的旧构建混用可能出现
  `disagrees about version of symbol serdes_*`；切换拓扑前先执行 uninstall 并重启。
- 本包不含深度、标定、ROS2 或 SDK；不要套用 OG02D10 的标定/深度配置。
- 模组实际 sensor 地址、link 顺序或载板变化时，需要按实际硬件修改设备树并重编
  dtbo，不要直接改已发布的二进制。
- 发布用 `.ko` 已剥离 `.debug_*` 段和内部构建路径；代码/数据/只读数据/模块信息段与
  上板验证版本逐字节一致。

## 10. 验证状态

2026-12-29 在 Jetson AGX Orin Devkit（P3737 + P3701-0005）、L4T R39.2.2、
内核 `6.8.12-1029-tegra` 上完成：

- 冷启动自动执行 `zscamera-og02b10-init.service`，0x70/0x77 回读 `0x0f`，
  CAM1_RST/CAM1_PWDN GPIO 均处于使用状态；
- 四路 `/dev/video0..3` 均为 1600×1301 YUYV，每帧 4,163,200 字节；
- 四条 GMSL link 全部锁定（`0x1/0x2/0x4/0x8`，lock time 0 ms）；
- 四路并发各 150 帧全部完成（150/150），29.8–30.0 fps，取流期间无 VI/CSI 错误；
- 四路画面真实且互不相同。

版本与升级约束见 [docs/VERSION.md](docs/VERSION.md)。
