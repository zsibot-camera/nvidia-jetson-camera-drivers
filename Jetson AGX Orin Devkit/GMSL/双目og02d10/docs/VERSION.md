# 版本矩阵与兼容性

本交付包为**二进制驱动包**，产物与下列环境严格绑定。

首版发布：2026-12-30。

## 目标平台

| 项 | 值 |
|---|---|
| 硬件 | Jetson AGX Orin Devkit（P3737 A05 + P3701-0005） |
| 相机拓扑 | 1× MAX96712（0x6b）+ 1× MAX9295D（0x40）+ 2× FH833X ISP（0x20/0x30）+ 2× OG02D10 |
| 输出 | 2× 1920×1280 YUYV422 @ 约 30 fps |
| 同步 | MAX96712 内部 FSYNC 30 Hz（25 MHz 晶振，GPIO ID 8）→ GMSL2 backchannel → MAX9295D MFP3 → 两颗 ISP 共享 FSIN；无外部触发 |
| 供电/复位 | 外部供电 **12V**；MPQ77240FS 0x70/0x77（i2c-2，reg 0x01=0x0F）；CAM1_PWDN line 138；CAM1_RST gpio-hog line 139 |
| 链路 | GMSL2 link C / link-port 2（lock bit 0x4）；4-lane CSI-2 → Orin CSI port A（`serial_a`）；VC0/VC1 |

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
| `driver/ko/nv_max9295d.ko` | 内核 `6.8.12-1029-tegra` + `modversions` | 同上 |
| `driver/ko/nv_max96712.ko` | 内核 `6.8.12-1029-tegra` + `modversions` | 同上 |
| `driver/ko/nv_og02d10.ko` | 内核 `6.8.12-1029-tegra` + `modversions` | 同上 |
| `driver/dtb/tegra234-p3737-camera-og02d10-dual-overlay.dtbo` | L4T R39.2.2 的 `kernel_tegra234-p3737-0000+p3701-0005-nv.dtb` | 启动无相机节点或 dtbo 应用失败 |
| `driver/boot/zscamera-og02d10-dual-init.sh` / `.service` / `.conf` | systemd + `i2ctransfer` + 内核模块路径 | 电源开关未打开、sensor probe 失败或无节点 |

模块 vermagic（四个模块一致）：

```text
6.8.12-1029-tegra SMP preempt mod_unload modversions aarch64
```

模块依赖：

```text
serdes_core:        （无）
nv_max9295d:        serdes_core
nv_max96712:        serdes_core
nv_og02d10:         v4l2-async,tegra-camera,serdes_core,videodev,mc,v4l2-fwnode
```

与 Thor 双目交付包不同，本包四个模块都由 Orin L4T 内核源码树重编，不自带/不依赖
系统自带的 stock `max96712`。四个模块必须同批安装；与仓库中其他相机包的旧
构建 `.ko` 混用可能出现 `disagrees about version of symbol serdes_*`。

## 安装路径

```text
/lib/modules/6.8.12-1029-tegra/updates/drivers/media/i2c/serdes_core.ko
/lib/modules/6.8.12-1029-tegra/updates/drivers/media/i2c/nv_max9295d.ko
/lib/modules/6.8.12-1029-tegra/updates/drivers/media/i2c/nv_max96712.ko
/lib/modules/6.8.12-1029-tegra/updates/drivers/media/i2c/nv_og02d10.ko
/boot/tegra234-p3737-camera-og02d10-dual-overlay.dtbo
/usr/local/sbin/zscamera-og02d10-dual-init.sh
/etc/systemd/system/zscamera-og02d10-dual-init.service
/etc/modprobe.d/zscamera-og02d10-dual.conf
```

启动项：`/boot/extlinux/extlinux.conf` 的 `DEFAULT og02d10dual`；
`LABEL og02d10dual` 包含匹配本板模块型号的 `FDT` 和
`OVERLAYS /boot/tegra234-p3737-camera-og02d10-dual-overlay.dtbo`。
`install.sh` 会在缺少 `LABEL og02d10dual` 时复制 `LABEL primary` 的
`LINUX`/`INITRD`/`APPEND` 新建该启动项，并清理 `LABEL og02d10dual` 中的冲突
相机 overlay；其他 `LABEL`（如 `max96712`、`isx031`、`primary`）保持不动。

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
e347c233f132bc5b48092408c465370471ae71f6c23fbd2adcdd844c62afafbc  driver/ko/nv_max9295d.ko
2baea378459580b7e3290ea81fc169ac73f4dff6cf74f053219ed97ea480831a  driver/ko/nv_max96712.ko
4e5955b9ba4a04def87b9e94d76c7d2f6ca0028a25581cddf93ca2db0f663dd0  driver/ko/nv_og02d10.ko
444ddbd6bba3ccc2d4cf35d11d26a592f9acbd5b329a8498f5e57508a4ec060a  driver/dtb/tegra234-p3737-camera-og02d10-dual-overlay.dtbo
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
| OG02B10 quad overlay | 与双目 OG02D10 共用 MAX96712 `0x6b` / CAM I2C，不能同时启用 |
| 四目 ISX031 overlay | 同上 |
| 四目 OG02D10 overlay | 同上 |
| MAX96712 baseline overlay | 同上，只配置解串器，不能与双目 OG02D10 并存 |
| 其他使用 CAM I2C `0x6b` 的相机 overlay | 安装前确认，避免启动时争用 |
| `nv_isx031_single.ko` / `nv_og02b10_single.ko` / `nv_og02d10_single.ko` | 本包 blacklist 已屏蔽其自动加载，避免与双目拓扑争用同一条链路 |

`install.sh` 会从 `LABEL og02d10dual` 的 `OVERLAYS` 行移除冲突 overlay 并写入
双目 OG02D10 overlay；其他启动项保持不动作为回退项。一个启动周期只选择
`DEFAULT og02d10dual` 一种相机拓扑。若此前装过本仓库其他 Orin 相机包，建议
先执行其 `uninstall.sh` 并重启。

## 升级约束

1. **不要只升级内核或 L4T 而保留旧驱动**：`.ko` vermagic 和 `modversions`
   会不匹配。
2. 内核、L4T 或载板变化后，必须在目标版本的 Orin L4T 源码树内重编四个 `.ko`
   和 dtbo，并重新上板验证。
3. **不要把 Thor 的 `.ko`/dtbo 拿到 Orin 使用**，反之亦然；两者 L4T 版本、
   构建产物和 link-port 均不同（Orin 本适配器为 link-port 2，Thor 台架为
   link-port 1）。
4. 更换模组、改变 GMSL link 位置或供电/复位接线时，需要按实际硬件调整设备树
   并重编 dtbo；同时确认 `zscamera-og02d10-dual-init.sh` 中的电源开关地址。
5. 本包只提供驱动与开机初始化，不含 SDK、深度算法、标定和 ROS2；不要套用
   Thor 双目包的标定/深度配置。
6. 已发布的四个 `.ko` 已剥离 `.debug_*` 段和内部构建路径；不要用未剥离的
   构建产物替换发布包。
7. 本包输出为两路 1920×1280 YUYV422、4 lane CSI-2 port A、两个 VC；不要按
   其他分辨率修改 V4L2 格式或应用侧缓冲大小。
8. 本包不涉及模组固件升级；不要为“修正”分辨率刷写模组固件。
9. 适配器外部供电必须为 **12V**；19V 会触发 MPQ77240FS 输入过压保护。外部 12V 重新上电后需整机重启恢复（仅重跑初始化脚本无法让已绑定 sensor 重新 probe）。

## 相关文档

- [包根 README](../README.md)
- [驱动安装说明](../driver/README.md)
- [上板验证记录](VERIFICATION.md)
