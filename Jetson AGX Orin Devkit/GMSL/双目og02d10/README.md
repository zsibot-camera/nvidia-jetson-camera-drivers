# Orin 双目 OG02D10 驱动包

Jetson AGX Orin Devkit 上的双目 OG02D10 GMSL2 相机驱动交付包：

- 拓扑：1× MAX96712 解串器（`0x6b`）+ 1× MAX9295D 串行器（`0x40`）+
  2× FH833X ISP（`0x20`/`0x30`）+ 2× OG02D10，单条 GMSL2 链路承载双目
- 输出：两路 1920×1280 YUYV422，约 30 fps，可同时出流
- 同步：MAX96712 内部 FSYNC 30 Hz（25 MHz 晶振产生，GPIO ID 8），经
  GMSL2 backchannel 到 MAX9295D，再送到两颗 ISP 共享的 MFP3 FSIN；
  **不需要外部触发引脚**
- 供电/复位：适配器外部供电，**必须使用 12V**（19V 会触发 MPQ77240FS
  输入过压保护约 17V，关闭 PoC 输出）；开机服务向 i2c-2 的 MPQ77240FS
  `0x70/0x77` 写 `0x01=0x0F`；CAM1_PWDN line 138、CAM1_RST gpio-hog line 139；
  不操作载板相机电源使能 GPIO
- 形式：**二进制驱动包**，不含源码、SDK、ROS2 节点、深度算法或标定文件

彩色流通过标准 V4L2 输出，客户可用 `v4l2-ctl`、GStreamer 或自研程序采集。

## 1. 包内容

| 路径 | 说明 |
|---|---|
| `driver/ko/serdes_core.ko` | SerDes 公共核心模块，Orin 源码树内重编 |
| `driver/ko/nv_max9295d.ko` | MAX9295D 串行器驱动，Orin 源码树内重编 |
| `driver/ko/nv_max96712.ko` | MAX96712 解串器驱动，Orin 源码树内重编 |
| `driver/ko/nv_og02d10.ko` | OG02D10 sensor 驱动，Orin 源码树内重编 |
| `driver/dtb/tegra234-p3737-camera-og02d10-dual-overlay.dtbo` | 双目设备树 overlay（含 CAM1_RST gpio-hog） |
| `driver/boot/zscamera-og02d10-dual-init.sh` | 开机初始化脚本：打开 0x70/0x77 电源开关后加载驱动 |
| `driver/boot/zscamera-og02d10-dual-init.service` | 开机初始化 systemd 服务 |
| `driver/boot/zscamera-og02d10-dual.conf` | modprobe 黑名单，避免 sensor 驱动被过早自动加载 |
| `driver/install.sh` | 检查、备份、安装模块/dtbo/开机服务，写入 extlinux 启动项 |
| `driver/load_modules.sh` | 执行开机初始化并确认两个 video 节点 |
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
| 外部供电 | **12V**；适配器外部供电，不通过载板相机电源 GPIO 供电 |

本包自带 `serdes_core`、`nv_max9295d`、`nv_max96712`、`nv_og02d10`
四个模块，四个模块必须同批安装；与系统中其他相机包的旧构建 `.ko` 混用可能
出现符号 CRC 不一致。

`.ko` 与内核版本绑定，dtbo 与 Orin Devkit 的 compatible 绑定。系统或内核升级后
必须用目标版本的 Orin L4T 源码树重新编译，不能直接复用本包。

## 3. 快速开始

### 3.1 预检

```sh
cd 双目og02d10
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
   `/lib/modules/6.8.12-1029-tegra/updates/drivers/media/i2c/`；
4. 安装 dtbo 到 `/boot/`；
5. 安装开机初始化脚本、systemd 服务和 modprobe 黑名单，并启用
   `zscamera-og02d10-dual-init.service`；
6. 在 `/boot/extlinux/extlinux.conf` 中维护 `LABEL og02d10dual`：确保包含
   `FDT` 和仅本包的 `OVERLAYS`，并设为 `DEFAULT og02d10dual`；
7. 执行 `depmod -a 6.8.12-1029-tegra`。

如果此前装过本仓库其他 Orin 相机包（如 OG02B10 或四目 ISX031），建议先执行
对应包的 `uninstall.sh` 并重启，再安装本包；一个启动周期只保留一种相机拓扑。

如果启动项由外部工具管理，可用：

```sh
sudo ./driver/install.sh --no-extlinux
```

然后手工确保默认启动项包含（FDT 以本板实际 DTB 为准）：

```text
DEFAULT og02d10dual

LABEL og02d10dual
      MENU LABEL Jetson AGX Orin Camera Dual-OG02D10 (GMSL2)
      LINUX /boot/Image
      FDT /boot/dtb/kernel_tegra234-p3737-0000+p3701-0005-nv.dtb
      INITRD /boot/initrd
      APPEND ...
      OVERLAYS /boot/tegra234-p3737-camera-og02d10-dual-overlay.dtbo
```

### 3.3 重启并加载

```sh
sudo reboot
sudo ./driver/load_modules.sh
```

重启时 `zscamera-og02d10-dual-init.service` 会先等待 `/dev/i2c-2`，向
MPQ77240FS（0x70、0x77）写 `0x01=0x0F` 并回读，随后加载 `serdes_core`、
`nv_max9295d`、`nv_max96712` 和 `nv_og02d10`。`load_modules.sh` 会检查并补齐
缺失模块，等待最多 20 秒，确认至少有 2 个名称含 `og02d10` 的视频节点，并在有
`v4l2-ctl` 时打印格式。

### 3.4 验证双路出流

```sh
for d in /dev/video0 /dev/video1; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

并发采集各 30 帧：

```sh
for i in 0 1; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1920,height=1280,pixelformat=YUYV \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.yuv" &
done
wait
ls -l /tmp/cam*.yuv
```

每帧 1920×1280×2 = 4,915,200 字节；30 帧应为 147,456,000 字节。
两路画面应互不相同（左右目立体视图）。

若板端未安装 `v4l2-ctl`，可先看节点名称确认驱动已绑定：

```sh
for f in /sys/class/video4linux/video*/name; do
    echo "$f: $(cat "$f")"
done
```

GStreamer 单路预览/落盘示例：

```sh
gst-launch-1.0 v4l2src device=/dev/video0 num-buffers=30 \
    ! 'video/x-raw,format=YUY2,width=1920,height=1280,framerate=30/1' \
    ! fakesink
```

## 4. 节点映射

本机实测的物理链路与节点映射：

| 设备树节点 | 串行器 pipe | VC | 节点名 | 实测 devnode |
|---|---|---|---|---|
| `og02d10_a@20`（A） | pipe0 | VC0 | `vi-output, og02d10 2-0020` | `/dev/video1` |
| `og02d10_b@30`（B） | pipe1 | VC1 | `vi-output, og02d10 2-0030` | `/dev/video0` |

- GMSL2 实测锁定在 **link C（link-port 2，lock bit `0x4`）**；这是本 Orin
  J509 适配器的接线位置（Thor 台架模组锁定在 link B / link-port 1）。
- MAX96712 的 4 条 CSI-2 lane 全部进入 Orin CSI port A（`port-index = 0`，
  `serial_a`），两目通过 VC0/VC1 区分；每个 sensor 节点 `lane_num = 2`，
  `data_type = 0x1e`（YUV422 8-bit）。
- 两个 sensor 与串行器共用一条 GMSL2 链路：MAX9295D 运行地址 `0x40`，
  两个 FH833X ISP 地址 `0x20`、`0x30`。

`/dev/videoN` 编号由 Linux 分配，**不等于**设备树里的 A/B 顺序。换载板、
换接插件或改 overlay 后，以 dmesg 的 `port2 pipe0/pipe1 ... dst_vc0/dst_vc1`
和节点名称（`2-0020`/`2-0030`）为准，不要按节点编号假定相机字母。

## 5. 开机初始化与供电时序

Orin 本板拓扑需要在上电后、sensor probe 前完成以下动作：

```text
zscamera-og02d10-dual-init.service（开机 oneshot）
  ├─ 等待 /dev/i2c-2
  ├─ MPQ77240FS 0x70、0x77 写 0x01 = 0x0F（回读 0x0f；电源开关上电默认 0x00）
  ├─ 如存在 MAX20086 POC（0x28）则写 0x01 = 0x1F（可选）
  ├─ modprobe serdes_core、nv_max9295d、nv_max96712
  ├─ 等待 2-006b 上的 nv_max96712 与 2-0040 上的 nv_max9295d 绑定
  ├─ modprobe nv_og02d10
  └─ 等待 2-0020、2-0030 两个 sensor 绑定
```

- `zscamera-og02d10-dual.conf` 将 `nv_og02d10`、`nv_og02d10_single`、
  `nv_og02b10_single`、`nv_isx031_single` 加入黑名单，防止 sensor 在电源开关
  打开前被自动 probe。
- overlay 中的 `cam1-rst-hog` 在启动早期将 CAM1_RST（PAC.01，line 139）
  拉高；CAM1_PWDN（PAC.00，line 138）由 `nv_max96712` 的 `pwdn-gpios` 驱动。
- 载板 `CAM_AVDD_EN` / `CAM_VDD_SYS_EN` 电源使能 GPIO 未被占用或驱动，适配器
  为外部独立供电。
- 服务日志可用 `journalctl -u zscamera-og02d10-dual-init.service -b` 查看，
  预期出现两次 `MPQ77240FS ... (readback: 0x0f)`、
  `nv_max96712 bound to 2-006b`、`nv_max9295d bound to 2-0040`、
  `og02d10 sensor 2-0020 bound`、`og02d10 sensor 2-0030 bound` 和 `done`。

**供电警告**：外部适配器必须使用 **12V**。19V 会超过 MPQ77240FS 输入过压
保护阈值（约 17V），关断 PoC 输出，导致模组不上电。外部电源重新上电会把
MPQ77240FS 开关寄存器复位为 `0x00`，同时模组/串行器已掉电重启；此时驱动仍
处于绑定状态，仅重跑初始化脚本只能恢复寄存器回读，无法让 sensor 重新 probe
（实测两路仍为 0/5 帧），需整机重启由开机服务重新完成供电与 probe。

## 6. FSYNC 同步

```text
MAX96712 内部 FSYNC 30 Hz（25 MHz 晶振，GPIO ID 8）
  └─ GMSL2 backchannel → MAX9295D
       └─ MFP3（mfp-trigger=3，A/B 两颗 FH833X ISP 共享 FSIN）
            └─ 两颗 OG02D10 在共享 FSIN 下曝光
```

- 本连接没有 SoC PWM 或外部触发输入，同步由解串器内部从 25 MHz 晶振产生
  30 Hz FSYNC（overlay：`nvidia,fsync-internal`、
  `nvidia,fsync-xtal-hz=<25000000>`、`soc_trig_pin=<2>`）。
- 两颗 ISP 的 `mfp-trigger` 都为 3，共享同一路 FSIN；没有 FSIN 时 ISP
  不出流。
- 每次 stream-on 启动解串器 FSYNC；双路同时取流时 trigger 用户计数达到 2。
- 启动/取流日志应出现：
  - `frame sync from the internal generator, 25000000 Hz`
  - `tx_mode port2, gpio_index2, gpio_id8`
  - `deser FSYNC period 33333000 ns (833325 xtal cycles), GPIO ID 8`
  - `deser FSYNC trigger on (2 user(s))`

## 7. 上板验证摘要（2026-12-30）

验证板：Jetson AGX Orin Devkit（P3737 + P3701-0005），L4T R39.2.2，
内核 `6.8.12-1029-tegra`。

| 项目 | 实测结果 |
|---|---|
| 启动初始化 | 冷启动自动执行 service；0x70/0x77 回读 `0x0f`；`nv_max96712 bound to 2-006b`、`nv_max9295d bound to 2-0040`；两个 sensor 全部 bound；服务 `active (exited)` 且 `enabled` |
| GPIO | `gpioinfo` line 138 (`PAC.00`, `pwdn`) 与 line 139 (`PAC.01`, `cam1-rst`) 均为 `output active-high [used]` |
| 节点 | `/dev/video0` = `vi-output, og02d10 2-0030`（VC1/B）；`/dev/video1` = `vi-output, og02d10 2-0020`（VC0/A） |
| 格式 | 两路均 1920×1280 YUYV，Bytes per Line 3840，Size Image 4,915,200 B |
| GMSL link | `link 0x4 locked, lock time 0ms`（link C / link-port 2）；`max9295d 2-0040: serializer reachable after 0ms` |
| 数据通路 | `port2 pipe0/pipe1`, `data_type 0x1e`, 2 lane, `src_vc0` → `dst_vc0/dst_vc1`；PHY `dphy 1500` |
| FSYNC | 内部 FSYNC 30 Hz，25 MHz 晶振，GPIO ID 8；period 33,333,000 ns（833,325 xtal cycles）；双路并发 2 users |
| 双路并发 | 每路 150 帧全部完成（150/150），29.7 fps；首帧时间戳偏差约 17 µs；取流验证期间 `corr_err` / `CHANSEL_FAULT` / `PIXEL_SHORT_LINE` 计数为 0 |
| 图像 | 两路抓帧转 PNG 后确认真实双目视图且内容不同（Y 均值 100.33 / 104.26，亮度平均绝对差 30.29） |

完整证据见 [docs/VERIFICATION.md](docs/VERIFICATION.md)；2026-12-30 18:00 外部断电恢复后复验记录见第 10 节。

## 8. 回滚

```sh
sudo ./driver/uninstall.sh
sudo reboot
```

优先用 `driver/backup/pre-install/`（首次安装前快照）恢复原模块、dtbo、
`extlinux.conf` 和开机初始化文件；没有该快照时用最近一次
`driver/backup/<时间戳>/`；都没有时删除本包安装的文件、停用开机服务，并从
`OVERLAYS` 行移除双目 OG02D10。

回滚脚本不会 `rmmod`/重载 `nv_max96712`、`nv_max9295d`，也不会操作 sysfs
unbind/rebind。

## 9. 故障排查

| 现象 | 处理 |
|---|---|
| `insmod`/`modprobe` 报 `Invalid module format` | 内核不是 `6.8.12-1029-tegra`，或系统已升级；用对应源码树重编 |
| 重启后没有 `/dev/video0/1` | 检查 `DEFAULT og02d10dual` 与 `LABEL og02d10dual` 的 `FDT`/`OVERLAYS`；`systemctl status zscamera-og02d10-dual-init.service`；`dmesg \| grep -Ei 'og02d10\|max9295d\|max96712\|nvcsi'` |
| 只有 0 个或 1 个节点 | 检查 GMSL link 是否锁定（预期 `link 0x4 locked`）、0x70/0x77 回读、模组 12V 供电与同轴线；不要重载 serdes 驱动 |
| 开机服务日志报 `MPQ77240FS ... did not accept` | 检查 `/dev/i2c-2`、`i2ctransfer` 是否可用、0x70/0x77 供电开关和模组供电；不要绕过初始化直接反复加载 |
| 供电为 19V 或 PoC 输出关闭 | 必须改用 **12V** 外部供电；19V 触发 MPQ77240FS 输入过压保护（约 17V）关断输出 |
| 外部 12V 重新上电后读回 `0x00`、两路停帧 | MPQ77240FS 被电源循环复位且模组掉电；仅重跑初始化脚本无法恢复已绑定 sensor 状态（实测仍 0/5 帧），需整机重启由开机服务重新 probe；不要重载 serdes 驱动 |
| 节点在但取流超时 | 检查是否有其他进程占用（`fuser /dev/video0 /dev/video1`）；确认模组已上电（MPQ 回读 `0x0f`）和 FSYNC 日志；看 dmesg 的 CSI/VI 错误 |
| 取流前 5 帧帧率约 21 fps | 上电/启动初期瞬态；连续 150 帧稳态为 29.7 fps，属正常 |
| 开机日志出现 `debugfs: Directory 'og02d10_a' with parent '/' already present!` | 已知无害日志；两个 sensor 均正常绑定并出流 |
| `i2cdetect` 看不到 0x6b/0x40/0x20/0x30 | 驱动绑定后属正常；`i2ctransfer` 访问 0x6b 报 `Device or resource busy` 也正常，以 dmesg 为准 |
| 板端没有 `v4l2-ctl` | 可选安装 `v4l2-utils`；`load_modules.sh`/`preflight.sh` 会跳过格式检查并提示 WARN，节点和取流仍可用其他 V4L2 程序验证 |
| 节点编号与左右目不一致 | `/dev/videoN` 编号由 Linux 分配；以节点名 `2-0020`（VC0/A）与 `2-0030`（VC1/B）及 dmesg `port2 pipeN ... dst_vcN` 为准 |
| 画面方向与安装朝向不符 | 画面方向由模组装配决定；需要旋转时在应用端处理或调整装配，不要改驱动/overlay 的翻转字段 |

**禁止** `rmmod`/重载 `nv_max96712`、`nv_max9295d`，禁止 sysfs unbind/rebind；
相机停帧时重启采集服务或整机。

## 10. 已知风险与禁令

- **外部供电必须使用 12V，禁止 19V。** 19V 会触发 MPQ77240FS 输入过压保护，
  关闭 PoC 输出。
- **不要把本包的双目 OG02D10 overlay 与 OG02B10/四目 ISX031/四目 OG02D10/
  MAX96712 相机 overlay 同时启用。** 它们都使用 MAX96712 `0x6b` 和同一路
  CAM I2C，会互相覆盖。一个启动周期只保留一种相机拓扑。
- **不要把 Thor 的 `.ko`/dtbo 拿到 Orin 复用，反之亦然。** 本包四个 `.ko`
  均在 Orin L4T `6.8.12-1029-tegra` 源码树内重编；Thor 双目模组锁定在
  link-port 1，Orin 实测为 link-port 2。
- 本包四个模块必须同批安装。与仓库中其他相机包的旧构建混用可能出现
  `disagrees about version of symbol serdes_*`；切换拓扑前先执行 uninstall 并重启。
- 本包只提供驱动与开机初始化，不含深度、标定、ROS2 或 SDK；不要套用 Thor
  双目包的标定/深度配置。
- 模组实际 link 位置、ISP 地址或载板变化时，需要按实际硬件修改设备树并重编
  dtbo，不要直接改已发布的二进制。
- 本包输出固定为两路 1920×1280 YUYV422、4 lane CSI-2 port A、两个 VC；
  不要按其他分辨率修改 V4L2 格式或应用侧缓冲大小，也不要为“修正”分辨率
  刷写模组固件。
- 不要绕过 `zscamera-og02d10-dual-init.service` 直接 probe sensor（需先打开
  0x70/0x77 电源开关）。
- 发布用 `.ko` 已剥离 `.debug_*` 段和内部构建路径；代码/数据/只读数据/模块信息段与
  上板验证版本一致。

## 11. 验证状态

2026-12-30 在 Jetson AGX Orin Devkit（P3737 + P3701-0005）、L4T R39.2.2、
内核 `6.8.12-1029-tegra` 上完成：

- 冷启动自动执行 `zscamera-og02d10-dual-init.service`，0x70/0x77 回读 `0x0f`，
  CAM1_RST/CAM1_PWDN GPIO 均处于使用状态；
- 两路 `/dev/video0/1` 均为 `og02d10` 节点、1920×1280 YUYV，每帧 4,915,200 字节；
- GMSL link `0x4` 锁定（link C / link-port 2），MAX9295D 与两颗 ISP 正常响应；
- FSYNC 由 MAX96712 内部 30 Hz 产生，GPIO ID 8，双路并发 2 users；
- 双路并发各 150 帧全部完成（150/150），29.7 fps，首帧时间戳偏差约 17 µs，
  取流验证期间无 VI/CSI 错误；
- 两路画面为真实且不同的双目视图。

版本与升级约束见 [docs/VERSION.md](docs/VERSION.md)。
