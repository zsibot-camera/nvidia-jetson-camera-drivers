# AI 一键安装指南（Thor / Orin 相机 / ZSCamera SDK / ZSViewer）

> **给 AI 助手**：这是本仓库的机器可读入口。按顺序执行；每一步都有“预期输出”。
> 输出不符时停在原地，按第 6 节排障，不要猜、不要跳步、不要自动重启整机。
>
> 硬性禁止：
> - 不要重载 / 卸载 `nv_max9295d`、`nv_max96712`，不要 sysfs unbind/rebind；
> - 不要 `pkill -f depth_stream_node`（会误杀 bridge）；用准确 PID 或 systemd 服务名；
> - 不要跨平台混用 Orin / Thor 的包、TensorRT engine、标定；
> - 不要同时启用双目/四目 OG02D10、OG02B10、ISX031 相机 overlay，一个启动周期只能一种相机拓扑；
> - Orin OG02B10 不要绕过 `zscamera-og02b10-init.service` 直接 probe sensor（需先打开 0x70/0x77 电源开关）；
> - Orin ISX031 不要绕过 `zscamera-isx031-init.service` 直接 probe sensor（同样需先打开 0x70/0x77 电源开关）；
> - Orin 双目 OG02D10 不要绕过 `zscamera-og02d10-dual-init.service` 直接 probe sensor（需先打开 0x70/0x77 电源开关，外部供电必须 12V）；
> - 不要在日志/命令里写入密码、token；
> - 需要 `sudo reboot` 时先告诉用户，让用户确认。

本仓库面向 **Jetson AGX Thor Devkit + GMSL 双目 OG02D10 / 四目 ISX031 /
四目 OG02B10 / 四目 OG02D10（MAX96717F）**，以及 **Jetson AGX Orin Devkit +
GMSL 四目 OG02B10 / 四目 ISX031 / 双目 OG02D10**。其他平台/模组（如 Orin NX、RV1126B）请使用对应仓库/交付包。

> **注意**：本文件只覆盖 **[ZSCamera SDK 1.0.4](https://github.com/zsibot-camera/ZSCamera_sdk/releases/tag/v1.0.4)**
> 与 ZSViewer 2.1.4。该 SDK 支持 RV1126B / Orin NX / AGX Thor（本版发布
> host / AGX Thor；Orin NX 生产包待板端构建验收后补发，当前继续使用 v1.0.1）。
> 安装与集成以该 Release 的 `README.md` 和包内 `docs/` 为准。

---

## 1. 先选场景

| 你要做什么 | 目标机 | 用哪个包 |
|---|---|---|
| 在 Thor 上跑深度 SDK / 写 C++ | Thor 板端 | `zscamera-sdk-1.0.4-linux-aarch64-agx-thor-dev.tar.gz` |
| 在 Thor 上跑 ROS2 深度节点 | Thor 板端 | 直接 clone 本仓库，按 `双目og02d10/README.md` 装 driver + ROS |
| 在 Thor 上看四路 ISX031 彩色出流 | Thor 板端 | 直接 clone 本仓库，按 `单目isx031/README.md` 装 driver |
| 在 Thor 上看四路 OG02B10 彩色出流 | Thor 板端 | 直接 clone 本仓库，按 `单目og02b10/README.md` 装 driver |
| 在 Thor 上看四路 OG02D10（MAX96717F）彩色出流 | Thor 板端 | 直接 clone 本仓库，按 `单目og02d10/README.md` 装 driver |
| 在 Orin 上看四路 OG02B10 彩色出流 | Orin 板端（AGX Orin Devkit） | 直接 clone 本仓库，按 `Jetson AGX Orin Devkit/GMSL/单目og02b10/README.md` 装 driver |
| 在 Orin 上看四路 ISX031 彩色出流 | Orin 板端（AGX Orin Devkit） | 直接 clone 本仓库，按 `Jetson AGX Orin Devkit/GMSL/单目isx031/README.md` 装 driver |
| 在 Orin 上看双目 OG02D10 彩色出流 | Orin 板端（AGX Orin Devkit） | 直接 clone 本仓库，按 `Jetson AGX Orin Devkit/GMSL/双目og02d10/README.md` 装 driver |
| 在 Linux 上位机看图像/点云/录像 | Ubuntu 22.04+ x86_64 | `ZSViewer-2.1.4-amd64.deb` 或 AppImage（独立仓库） |
| 在 Windows 上位机看图像/点云/录像 | Windows 10/11 x64 | `ZSViewer-2.1.4-windows-x64-setup.exe`（独立仓库） |
| 只想快速验证相机出流 | Thor 板端 | `zscamera-runtime-1.0.4-linux-aarch64-agx-thor.tar.gz` 里的 `zscamera_stream` |

下载页：

- ZSCamera SDK 1.0.4（RV1126B / Orin NX / AGX Thor；本版 host / AGX Thor）：<https://github.com/zsibot-camera/ZSCamera_sdk/releases/tag/v1.0.4>
- ZSViewer（独立交付仓库）：<https://github.com/zsibot-camera/ZSViewer-delivery/releases/tag/v2.1.4>

## 2. 确认目标机

```bash
uname -m
head -n1 /etc/nv_tegra_release 2>/dev/null || true
cat /etc/os-release | head -n3
```

预期：

| 目标 | `uname -m` | 系统 |
|---|---|---|
| Thor 板端 | `aarch64` | L4T `R39.2.1` / Ubuntu 24.04 |
| Orin 板端（AGX Orin Devkit） | `aarch64` | L4T `R39.2.2` / Ubuntu 24.04 |
| Linux 上位机 | `x86_64` | Ubuntu 22.04+ |
| Windows 上位机 | — | Windows 10/11 x64 |

架构不符时停止，不要继续安装。

## 3. 下载并校验

以 ZSCamera SDK 1.0.4 为例（Thor 板端）：

```bash
mkdir -p ~/zs-download && cd ~/zs-download
BASE=https://github.com/zsibot-camera/ZSCamera_sdk/releases/download/v1.0.4
curl -fLO "$BASE/zscamera-sdk-1.0.4-linux-aarch64-agx-thor-dev.tar.gz"
curl -fLO "$BASE/zscamera-runtime-1.0.4-linux-aarch64-agx-thor.tar.gz"
curl -fLO "$BASE/zscamera-tools-1.0.4-linux-aarch64-agx-thor.tar.gz"
curl -fLO "$BASE/SHA256SUMS"
sha256sum -c SHA256SUMS --ignore-missing
```

预期：已下载的三个包各输出一行 `OK`。`--ignore-missing` 用于跳过 `SHA256SUMS`
中未下载的 host 包。

ZSViewer 使用独立交付仓库：

```bash
BASE=https://github.com/zsibot-camera/ZSViewer-delivery/releases/download/v2.1.4
curl -fLO "$BASE/ZSViewer-2.1.4-amd64.deb"
curl -fLO "$BASE/SHA256SUMS"
sha256sum -c SHA256SUMS --ignore-missing
```

也可以直接运行该仓库的 `install.sh` 自动检测系统、下载、校验并安装依赖。

## 4. 安装

### 4.1 Thor 深度 SDK（ZSCamera SDK 1.0.4）

```bash
sudo mkdir -p /opt/zscamera
sudo tar -xzf zscamera-runtime-1.0.4-linux-aarch64-agx-thor.tar.gz \
    -C /opt/zscamera --strip-components=1
sudo /opt/zscamera/bin/zscamera_stream --config /opt/zscamera/config/agx_thor.conf
```

预期：日志出现 UVDP 监听 `0.0.0.0:9600`，彩色约 30 fps、深度约 10 fps。
相机驱动按第 4.4 节安装；已装好双目 OG02D10 驱动的板子可直接启动。

公开包不随附模型/engine；启动前把本板对应的
`las2_m_768x512_thor_fp16.engine` 放到 `/opt/zscamera/models/`，否则深度引擎
初始化失败（彩色流不受影响）。engine 必须由本板生成，不能使用 Orin 的 engine。

诊断工具：

```bash
tar -xzf zscamera-tools-1.0.4-linux-aarch64-agx-thor.tar.gz
./tools/bin/zscamera_probe 127.0.0.1:9600 --frames 10
```

预期：打印 `HELLO_ACK` / `META` 和各流帧数。标定只从模组 UVC1 Flash 读取；
未标定模组会以 `calibration.valid=false` 继续出流，但彩色未校正、深度无效。
详细步骤见包内 `docs/calibration.md` 与 `docs/build.md`。

### 4.2 Linux 上位机 ZSViewer

Debian/Ubuntu（推荐，自动装依赖）：

```bash
sudo apt install ./ZSViewer-2.1.4-amd64.deb
zsviewer-cli --version
```

预期：`ZSViewer 2.1.4`。

AppImage（免安装）：

```bash
chmod +x ZSViewer-2.1.4-linux-x86_64.AppImage
./ZSViewer-2.1.4-linux-x86_64.AppImage --version
```

如果提示 FUSE 不可用：

```bash
./ZSViewer-2.1.4-linux-x86_64.AppImage --appimage-extract-and-run
```

tar.gz（绿色部署）：

```bash
tar -xzf ZSViewer-2.1.4-linux-x86_64.tar.gz
./ZSViewer/ZSViewer --install-desktop   # 可选：装到 ~/.local/bin + 桌面菜单
./ZSViewer/ZSViewer
```

### 4.3 Windows 上位机 ZSViewer

安装版：双击 `ZSViewer-2.1.4-windows-x64-setup.exe`，按向导完成（普通用户权限即可）。

便携版：解压 `ZSViewer-2.1.4-windows-x64-portable.zip`，运行 `ZSViewer\ZSViewer.exe`。
数据写在 exe 旁 `data\`，不写系统目录。

命令行验证：

```powershell
.\ZSViewer\zsviewer-cli.exe --version
```

预期：`ZSViewer 2.1.4`。

### 4.4 Thor 驱动 + ROS2（可选）

需要内核驱动和 ROS2 节点时，不要用 SDK 压缩包，直接 clone 本仓库：

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/双目og02d10"
chmod +x preflight.sh start_depth_ros.sh
./preflight.sh
cd driver && sudo ./install.sh --check && sudo ./install.sh
```

`driver/install.sh` 会提示是否需要重启；**由用户决定并执行重启**。
重启后：

```bash
cd .. && sudo driver/load_modules.sh
ls -l /dev/video0 /dev/video1
./start_depth_ros.sh
```

预期：`/dev/video0`、`/dev/video1` 存在；ROS2 节点发布
`~/color/image_rect`（1920×1280，板端 VIC 校正）与 `~/depth/image_raw`
（768×512，32FC1 视差，约 10 fps）。

### 4.5 Thor 四目 ISX031 驱动（彩色，可选）

只做四路彩色出流，不需要深度 SDK、ROS2 或 TensorRT。**不要与 OG02D10/OG02B10
overlay 同时启用**，它们共用 MAX96712（0x6b / I2C12）。

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/单目isx031"
./preflight.sh
./driver/install.sh --check
sudo ./driver/install.sh
```

安装脚本会提示需要重启；**由用户确认后执行 `sudo reboot`**。重启后：

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/单目isx031"
sudo ./driver/load_modules.sh
for d in /dev/video0 /dev/video1 /dev/video2 /dev/video3; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

预期：4 个名称含 `isx031` 的视频节点，均为 1920×1536、YUYV。四路并发采集
各 30 帧时，每个文件 176,947,200 字节。同步由 MAX96712 内部 FSYNC 30 Hz
产生，两两时间戳差应远小于 1 ms。

### 4.6 Thor 四目 OG02B10 驱动（彩色，可选）

只做四路彩色出流，不需要深度 SDK、ROS2 或 TensorRT。**不要与 ISX031/OG02D10
overlay 同时启用**，它们共用 MAX96712（0x6b / I2C12）。

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/单目og02b10"
./preflight.sh
./driver/install.sh --check
sudo ./driver/install.sh
```

安装脚本会提示需要重启；**由用户确认后执行 `sudo reboot`**。重启后：

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/单目og02b10"
sudo ./driver/load_modules.sh
for d in /dev/video0 /dev/video1 /dev/video2 /dev/video3; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

预期：4 个名称含 `og02b10` 的视频节点，均为 1600×1301、YUYV。四路并发采集
各 30 帧时，每个文件 124,896,000 字节。同步由 MAX96712 内部 FSYNC 30 Hz
产生，两两时间戳差应远小于 1 ms。

### 4.7 Thor 四目 OG02D10 驱动（彩色，可选）

四路 1920×1280 YUYV，OG02D10 自由运行，不订阅 FSYNC。**不要与双目 OG02D10 /
OG02B10 / ISX031 overlay 同时启用**，它们共用 MAX96712（0x6b / I2C12）。

> 本包自带新版 `serdes_core` / `nv_max96712` / `nv_max96717`，四个模块必须
> 同批安装。安装本包后，其他相机包的旧构建 `.ko` 会与 `serdes_core` 符号 CRC
> 不一致；切换拓扑前先执行本包 `driver/uninstall.sh` 回滚并重启。

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/单目og02d10"
./preflight.sh
./driver/install.sh --check
sudo ./driver/install.sh
```

安装脚本会提示需要重启；**由用户确认后执行 `sudo reboot`**。重启后：

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/单目og02d10"
sudo ./driver/load_modules.sh
for d in /dev/video0 /dev/video1 /dev/video2 /dev/video3; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

预期：4 个名称含 `og02d10sgl` 的视频节点，均为 1920×1280、YUYV。四路并发
各 30 帧时，每个文件 147,456,000 字节。四路自由运行，**不保证跨路曝光同步**；
四路并发 300 帧实测 10.101 s（29.70 fps/路）。

### 4.8 Orin 四目 OG02B10 驱动（彩色，可选）

Jetson AGX Orin Devkit 上四路 1600×1301 YUYV422，约 30 fps，自由运行，不订阅
FSYNC，不保证跨路曝光同步。只做彩色出流，不需要深度 SDK、ROS2 或 TensorRT。
**不要与 OG02D10/ISX031/MAX96712 overlay 同时启用**，它们共用 MAX96712
（0x6b / i2c-2）。

> 本包自带 `serdes_core` / `nv_max96712` / `nv_max96717` / `nv_og02b10_single`
> 四个模块，必须同批安装，且与内核 `6.8.12-1029-tegra`、L4T R39.2.2 绑定。
> 安装会启用 `zscamera-og02b10-init.service`：开机等待 `/dev/i2c-2`，向
> MPQ77240FS 0x70/0x77 写 0x01=0x0F 并回读，再加载驱动；不要绕过该服务手工
> probe sensor。不要重载 `nv_max96712` / `nv_max9295d` 或 sysfs unbind/rebind。

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Orin Devkit/GMSL/单目og02b10"
./preflight.sh
./driver/install.sh --check
sudo ./driver/install.sh
```

安装脚本会备份原文件和 `extlinux.conf`，安装 4 个 `.ko`、dtbo、开机初始化服务及
modprobe 黑名单，维护 `LABEL max96712`（匹配本板 FDT + OG02B10 overlay）并设为
`DEFAULT max96712`。安装脚本会提示需要重启；**由用户确认后执行 `sudo reboot`**。

重启后：

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Orin Devkit/GMSL/单目og02b10"
sudo ./driver/load_modules.sh
for d in /dev/video0 /dev/video1 /dev/video2 /dev/video3; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

预期：4 个名称含 `og02b10sgl` 的视频节点，均为 1600×1301、YUYV，每帧
4,163,200 字节；四路并发各 30 帧时，每个文件 124,896,000 字节。板端缺少可选
`v4l2-ctl` 时 `preflight.sh` 给出 1 项 WARN、退出码 0，可用其他 V4L2 程序验证。
开机服务正常日志应含两次 `MPQ77240FS ... (readback: 0x0f)`、
`nv_max96712 bound to 2-006b` 和 `done`（`journalctl -u zscamera-og02b10-init.service -b`）。

### 4.9 Orin 四目 ISX031 驱动（彩色，可选）

Jetson AGX Orin Devkit 上四路 1920×1536 YUYV422，约 30 fps，同时出流；同步由
MAX96712 内部 FSYNC 30 Hz（GPIO ID 8）经 GMSL2 backchannel 到串行器 MFP8 产生，
不需要外部触发引脚。只做彩色出流，不需要深度 SDK、ROS2 或 TensorRT。
**不要与 OG02B10/OG02D10/MAX96712 overlay 同时启用**，它们共用 MAX96712
（0x6b / i2c-2）；若此前装过其他 Orin 相机包，建议先执行其 `uninstall.sh` 并重启。

> 本包自带 `serdes_core` / `nv_max96712` / `nv_max96717` / `nv_isx031_single`
> 四个模块，必须同批安装，且与内核 `6.8.12-1029-tegra`、L4T R39.2.2 绑定。
> 安装会启用 `zscamera-isx031-init.service`：开机等待 `/dev/i2c-2`，向
> MPQ77240FS 0x70/0x77 写 0x01=0x0F 并回读，再加载驱动；不要绕过该服务手工
> probe sensor。不要重载 `nv_max96712` / `nv_max9295d` 或 sysfs unbind/rebind。

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Orin Devkit/GMSL/单目isx031"
./preflight.sh
./driver/install.sh --check
sudo ./driver/install.sh
```

安装脚本会备份原文件和 `extlinux.conf`，安装 4 个 `.ko`、dtbo、开机初始化服务及
modprobe 黑名单，维护 `LABEL isx031`（匹配本板 FDT + ISX031 overlay）并设为
`DEFAULT isx031`；已有 `LABEL max96712` 和 `LABEL primary` 保持可回退。安装脚本
会提示需要重启；**由用户确认后执行 `sudo reboot`**。

重启后：

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Orin Devkit/GMSL/单目isx031"
sudo ./driver/load_modules.sh
for d in /dev/video0 /dev/video1 /dev/video2 /dev/video3; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

预期：4 个名称含 `isx031sgl` 的视频节点，均为 1920×1536、YUYV，每帧
5,898,240 字节；四路并发各 30 帧时，每个文件 176,947,200 字节。板端缺少可选
`v4l2-ctl` 时 `preflight.sh` 给出 1 项 WARN、退出码 0，可用其他 V4L2 程序验证。
开机服务正常日志应含两次 `MPQ77240FS ... (readback: 0x0f)`、
`nv_max96712 bound to 2-006b`、四条 `isx031 sensor 2-001x bound` 和 `done`
（`journalctl -u zscamera-isx031-init.service -b`）。四路同步由内部 FSYNC 提供，
dmesg 应出现 `deser FSYNC period 33333000 ns (833325 xtal cycles), GPIO ID 8`。

### 4.10 Orin 双目 OG02D10 驱动（彩色，可选）

Jetson AGX Orin Devkit 上两路 1920×1280 YUYV422，约 30 fps（150 帧连续实测
29.7 fps）；同步由 MAX96712 内部 FSYNC 30 Hz（25 MHz 晶振，GPIO ID 8）经
GMSL2 backchannel 到 MAX9295D MFP3（两颗 FH833X ISP 共享 FSIN）产生，不需要
外部触发引脚。只做彩色出流，不需要深度 SDK、ROS2 或 TensorRT。**不要与
OG02B10/ISX031/四目 OG02D10/MAX96712 overlay 同时启用**，它们共用 MAX96712
（0x6b / i2c-2）；若此前装过其他 Orin 相机包，建议先执行其 `uninstall.sh` 并重启。

> 本包自带 `serdes_core` / `nv_max9295d` / `nv_max96712` / `nv_og02d10`
> 四个模块，必须同批安装，且与内核 `6.8.12-1029-tegra`、L4T R39.2.2 绑定。
> 安装会启用 `zscamera-og02d10-dual-init.service`：开机等待 `/dev/i2c-2`，向
> MPQ77240FS 0x70/0x77 写 0x01=0x0F 并回读，再加载驱动；不要绕过该服务手工
> probe sensor。**适配器外部供电必须为 12V**，19V 会触发 MPQ77240FS 输入过压
> 保护（约 17V）关断 PoC。不要重载 `nv_max96712` / `nv_max9295d` 或 sysfs
> unbind/rebind。

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Orin Devkit/GMSL/双目og02d10"
./preflight.sh
./driver/install.sh --check
sudo ./driver/install.sh
```

安装脚本会备份原文件和 `extlinux.conf`，安装 4 个 `.ko`、dtbo、开机初始化服务及
modprobe 黑名单，新建/维护 `LABEL og02d10dual`（匹配本板 FDT + 双目 OG02D10
overlay）并设为 `DEFAULT og02d10dual`；已有 `LABEL max96712`、`LABEL isx031`
和 `LABEL primary` 保持可回退。安装脚本会提示需要重启；**由用户确认后执行
`sudo reboot`**。

重启后：

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Orin Devkit/GMSL/双目og02d10"
sudo ./driver/load_modules.sh
for f in /sys/class/video4linux/video*/name; do echo "$f: $(cat "$f")"; done
for d in /dev/video0 /dev/video1; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

预期：2 个名称含 `og02d10` 的视频节点，均为 1920×1280、YUYV，每帧
4,915,200 字节；双路并发各 30 帧时，每个文件 147,456,000 字节。实测节点映射：
`/dev/video0` = `vi-output, og02d10 2-0030`（VC1/B），
`/dev/video1` = `vi-output, og02d10 2-0020`（VC0/A）；`/dev/videoN` 编号由
Linux 分配，以节点名 `2-0020`/`2-0030` 为准。板端缺少可选 `v4l2-ctl` 时
`preflight.sh` 给出 WARN、退出码 0，可用其他 V4L2 程序验证。开机服务正常日志
应含两次 `MPQ77240FS ... (readback: 0x0f)`、`nv_max96712 bound to 2-006b`、
`nv_max9295d bound to 2-0040`、两条 `og02d10 sensor 2-0020/2-0030 bound` 和
`done`（`journalctl -u zscamera-og02d10-dual-init.service -b`）。串行器运行地址
`0x40`，两颗 FH833X ISP 地址 `0x20`/`0x30`；单条 GMSL2 链路锁定在 link C /
link-port 2（lock bit `0x4`），4-lane CSI-2 port A（`serial_a`），VC0/VC1。

## 5. 连接与验证

### 5.1 ZSViewer 连接 Thor

Thor 默认地址 `192.168.55.1`（USB/网络按现场实际）：

```bash
zsviewer --src auto --host 192.168.55.1
# 或 AppImage / tar.gz 的可执行文件
```

预期界面出现：

- 彩色：1920×1280，已由板端 VIC 校正（工具不做二次去畸变）；
- 深度：768×512；
- 点云、帧率、时间戳正常刷新。

无界面冒烟（可选）：

```bash
zsviewer-cli --src auto --host 192.168.55.1 --no-gui --snapshot /tmp/zs.png
```

### 5.2 ZSCamera SDK 出流

```bash
sudo fuser -v /dev/video0 /dev/video1 2>/dev/null || echo "camera free"
sudo /opt/zscamera/bin/zscamera_stream --config /opt/zscamera/config/agx_thor.conf
```

预期：打印彩色/深度帧率与深度统计；`Ctrl-C` 退出。

### 5.3 ROS2

```bash
source /opt/ros/jazzy/setup.bash
ros2 topic hz /depth_stream_node/color/image_rect
ros2 topic hz /depth_stream_node/depth/image_raw
```

预期：彩色约 30 Hz，深度约 10 Hz。

### 5.4 四目 ISX031 四路出流

```bash
for i in 0 1 2 3; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1920,height=1536,pixelformat=YUYV \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.yuv" &
done
wait
ls -l /tmp/cam*.yuv
```

预期：四个文件均为 176,947,200 字节，四路图像内容不同。

### 5.5 四目 OG02B10 四路出流

```bash
for i in 0 1 2 3; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1600,height=1301,pixelformat=YUYV \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.yuv" &
done
wait
ls -l /tmp/cam*.yuv
```

预期：四个文件均为 124,896,000 字节，四路图像内容不同。

### 5.6 四目 OG02D10（MAX96717F）四路出流

```bash
for i in 0 1 2 3; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1920,height=1280,pixelformat=YUYV \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.yuv" &
done
wait
ls -l /tmp/cam*.yuv
```

预期：四个文件均为 147,456,000 字节（30 × 4,915,200），四路图像内容不同。
无镜头时画面为均匀灰底，属正常；以节点、格式、帧率和哈希互异判断数据流。

### 5.7 Orin 四目 OG02B10 四路出流

```bash
for i in 0 1 2 3; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1600,height=1301,pixelformat=YUYV \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.yuv" &
done
wait
ls -l /tmp/cam*.yuv
```

预期：四个文件均为 124,896,000 字节（30 × 4,163,200），四路图像内容不同。
节点名应为 `vi-output, og02b10sgl 2-0014/0013/0012/0011`，`/dev/video0..3`
对应 VC3/VC2/VC1/VC0。四路自由运行，不保证跨路曝光同步。

板端缺少可选 `v4l2-ctl` 时，可用下列命令确认节点，并用板端其他 V4L2 采集程序
验证格式与取流：

```bash
for f in /sys/class/video4linux/video*/name; do
    echo "$f: $(cat "$f")"
done
```

### 5.8 Orin 四目 ISX031 四路出流

```bash
for i in 0 1 2 3; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1920,height=1536,pixelformat=YUYV \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.yuv" &
done
wait
ls -l /tmp/cam*.yuv
```

预期：四个文件均为 176,947,200 字节（30 × 5,898,240），四路图像内容不同。
节点名应为 `vi-output, isx031sgl 2-0014/0013/0012/0011`，`/dev/video0..3`
对应 VC3/VC2/VC1/VC0。冷启动或单路首次取流首帧可能为平场，验收/抓图请跳过首帧；
同步为 MAX96712 内部 FSYNC 30 Hz（GPIO ID 8）。

板端缺少可选 `v4l2-ctl` 时，可用下列命令确认节点，并用板端其他 V4L2 采集程序
验证格式与取流：

```bash
for f in /sys/class/video4linux/video*/name; do
    echo "$f: $(cat "$f")"
done
```

### 5.9 Orin 双目 OG02D10 两路出流

```bash
for i in 0 1; do
    v4l2-ctl -d "/dev/video$i" \
        --set-fmt-video=width=1920,height=1280,pixelformat=YUYV \
        --stream-mmap --stream-count=30 --stream-to="/tmp/cam$i.yuv" &
done
wait
ls -l /tmp/cam*.yuv
```

预期：两个文件均为 147,456,000 字节（30 × 4,915,200），两路图像内容不同。
节点名应为 `vi-output, og02d10 2-0030`（`/dev/video0`，VC1/B）和
`vi-output, og02d10 2-0020`（`/dev/video1`，VC0/A）；`/dev/videoN` 编号可能
变化，以节点名为准。实测双路并发各 150 帧均为 150/150、约 29.7 fps，双路
首帧时间戳偏差约 17 µs，取流期间无 VI/CSI 错误；上电前 5 帧可能约 21 fps，
属启动瞬态，验收用连续 150 帧。双路同步由 MAX96712 内部 FSYNC 30 Hz
（GPIO ID 8）提供，双路并发时 dmesg 应有 `deser FSYNC trigger on (2 user(s))`。

板端缺少可选 `v4l2-ctl` 时，可用下列命令确认节点，并用板端其他 V4L2 采集程序
验证格式与取流：

```bash
for f in /sys/class/video4linux/video*/name; do
    echo "$f: $(cat "$f")"
done
```

## 6. 排障

| 现象 | 先检查 | 处理 |
|---|---|---|
| `sha256sum -c` 失败 | 下载是否完整 | 删除重下；不要使用校验失败的包 |
| 运行报架构错误 | `uname -m` | 换 Thor aarch64 包；Orin/x86 包不能混用 |
| 缺 `libnvvpi.so` / `libnvinfer.so` | `dpkg -l libnvvpi4 libnvinfer10` | JetPack 不完整；先修 JetPack，不要手装随机版本 |
| `zscamera_stream` 报 `error while loading shared libraries` | `ldd /opt/zscamera/bin/zscamera_stream` | 确认 JetPack 的 VPI4 / TensorRT / NVJPG 库已安装；`sudo ldconfig` |
| 打不开 `/dev/video0/1` | `fuser -v /dev/video0 /dev/video1` | 相机被占用：用准确 PID 停掉占用进程，或停 systemd 服务 |
| 单路相机停帧 | 服务日志 | 重启采集服务/整机；**不要**重载 serdes 驱动 |
| 四目 ISX031 无 `/dev/video0..3` | 主启动项 overlay | 只保留 ISX031 overlay；重启后执行 `driver/load_modules.sh` |
| 四目 ISX031 只有部分节点 | GMSL 链路/模组供电 | 检查线束和 link lock；**不要**重载 serdes 驱动 |
| 四目 OG02B10 无 `/dev/video0..3` | 主启动项 overlay | 只保留 OG02B10 overlay；重启后执行 `driver/load_modules.sh` |
| 四目 OG02B10 只有部分节点 | GMSL 链路/模组供电 | 检查线束和 link lock；**不要**重载 serdes 驱动 |
| OG02B10 打印 `max96717_read_reg ... reg=0x0000` | 串行器地址回退 | 正常；随后 `set_address` 重映射到 0x43..0x46 |
| Orin 四目 OG02B10 无 `/dev/video0..3` | 主启动项 / 开机服务 | 确认 `DEFAULT max96712` 且 `LABEL max96712` 同时含 `FDT` 和 OG02B10 overlay；查看 `systemctl status zscamera-og02b10-init.service` 与 dmesg |
| Orin 四目 OG02B10 只有部分节点 | GMSL 链路 / 模组供电 | 检查四路 link lock 和 0x70/0x77 回读；**不要**重载 serdes 驱动 |
| Orin 开机服务报 `MPQ77240FS ... did not accept` | i2c-2 / 电源开关 | 检查 `/dev/i2c-2`、`i2ctransfer` 和 0x70/0x77；不要跳过电源开关直接 probe sensor |
| Orin 板端没有 `v4l2-ctl` | 可选工具 | `preflight.sh` 的 1 项 WARN 属正常；可安装 `v4l2-utils` 或用其他 V4L2 程序验证 |
| Orin OG02B10 报 `Invalid module format` | 内核 / L4T 绑定 | 本包绑定内核 `6.8.12-1029-tegra` / L4T R39.2.2；升级后需重编，不要用 `--force` 硬装 |
| Orin OG02B10 四路不同步 | 出流模式 | 模组自由运行，不订阅 FSYNC；需要同步请改用硬件同步模组 |
| Orin 四目 ISX031 无 `/dev/video0..3` | 主启动项 / 开机服务 | 确认 `DEFAULT isx031` 且 `LABEL isx031` 同时含 `FDT` 和 ISX031 overlay；查看 `systemctl status zscamera-isx031-init.service` 与 dmesg |
| Orin 四目 ISX031 只有部分节点 | GMSL 链路 / 模组供电 | 检查四条 link（0x1/0x2/0x4/0x8）和 0x70/0x77 回读；**不要**重载 serdes 驱动 |
| Orin 四目 ISX031 FSYNC/同步异常 | FSYNC 配置 | 确认 dmesg 有 `deser FSYNC period 33333000 ns (833325 xtal cycles), GPIO ID 8`，并发时 trigger 用户数到 4；同步由内部 FSYNC 提供 |
| Orin 四目 ISX031 首帧全灰 / 初期帧率低 | 上电 AE 收敛 | 跳过首帧；并发 150 帧稳态 30 fps（33.333 ms），初期瞬态低于 30 fps 属正常 |
| Orin 四目 ISX031 报 `Invalid module format` | 内核 / L4T 绑定 | 本包绑定内核 `6.8.12-1029-tegra` / L4T R39.2.2；升级后需重编，不要用 `--force` 硬装 |
| 四目 OG02D10 无 `/dev/video0..3` | 主启动项 overlay | 只保留 OG02D10 四目 overlay；重启后执行 `driver/load_modules.sh` |
| 四目 OG02D10 只有部分节点 | GMSL 链路/模组供电 | 检查线束和 link lock；**不要**重载 serdes 驱动 |
| OG02D10 报 `disagrees about version of symbol serdes_` | 模块是否同批 | 用本包 `driver/install.sh` 四件一起重装后重启 |
| OG02D10 `v4l2-ctl` 报 `File name too long` | 驱动二进制 | 使用本包 `og02d10sgl` 短名驱动；不要装长名旧构建 |
| OG02D10 四路不同步 | 出流模式 | 模组自由运行，本包不订阅 FSYNC；需要同步请改用外部触发模组 |
| Orin 双目 OG02D10 无 `/dev/video0/1` | 主启动项 / 开机服务 | 确认 `DEFAULT og02d10dual` 且 `LABEL og02d10dual` 同时含 `FDT` 和双目 OG02D10 overlay；查看 `systemctl status zscamera-og02d10-dual-init.service` 与 dmesg |
| Orin 双目 OG02D10 只有 1 路节点 | GMSL 链路 / 模组供电 | 检查单条 link 是否锁定 link C / link-port 2（`link 0x4 locked`）、0x70/0x77 回读和外部 12V；**不要**重载 serdes 驱动 |
| Orin 双目 OG02D10 FSYNC/同步异常 | FSYNC 配置 | 确认 dmesg 有 `deser FSYNC period 33333000 ns (833325 xtal cycles), GPIO ID 8`，并发时 trigger 用户数到 2；同步由内部 FSYNC 提供 |
| Orin 双目 OG02D10 外部 12V 重新上电后停帧 | MPQ77240FS 复位 | 0x70/0x77 回到 `0x00`；重新执行 `/usr/local/sbin/zscamera-og02d10-dual-init.sh` 或整机重启恢复，不要重载 serdes 驱动 |
| Orin 适配器 19V 供电不亮 / 无节点 | MPQ77240FS OVP | 19V 触发约 17V 输入过压保护关断 PoC；外部供电必须用 12V |
| Orin 双目 OG02D10 初期帧率低 / `debugfs` 日志 | 上电瞬态 / 已知无害日志 | 前 5 帧约 21 fps，连续 150 帧稳态 29.7 fps；`debugfs: Directory 'og02d10_a' ... already present!` 属正常 |
| Orin 双目 OG02D10 节点顺序与预期相反 | Linux 节点分配 | 实测 video0=`2-0030`（VC1/B）、video1=`2-0020`（VC0/A）；以节点名为准 |
| Orin 双目 OG02D10 报 `Invalid module format` | 内核 / L4T 绑定 | 本包绑定内核 `6.8.12-1029-tegra` / L4T R39.2.2；升级后需重编，不要用 `--force` 硬装 |
| 双目/四目 OG02D10、ISX031、OG02B10 同时启用 | extlinux `OVERLAYS` | 共用所在板 MAX96712 `0x6b`（Thor I2C12 / Orin i2c-2），必须按启动项选一种 |
| TensorRT engine 反序列化失败 | engine 来源 | 必须用 Thor + TensorRT 10.16 的 engine；Orin engine 不可用 |
| 深度全 0 / 尺度不对 | META `calibration.valid` | 未标定模组会以 `calibration.valid=false` 出流且深度无效；给本模组 UVC1 Flash 写入标定，不要借用别的模组 JSON |
| `calibration.valid=false` | 模组 Flash 记录 | 按包内 `docs/calibration.md` 写入本模组标定；未标定不影响彩色出流 |
| ZSViewer 黑屏/图像不动 | 板端是否出流 | 先看板端帧计数/ROS 话题；不要为此改板端 VPI 后端 |
| ZSViewer 连不上 | IP/端口 | 默认 UVDP TCP 9600；确认板和上位机同网段、防火墙放行 |
| 深度值像“米”但差 10 倍 | 单位 | `F32_DISPARITY` 是像素视差；`z = fx * baseline / disparity` |

## 7. 版本与兼容

| 组件 | 版本 |
|---|---|
| Thor 交付包 | JetPack 7.0 / L4T R39.2.1 / TensorRT 10.16 / VPI 4.1.4 |
| ZSCamera SDK | 1.0.4（runtime / dev / tools，AGX Thor） |
| 四目 ISX031 驱动 | 首版 2026-11-18（内核 `6.8.12-1021-tegra`） |
| 四目 OG02B10 驱动 | 首版 2026-11-19（内核 `6.8.12-1021-tegra`） |
| Orin 四目 OG02B10 驱动 | 首版 2026-12-29（L4T R39.2.2，内核 `6.8.12-1029-tegra`） |
| Orin 四目 ISX031 驱动 | 首版 2026-12-29（L4T R39.2.2，内核 `6.8.12-1029-tegra`） |
| Orin 双目 OG02D10 驱动 | 首版 2026-12-30（L4T R39.2.2，内核 `6.8.12-1029-tegra`，2×1920×1280） |
| 四目 OG02D10 驱动 | 首版 2026-11-19（内核 `6.8.12-1021-tegra`，MAX96712 + MAX96717F） |
| ZSViewer | 2.1.4 |
| UVDP | v2（TCP 9600） |

升级 JetPack 后，`.ko`、TensorRT engine、SDK 二进制都要重新出对应版本；
不要只升级系统而保留旧驱动/engine。

## 8. 机器可读清单

- `delivery-manifest.json`：包名、平台、下载地址、SHA256、安装入口。
- [ZSCamera_sdk](https://github.com/zsibot-camera/ZSCamera_sdk)：统一 SDK 的包清单、校验和、安装与标定文档。
- `Jetson AGX Thor Devkit/GMSL/双目og02d10/README.md`：驱动 + SDK + ROS2 完整流程。
- `Jetson AGX Thor Devkit/GMSL/单目isx031/README.md`：四目 ISX031 驱动安装与出流。
- `Jetson AGX Thor Devkit/GMSL/单目isx031/docs/VERIFICATION.md`：四目 ISX031 上板验证记录。
- `Jetson AGX Thor Devkit/GMSL/单目og02b10/README.md`：四目 OG02B10 驱动安装与出流。
- `Jetson AGX Thor Devkit/GMSL/单目og02b10/docs/VERIFICATION.md`：四目 OG02B10 上板验证记录。
- `Jetson AGX Thor Devkit/GMSL/单目og02d10/README.md`：四目 OG02D10（MAX96717F）驱动安装与出流。
- `Jetson AGX Thor Devkit/GMSL/单目og02d10/docs/VERIFICATION.md`：四目 OG02D10 上板验证记录。
- `Jetson AGX Orin Devkit/GMSL/单目og02b10/README.md`：Orin 四目 OG02B10 驱动安装与出流。
- `Jetson AGX Orin Devkit/GMSL/单目og02b10/driver/README.md`：Orin 四目 OG02B10 安装细节与排障。
- `Jetson AGX Orin Devkit/GMSL/单目og02b10/docs/VERSION.md`：Orin 四目 OG02B10 版本矩阵与兼容性。
- `Jetson AGX Orin Devkit/GMSL/单目og02b10/docs/VERIFICATION.md`：Orin 四目 OG02B10 上板验证记录。
- `Jetson AGX Orin Devkit/GMSL/单目isx031/README.md`：Orin 四目 ISX031 驱动安装与出流。
- `Jetson AGX Orin Devkit/GMSL/单目isx031/driver/README.md`：Orin 四目 ISX031 安装细节与排障。
- `Jetson AGX Orin Devkit/GMSL/单目isx031/docs/VERSION.md`：Orin 四目 ISX031 版本矩阵与兼容性。
- `Jetson AGX Orin Devkit/GMSL/单目isx031/docs/VERIFICATION.md`：Orin 四目 ISX031 上板验证记录。
- `Jetson AGX Orin Devkit/GMSL/双目og02d10/README.md`：Orin 双目 OG02D10 驱动安装与出流。
- `Jetson AGX Orin Devkit/GMSL/双目og02d10/driver/README.md`：Orin 双目 OG02D10 安装细节与排障。
- `Jetson AGX Orin Devkit/GMSL/双目og02d10/docs/VERSION.md`：Orin 双目 OG02D10 版本矩阵与兼容性。
- `Jetson AGX Orin Devkit/GMSL/双目og02d10/docs/VERIFICATION.md`：Orin 双目 OG02D10 上板验证记录。
- ZSViewer 的机器可读说明与 `install.sh` 在独立仓库
  [ZSViewer-delivery](https://github.com/zsibot-camera/ZSViewer-delivery)。
