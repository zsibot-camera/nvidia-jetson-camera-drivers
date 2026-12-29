# 版本矩阵与兼容性

本交付包为**二进制驱动包**，产物与下列环境严格绑定。

首版发布：2026-12-29。

## 目标平台

| 项 | 值 |
|---|---|
| 硬件 | Jetson AGX Orin Devkit（P3737 A05 + P3701-0005） |
| 相机拓扑 | 1× MAX96712 + 4× MAX96717F + 4× OG02B10 |
| 输出 | 4× 1600×1301 YUYV422 @ 约 30 fps |
| 出流模式 | 四路自由运行，不订阅 FSYNC，不保证跨路曝光同步 |
| 供电/复位 | MPQ77240FS 0x70/0x77（i2c-2，reg 0x01=0x0F）；CAM1_PWDN line 138；CAM1_RST gpio-hog line 139 |

## 软件版本

| 组件 | 版本 | 检查命令 |
|---|---|---|
| L4T | **R39.2.2**（`nvidia-l4t-core 39.2.2-20261112230500`） | `dpkg -l nvidia-l4t-core` |
| 内核 | **6.8.12-1029-tegra** | `uname -r` |
| 架构 | aarch64 | `uname -m` |
| Ubuntu | 24.04.5 Noble | `lsb_release -a` |

## 二进制产物与绑定关系

| 产物 | 绑定对象 | 不匹配的后果 |
|---|---|---|
| `driver/ko/serdes_core.ko` | 内核 `6.8.12-1029-tegra` + `modversions` | `Invalid module format`，模块拒载 |
| `driver/ko/nv_max96712.ko` | 内核 `6.8.12-1029-tegra` + `modversions` | 同上 |
| `driver/ko/nv_max96717.ko` | 内核 `6.8.12-1029-tegra` + `modversions` | 同上 |
| `driver/ko/nv_og02b10_single.ko` | 内核 `6.8.12-1029-tegra` + `modversions` | 同上 |
| `driver/dtb/tegra234-p3737-camera-og02b10-quad-overlay.dtbo` | L4T R39.2.2 的 `kernel_tegra234-p3737-0000+p3701-0005-nv.dtb` | 启动无相机节点或 dtbo 应用失败 |
| `driver/boot/zscamera-og02b10-init.sh` / `.service` / `.conf` | systemd + `i2ctransfer` + 内核模块路径 | 电源开关未打开、sensor probe 失败或无节点 |

模块 vermagic（四个模块一致）：

```text
6.8.12-1029-tegra SMP preempt mod_unload modversions aarch64
```

模块依赖：

```text
serdes_core:        （无）
nv_max96712:        serdes_core
nv_max96717:        serdes_core
nv_og02b10_single:  v4l2-async,tegra-camera,serdes_core,videodev,mc,v4l2-fwnode
```

与 Thor 交付包不同，本包四个模块都由 Orin L4T 内核源码树重编，不自带/不依赖
系统自带的 stock `max96712`。四个模块必须同批安装；与仓库中其他相机包的旧
构建 `.ko` 混用可能出现 `disagrees about version of symbol serdes_*`。

## 安装路径

```text
/lib/modules/6.8.12-1029-tegra/updates/drivers/media/i2c/serdes_core.ko
/lib/modules/6.8.12-1029-tegra/updates/drivers/media/i2c/nv_max96712.ko
/lib/modules/6.8.12-1029-tegra/updates/nv_max96717.ko
/lib/modules/6.8.12-1029-tegra/updates/nv_og02b10_single.ko
/boot/tegra234-p3737-camera-og02b10-quad-overlay.dtbo
/usr/local/sbin/zscamera-og02b10-init.sh
/etc/systemd/system/zscamera-og02b10-init.service
/etc/modprobe.d/zscamera-og02b10.conf
```

启动项：`/boot/extlinux/extlinux.conf` 的 `DEFAULT max96712`；`LABEL max96712`
包含匹配本板模块型号的 `FDT` 和 `OVERLAYS /boot/tegra234-p3737-camera-og02b10-quad-overlay.dtbo`。
`install.sh` 会在缺少 `LABEL max96712` 时复制 `LABEL primary` 的
`LINUX`/`INITRD`/`APPEND` 新建该启动项，并清理其中的冲突相机 overlay。

## 设备树 compatible

```text
nvidia,p3737-0000+p3701-0000
nvidia,p3737-0000+p3701-0004
nvidia,p3737-0000+p3701-0005
nvidia,p3737-0000+p3701-0008
```

overlay 的 `compatible` 列表覆盖上述组合，但首版只在 **P3737 + P3701-0005**
上完成上板验证；其他 SKU 使用前需确认 DTB 路径和相机接线并重新验证。换载板
或模组需要按实际硬件重编。

## 交付内容校验

```bash
sha256sum -c checksums.txt
```

关键二进制 SHA256（发布用已剥离调试段）：

```text
a43bceee333784f957e371ef622a1d9f7dcc82c6724d8ef01314c16c4981e5ae  driver/ko/serdes_core.ko
2baea378459580b7e3290ea81fc169ac73f4dff6cf74f053219ed97ea480831a  driver/ko/nv_max96712.ko
84e8ce3cc298911de660ec3cefd5b00f93e0c12ec7ef7d3182975e5553618f4a  driver/ko/nv_max96717.ko
96100d2a1bc937d3878861e59e521c5d33d9cbabec32993892a906c9390fd874  driver/ko/nv_og02b10_single.ko
8d1a4c0812f20041e88974726cefe72b5fddb5f8c5bb3a4d44e420552b5f9c2b  driver/dtb/tegra234-p3737-camera-og02b10-quad-overlay.dtbo
```

## 依赖包（客户机应已由 L4T 提供）

```text
nvidia-l4t-camera
nvidia-l4t-core
i2c-tools（i2ctransfer）
```

安装/检查脚本还依赖：

```text
python3, systemd, kmod (modinfo/depmod), v4l2-utils (v4l2-ctl, 建议)
```

## 冲突与共存

| 项目 | 说明 |
|---|---|
| OG02D10 quad overlay | 与 OG02B10 共用 MAX96712 `0x6b` / CAM I2C，不能同时启用 |
| ISX031 quad overlay | 同上 |
| MAX96712 baseline overlay | 同上，只配置解串器，不能与四目 OG02B10 并存 |
| 其他使用 CAM I2C `0x6b` 的相机 overlay | 安装前确认，避免启动时争用 |
| `nv_og02d10_single.ko` | 与 `nv_og02b10_single.ko` 共用代理地址/同一 0x6b 链路；本包 blacklist 已屏蔽其自动加载 |

`install.sh` 会从 `LABEL max96712` 的 `OVERLAYS` 行移除冲突 overlay 并写入
OG02B10 overlay；`LABEL primary` 保持不动作为回退项。一个启动周期只选择
`DEFAULT max96712` 一种相机拓扑。

## 升级约束

1. **不要只升级内核或 L4T 而保留旧驱动**：`.ko` vermagic 和 `modversions`
   会不匹配。
2. 内核、L4T 或载板变化后，必须在目标版本的 Orin L4T 源码树内重编四个 `.ko`
   和 dtbo，并重新上板验证。
3. **不要把 Thor 的 `.ko`/dtbo 拿到 Orin 使用**，反之亦然；两者 L4T 版本、
   VPI 和构建产物均不同。
4. 更换模组、改变 GMSL link 顺序或供电/复位接线时，需要按实际硬件调整设备树
   并重编 dtbo；同时确认 `zscamera-og02b10-init.sh` 中的电源开关地址。
5. 本包不含 SDK、深度算法、标定和 ROS2；不要套用 OG02D10 的标定/深度配置。
6. 已发布的四个 `.ko` 已剥离 `.debug_*` 段和内部构建路径；不要用未剥离的
   构建产物替换发布包。
7. OG02B10 高度为 1301；不要按 1300 修改 V4L2 格式或应用侧缓冲大小。
8. 本包不涉及模组固件升级；不要为“修正”分辨率而刷写模组固件。

## 相关文档

- [包根 README](../README.md)
- [驱动安装说明](../driver/README.md)
- [上板验证记录](VERIFICATION.md)
