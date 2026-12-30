# NVIDIA Jetson 相机驱动

智身科技（GENISOM AI）视觉传感器团队面向 NVIDIA Jetson 平台的相机驱动、SDK 与
上位机工具发布仓库。

> 客户侧 AI 助手：直接阅读 [README-AI.md](README-AI.md)，按里面的命令校验并一键安装。
> 人类用户按下面的“交付包下载 / 快速开始”操作即可。

## 交付包下载

> 统一 SDK 已发布：**[ZSCamera SDK 1.0.4](https://github.com/zsibot-camera/ZSCamera_sdk/releases/tag/v1.0.4)**，
> 覆盖 RV1126B / Orin NX / AGX Thor（dev / runtime / tools）。本版发布 host / AGX Thor 包；
> Orin NX 生产包待板端构建验收后补发，当前继续使用 v1.0.1。Thor 新项目统一使用该 SDK。

| 交付物 | 下载 | 适用 |
| --- | --- | --- |
| ZSCamera SDK 1.0.4（统一 SDK） | [ZSCamera_sdk Releases](https://github.com/zsibot-camera/ZSCamera_sdk/releases/tag/v1.0.4) | RV1126B / Orin NX / AGX Thor 板端 C++ 集成与部署（本版 host / AGX Thor） |
| ZSViewer 2.1.4 | [ZSViewer 独立交付仓库](https://github.com/zsibot-camera/ZSViewer-delivery/releases/tag/v2.1.4) | Linux / Windows 上位机 |
| 驱动 + SDK + ROS2 | [双目 OG02D10 交付包](Jetson%20AGX%20Thor%20Devkit/GMSL/双目og02d10/) | Thor 板端完整链路 |
| 四目 ISX031 驱动 | [四目 ISX031 驱动包](Jetson%20AGX%20Thor%20Devkit/GMSL/单目isx031/) | Thor 板端四路彩色出流 |
| 四目 OG02B10 驱动 | [四目 OG02B10 驱动包](Jetson%20AGX%20Thor%20Devkit/GMSL/单目og02b10/) | Thor 板端四路彩色出流 |
| 四目 OG02D10 驱动 | [四目 OG02D10 驱动包](Jetson%20AGX%20Thor%20Devkit/GMSL/单目og02d10/) | Thor 板端四路彩色出流 |
| Orin 四目 OG02B10 驱动 | [Orin 四目 OG02B10 驱动包](Jetson%20AGX%20Orin%20Devkit/GMSL/单目og02b10/) | AGX Orin 板端四路彩色出流（L4T R39.2.2） |
| Orin 四目 ISX031 驱动 | [Orin 四目 ISX031 驱动包](Jetson%20AGX%20Orin%20Devkit/GMSL/单目isx031/) | AGX Orin 板端四路彩色出流（L4T R39.2.2，FSYNC 同步） |
| Orin 双目 OG02D10 驱动 | [Orin 双目 OG02D10 驱动包](Jetson%20AGX%20Orin%20Devkit/GMSL/双目og02d10/) | AGX Orin 板端双目彩色出流（L4T R39.2.2，2×1920×1280，FSYNC 同步） |

每个 Release 附带 `SHA256SUMS`；仓库内驱动目录附带 `checksums.txt`，用法相同。
下载后先校验：

```bash
sha256sum -c SHA256SUMS --ignore-missing
```

## 内容

| 平台 | 接口 | 相机模组 | 说明 |
| --- | --- | --- | --- |
| Jetson AGX Thor Devkit | GMSL | 双目 OG02D10 | [深度相机交付包](Jetson%20AGX%20Thor%20Devkit/GMSL/双目og02d10/) |
| Jetson AGX Thor Devkit | GMSL | 四目 ISX031 | [四路彩色驱动包](Jetson%20AGX%20Thor%20Devkit/GMSL/单目isx031/) |
| Jetson AGX Thor Devkit | GMSL | 四目 OG02B10 | [四路彩色驱动包](Jetson%20AGX%20Thor%20Devkit/GMSL/单目og02b10/) |
| Jetson AGX Thor Devkit | GMSL | 四目 OG02D10（MAX96717F） | [四路彩色驱动包](Jetson%20AGX%20Thor%20Devkit/GMSL/单目og02d10/) |
| Jetson AGX Orin Devkit | GMSL | 四目 OG02B10 | [四路彩色驱动包](Jetson%20AGX%20Orin%20Devkit/GMSL/单目og02b10/) |
| Jetson AGX Orin Devkit | GMSL | 四目 ISX031 | [四路彩色驱动包](Jetson%20AGX%20Orin%20Devkit/GMSL/单目isx031/) |
| Jetson AGX Orin Devkit | GMSL | 双目 OG02D10 | [双目彩色驱动包](Jetson%20AGX%20Orin%20Devkit/GMSL/双目og02d10/) |
| 上位机 Linux / Windows | — | 通用 | [ZSViewer](https://github.com/zsibot-camera/ZSViewer-delivery) RGB-D 查看 / 点云 / 抓图 / 录像（独立仓库） |
| Thor 板端 | — | 通用 | ZSCamera SDK 1.0.4（统一 SDK） |

其他平台与模组目录（RLINK）暂未发布。

## 交付形式

以二进制交付为主：内核驱动（`.ko` / `.dtbo`）、安装脚本、预编译 SDK（头文件 + 动态库 +
TensorRT engine）、ROS2 节点，不包含算法与 C++ 源码。相机驱动按模组/拓扑独立交付；
四目 ISX031 / OG02B10 / OG02D10 为纯驱动包（Orin OG02B10/ISX031 及双目 OG02D10 含开机初始化服务），不含 SDK、ROS2、深度或标定。上位机 ZSViewer 在独立的
[ZSViewer-delivery](https://github.com/zsibot-camera/ZSViewer-delivery) 仓库交付。

---

## 快速开始：Thor GMSL 双目 OG02D10

以下流程在 Jetson AGX Thor Devkit（P4071 + P3834-0008）上实测通过。

### 0. 系统要求

| 项 | 版本 |
|---|---|
| 平台 | Jetson AGX Thor Devkit（P4071 + P3834-0008） |
| JetPack | 7.0（L4T **R39.2.1**） |
| 内核 | 6.8.12-1021-tegra |
| ROS2 | **Jazzy**（Ubuntu 24.04 Noble） |
| VPI | 4.1.4（`/opt/nvidia/vpi4`，JetPack 自带） |
| TensorRT | 10.16.2（JetPack 自带） |
| CUDA | 13.2（JetPack 自带） |
| OpenCV | 4.8（`libopencv_core.so.408`） |

> 版本不匹配会导致 `.ko` 拒载或 TensorRT engine 反序列化失败。逐项版本矩阵见
> [`docs/VERSION.md`](Jetson%20AGX%20Thor%20Devkit/GMSL/双目og02d10/docs/VERSION.md)。

ROS2 Jazzy 未安装时，按官方文档安装：

<https://docs.ros.org/en/jazzy/Installation.html>

### 1. 获取代码

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/双目og02d10"
```

整个 `双目og02d10/` 目录可以放在任意路径，启动脚本会自动处理配置里的绝对路径。

### 2. 环境预检

```bash
chmod +x start_depth_ros.sh preflight.sh
./preflight.sh
```

预检会检查内核、L4T、ROS2、VPI、TensorRT、CUDA、OpenCV、交付包完整性与相机设备。
安装驱动前 `/dev/video0`、`/dev/video1` 不存在属于正常情况，只报 WARN。

### 3. 安装相机驱动

```bash
cd driver
sudo ./install.sh --check   # 只检查，不落盘
sudo ./install.sh           # 安装 4 个 .ko + dtbo，并更新 extlinux OVERLAYS
sudo reboot
```

重启后加载模块并确认设备节点：

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/双目og02d10/driver"
sudo ./load_modules.sh
ls -l /dev/video0 /dev/video1
```

应看到 `/dev/video0`（12-0030，VC1）与 `/dev/video1`（12-0020，VC0）。详见
[`driver/README.md`](Jetson%20AGX%20Thor%20Devkit/GMSL/双目og02d10/driver/README.md)。

### 4. 放入本模组的标定文件

`sdk/config/stereo_calibration.json` 是**按相机模组个体标定**的，随货提供。
拿到本模组对应的标定文件后覆盖默认文件：

```bash
cp <本模组标定>/stereo_calibration.json sdk/config/stereo_calibration.json
```

用错标定也能出深度图，但测距精度不保证。

### 5. 启动 ROS2 深度节点

```bash
# 相机是独占设备，先确认没有 uvdp_streamer / ZSViewer / demo 等进程占用
sudo fuser -v /dev/video0 /dev/video1

./start_depth_ros.sh
```

`start_depth_ros.sh` 会：

1. 按当前目录生成一份临时配置，把 `rectify.calibration_file` 与 `model.engine`
   改写到交付包内的实际路径（不再依赖 `/home/nvidia/depth_sdk`）；
2. 设置 `DEPTH_SDK_CONFIG` 与 `LD_LIBRARY_PATH`；
3. source ROS2 Jazzy 与预编译节点的 `setup.bash`，再启动 `depth_stream.launch.py`。

也可以用 `DEPTH_SDK_CONFIG=/path/to/your.conf ./start_depth_ros.sh` 指定自己的配置
（此时不再自动改写）。

### 6. 验证

```bash
# 深度 10 fps、校正彩色 30 fps
ros2 topic hz /depth_stream_node/depth/image_raw
ros2 topic hz /depth_stream_node/color/image_rect

# 内参（校正域，fx 取 K[0]）
ros2 topic echo /depth_stream_node/depth/camera_info --once

# 时间戳（单调、与系统时钟同域）
ros2 topic echo /depth_stream_node/depth/image_raw --once --field header.stamp
```

节点发布的话题：

| 话题 | 类型 | 格式 | 帧率 |
|---|---|---|---|
| `~/color/image_raw` | `sensor_msgs/Image` | rgb8 1920×1280 | 30 fps |
| `~/color/right/image_raw` | `sensor_msgs/Image` | rgb8 1920×1280 | 30 fps |
| `~/color/image_rect` | `sensor_msgs/Image` | rgb8 768×512（已校正） | 30 fps |
| `~/color/right/image_rect` | `sensor_msgs/Image` | rgb8 768×512（已校正） | 30 fps |
| `~/depth/image_raw` | `sensor_msgs/Image` | **32FC1 768×512 视差** | 10 fps |
| `~/color/camera_info` | `sensor_msgs/CameraInfo` | 1920×1280 源内参 | 30 fps |
| `~/depth/camera_info` | `sensor_msgs/CameraInfo` | 768×512 校正内参 | 10 fps |
| `~/color_rect/camera_info` | `sensor_msgs/CameraInfo` | 768×512 校正内参 | 30 fps |
| `~/color/right_rect/camera_info` | `sensor_msgs/CameraInfo` | 768×512 校正内参 | 30 fps |

`~/` 即 `/depth_stream_node/`。所有图像话题使用 `SensorDataQoS`（Best Effort、
Volatile、KeepLast depth=1），订阅端处理慢时会丢帧。

### 7. 深度数据语义

默认输出 `32FC1`，每个像素是**原始视差（像素）**，不是米：

```
z[m] = fx * baseline / disparity
```

- `fx`：`/depth_stream_node/depth/camera_info` 的 `K[0]`（当前配置 203.03）
- `baseline`：0.05955 m，写在 `sdk/config/depth_sdk_vpi.conf` 的 `calib.baseline_m`
- 无效值/无穷远通常为 0 或负值

需要 SDK 直接输出毫米深度（`16UC1`）时，把
`ros2/install/depth_sdk_ros/share/depth_sdk_ros/config/params.yaml` 里的
`depth_encoding` 改为 `16UC1`。

### 8. 在 C++ 程序中集成 SDK

```cmake
find_package(depth_sdk REQUIRED)
target_link_libraries(your_target PRIVATE depth_sdk::depth_sdk)
```

```bash
cmake -S . -B build -DCMAKE_PREFIX_PATH=/path/to/双目og02d10/sdk
```

运行时让动态库可被找到：

```bash
export LD_LIBRARY_PATH=/path/to/双目og02d10/sdk/lib:$LD_LIBRARY_PATH
```

完整说明见 [`sdk/README.md`](Jetson%20AGX%20Thor%20Devkit/GMSL/双目og02d10/sdk/README.md)
与 [`ros2/README.md`](Jetson%20AGX%20Thor%20Devkit/GMSL/双目og02d10/ros2/README.md)。

---

## 快速开始：Thor GMSL 四目 ISX031（彩色）

四路 1920×1536 YUYV422，30 fps，同时出流；同步由 MAX96712 内部 FSYNC 产生，
不需要外部触发引脚。本包只提供驱动，不含 SDK、ROS2、深度或标定。

### 0. 系统要求

| 项 | 版本 |
|---|---|
| 平台 | Jetson AGX Thor Devkit（P4071 + P3834-0008） |
| JetPack | 7.0（L4T R39.2.1） |
| 内核 | 6.8.12-1021-tegra |
| 拓扑 | 1× MAX96712 + 4× MAX96717 + 4× ISX031 |

### 1. 获取与预检

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/单目isx031"
./preflight.sh
./driver/install.sh --check
```

### 2. 安装

```bash
sudo ./driver/install.sh
sudo reboot
```

安装脚本会备份原文件，并且只把主启动项 `OVERLAYS` 里的 OG02D10/OG02B10
相机 overlay 替换成 ISX031。**不要同时启用多种相机 overlay**，它们共用
MAX96712（0x6b / I2C12）。

### 3. 加载与验证

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/单目isx031"
sudo ./driver/load_modules.sh
for d in /dev/video0 /dev/video1 /dev/video2 /dev/video3; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

四路都应为 1920×1536、YUYV，每帧 5,898,240 字节。四路并发采集示例见
[四目 ISX031 README](Jetson%20AGX%20Thor%20Devkit/GMSL/单目isx031/README.md)。

### 4. 节点映射与同步

实测：video0→vc3→D，video1→vc2→C，video2→vc1→B，video3→vc0→A。
`/dev/videoN` 编号由 Linux 分配，换载板后以 `media-ctl -p` 或 dmesg 的
`vc=N` 为准。

同步为解串器内部 FSYNC 30 Hz（GPIO ID 8）→ GMSL2 backchannel →
MAX96717 MFP8 → ISX031；串行器引脚不改。验证数据：四路各 240 帧
29.99–30.00 fps；四路并发 90 帧/路；两两时间戳差中位 4–11 µs、
最大 42 µs；80/80 压力测试通过。

### 5. 回滚

```bash
sudo ./driver/uninstall.sh
sudo reboot
```

详见 [driver/README.md](Jetson%20AGX%20Thor%20Devkit/GMSL/单目isx031/driver/README.md)。

---

## 快速开始：Thor GMSL 四目 OG02B10（彩色）

四路 1600×1301 YUYV422，30 fps，同时出流；同步由 MAX96712 内部 FSYNC 产生，
不需要外部触发引脚。本包只提供驱动，不含 SDK、ROS2、深度或标定。

### 0. 系统要求

| 项 | 版本 |
|---|---|
| 平台 | Jetson AGX Thor Devkit（P4071 + P3834-0008） |
| JetPack | 7.2.1（L4T R39.2.1） |
| 内核 | 6.8.12-1021-tegra |
| 拓扑 | 1× MAX96712 + 4× MAX96717 + 4× OG02B10 |

### 1. 获取与预检

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/单目og02b10"
./preflight.sh
./driver/install.sh --check
```

### 2. 安装

```bash
sudo ./driver/install.sh
sudo reboot
```

安装脚本会备份原文件，并且只把主启动项 `OVERLAYS` 里的 ISX031/OG02D10
相机 overlay 替换成 OG02B10。**不要同时启用多种相机 overlay**，它们共用
MAX96712（0x6b / I2C12）。

### 3. 加载与验证

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/单目og02b10"
sudo ./driver/load_modules.sh
for d in /dev/video0 /dev/video1 /dev/video2 /dev/video3; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

四路都应为 1600×1301、YUYV，每帧 4,163,200 字节。四路并发采集示例见
[四目 OG02B10 README](Jetson%20AGX%20Thor%20Devkit/GMSL/单目og02b10/README.md)。

### 4. 节点映射与同步

实测：video0→vc3→D，video1→vc2→C，video2→vc1→B，video3→vc0→A。
`/dev/videoN` 编号由 Linux 分配，换载板后以 `media-ctl -p` 或 dmesg 的
`vc=N` 为准。

同步为解串器内部 FSYNC 30 Hz（GPIO ID 8）→ GMSL2 backchannel →
MAX96717 MFP7 → OG02B10；串行器 MFP5 复位，驱动不写 sensor 寄存器。
验证数据：四路各 300 帧 / 9.967 s 与 1800 帧 / 59.968 s 均为 30.00 fps；
两两时间戳差中位 3–9 µs、最大 10 µs；四路逐帧 spread 中位 9 µs、
p95/max 10 µs。

### 5. 回滚

```bash
sudo ./driver/uninstall.sh
sudo reboot
```

详见 [driver/README.md](Jetson%20AGX%20Thor%20Devkit/GMSL/单目og02b10/driver/README.md)。

---

## 快速开始：Thor GMSL 四目 OG02D10（彩色）

四路 1920×1280 YUYV422，30 fps，同时出流；OG02D10 模组自由运行，不订阅 FSYNC，
不需要外部触发引脚，四路之间**不保证曝光同步**。本包只提供驱动，不含 SDK、ROS2、
深度或标定。

> 本包与“双目 OG02D10”是两套独立驱动。它自带新版 `serdes_core`、`nv_max96712`、
> `nv_max96717`，四个模块必须同批安装；与仓库中其他相机包的旧构建 `.ko` 混用会
> 报符号 CRC 不一致。切换相机拓扑时先用本包 `driver/uninstall.sh` 回滚并重启。

### 0. 系统要求

| 项 | 版本 |
|---|---|
| 平台 | Jetson AGX Thor Devkit（P4071 + P3834-0008） |
| JetPack | 7.2.1（L4T R39.2.1） |
| 内核 | 6.8.12-1021-tegra |
| 拓扑 | 1× MAX96712 + 4× MAX96717F + 4× OG02D10 |

### 1. 获取与预检

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/单目og02d10"
./preflight.sh
./driver/install.sh --check
```

### 2. 安装

```bash
sudo ./driver/install.sh
sudo reboot
```

安装脚本会备份原文件和启动项，并且只把主启动项 `OVERLAYS` 里的
ISX031 / 双目 OG02D10 / OG02B10 相机 overlay 替换成本包 overlay。
**不要同时启用多种相机 overlay**，它们共用 MAX96712（0x6b / I2C12）。

### 3. 加载与验证

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Thor Devkit/GMSL/单目og02d10"
sudo ./driver/load_modules.sh
for d in /dev/video0 /dev/video1 /dev/video2 /dev/video3; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

四路都应为 1920×1280、YUYV，每帧 4,915,200 字节（30 帧 147,456,000 字节）。
四路并发 300 帧实测 10.101 s，即 29.70 fps/路。四路并发采集示例见
[四目 OG02D10 README](Jetson%20AGX%20Thor%20Devkit/GMSL/单目og02d10/README.md)。

### 4. 节点映射与出流模式

实测：video0→vc2→C（12-0013），video1→vc1→B（12-0012），
video2→vc0→A（12-0011），video3→vc3→D（12-0014）。
`/dev/videoN` 编号由 Linux 分配，换载板后以 `media-ctl -p` 或 dmesg 的
`vc=N` 为准。

OG02D10 为自由运行模组：dmesg 只有 MAX96712 内部 FSYNC 发生器初始化，
没有 `deser FSYNC trigger on` / MFP7 触发配置。四路时间戳相互独立，不宣称
路间同步指标。节点名使用短名 `og02d10sgl`，避免 Tegra VI 的 32 字节
`v4l2_capability.card` 限制（否则 `v4l2-ctl` 报 `File name too long`）。

### 5. 回滚

```bash
sudo ./driver/uninstall.sh
sudo reboot
```

回滚会一并恢复安装前的 `serdes_core` / `nv_max96712` / `nv_max96717`，
使旧相机包重新可用。详见
[driver/README.md](Jetson%20AGX%20Thor%20Devkit/GMSL/单目og02d10/driver/README.md)。

---

## 快速开始：Orin GMSL 四目 OG02B10（彩色）

Jetson AGX Orin Devkit 上四路 1600×1301 YUYV422，约 30 fps，同时出流。
OG02B10 模组**自由运行**，不订阅 FSYNC，**不保证跨路曝光同步**。本包只提供
驱动和开机初始化服务，不含 SDK、ROS2、深度或标定。

> 本包自带 `serdes_core`、`nv_max96712`、`nv_max96717`、`nv_og02b10_single`
> 四个模块，必须同批安装。内核、L4T 或载板变化后，需要按目标版本的 Orin L4T
> 源码树重新编译，不能直接复用本包，也不能与 Thor 的 `.ko`/dtbo 混用。

### 0. 系统要求

| 项 | 版本 |
|---|---|
| 平台 | Jetson AGX Orin Devkit（P3737 A05 + P3701-0005） |
| JetPack / L4T | L4T **R39.2.2**（`nvidia-l4t-core 39.2.2-20261112230500`） |
| 内核 | 6.8.12-1029-tegra |
| 拓扑 | 1× MAX96712 + 4× MAX96717F + 4× OG02B10 |
| 初始化 | 开机服务向 i2c-2 的 MPQ77240FS `0x70/0x77` 写 `0x01=0x0F`；CAM1_RST/CAM1_PWDN 由 overlay/驱动控制 |

### 1. 获取与预检

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Orin Devkit/GMSL/单目og02b10"
./preflight.sh
./driver/install.sh --check
```

### 2. 安装

```bash
sudo ./driver/install.sh
sudo reboot
```

安装脚本会备份原文件和 `extlinux.conf`，安装 4 个 `.ko`、dtbo、开机初始化服务
和 modprobe 黑名单，并在 `DEFAULT max96712` 启动项中写入匹配本板的 `FDT` 与
OG02B10 overlay；`LABEL primary` 保持可回退。**不要同时启用 OG02D10 / ISX031 /
MAX96712 等共用 MAX96712 `0x6b` 的相机 overlay**，一个启动周期只保留一种拓扑。

### 3. 加载与验证

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Orin Devkit/GMSL/单目og02b10"
sudo ./driver/load_modules.sh
for d in /dev/video0 /dev/video1 /dev/video2 /dev/video3; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

四路都应为 1600×1301、YUYV，每帧 4,163,200 字节；节点名形如
`vi-output, og02b10sgl 2-0014`。开机服务可用
`systemctl status zscamera-og02b10-init.service` 与
`journalctl -u zscamera-og02b10-init.service -b` 检查，正常应看到 0x70/0x77
回读 `0x0f`、`nv_max96712 bound to 2-006b` 和 `done`。测试板未安装
`v4l2-ctl` 时 `preflight.sh` 会给出 WARN，可用其他 V4L2 采集程序验证。
四路并发采集示例见
[Orin 四目 OG02B10 README](Jetson%20AGX%20Orin%20Devkit/GMSL/单目og02b10/README.md)。

### 4. 节点映射与出流模式

实测：video0→2-0014→vc3→D，video1→2-0013→vc2→C，video2→2-0012→vc1→B，
video3→2-0011→vc0→A。`/dev/videoN` 编号由 Linux 分配，换载板后以 dmesg 的
`og02b10_single 2-001x: ... probe end` 或 `vc=N` 为准。

OG02B10 为自由运行模组：驱动只管理 GMSL 链路、地址翻译、寄存器初始化表合流和
V4L2 输出，不订阅 FSYNC，四路时间戳相互独立，不宣称路间同步指标。节点短名
`og02b10sgl` 用于避免 Tegra VI 的 32 字节 `v4l2_capability.card` 限制。

### 5. 回滚

```bash
sudo ./driver/uninstall.sh
sudo reboot
```

回滚优先恢复安装前快照（含原模块、dtbo、`extlinux.conf` 和开机初始化文件），
停用并移除开机服务，清理 OG02B10 overlay；不会 `rmmod`/重载 `nv_max96712`、
`nv_max9295d` 或执行 sysfs unbind/rebind。详见
[driver/README.md](Jetson%20AGX%20Orin%20Devkit/GMSL/单目og02b10/driver/README.md)。

---

## 快速开始：Orin GMSL 四目 ISX031（彩色）

Jetson AGX Orin Devkit 上四路 1920×1536 YUYV422，约 30 fps，同时出流。
同步由 MAX96712 内部 FSYNC 30 Hz（GPIO ID 8）经 GMSL2 backchannel 到串行器
MFP8 产生，**不需要外部触发引脚**。本包只提供驱动和开机初始化服务，不含 SDK、
ROS2、深度或标定。

> 本包自带 `serdes_core`、`nv_max96712`、`nv_max96717`、`nv_isx031_single`
> 四个模块，必须同批安装。内核、L4T 或载板变化后，需要按目标版本的 Orin L4T
> 源码树重新编译，不能直接复用本包，也不能与 Thor 的 `.ko`/dtbo 混用。

### 0. 系统要求

| 项 | 版本 |
|---|---|
| 平台 | Jetson AGX Orin Devkit（P3737 A05 + P3701-0005） |
| JetPack / L4T | L4T **R39.2.2**（`nvidia-l4t-core 39.2.2-20261112230500`） |
| 内核 | 6.8.12-1029-tegra |
| 拓扑 | 1× MAX96712 + 4× MAX96717 + 4× ISX031 |
| 初始化 | 开机服务向 i2c-2 的 MPQ77240FS `0x70/0x77` 写 `0x01=0x0F`；CAM1_RST/CAM1_PWDN 由 overlay/驱动控制 |

### 1. 获取与预检

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Orin Devkit/GMSL/单目isx031"
./preflight.sh
./driver/install.sh --check
```

### 2. 安装

```bash
sudo ./driver/install.sh
sudo reboot
```

安装脚本会备份原文件和 `extlinux.conf`，安装 4 个 `.ko`、dtbo、开机初始化服务
和 modprobe 黑名单，并在 `DEFAULT isx031` 启动项中写入匹配本板的 `FDT` 与
ISX031 overlay；原有 `LABEL max96712`（OG02B10）和 `LABEL primary` 保持可回退。
**不要同时启用 OG02B10 / OG02D10 / MAX96712 等共用 MAX96712 `0x6b` 的相机
overlay**，一个启动周期只保留一种拓扑；若此前装过其他 Orin 相机包，建议先执行
其 `uninstall.sh` 并重启。

### 3. 加载与验证

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Orin Devkit/GMSL/单目isx031"
sudo ./driver/load_modules.sh
for d in /dev/video0 /dev/video1 /dev/video2 /dev/video3; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

四路都应为 1920×1536、YUYV，每帧 5,898,240 字节；30 帧 176,947,200 字节；
节点名形如 `vi-output, isx031sgl 2-0014`。开机服务可用
`systemctl status zscamera-isx031-init.service` 与
`journalctl -u zscamera-isx031-init.service -b` 检查，正常应看到 0x70/0x77
回读 `0x0f`、`nv_max96712 bound to 2-006b`、四条 `isx031 sensor 2-001x bound`
和 `done`。测试板未安装 `v4l2-ctl` 时 `preflight.sh` 会给出 WARN，可用其他
V4L2 采集程序验证。四路并发采集示例见
[Orin 四目 ISX031 README](Jetson%20AGX%20Orin%20Devkit/GMSL/单目isx031/README.md)。

### 4. 节点映射与同步

实测：video0→2-0014→vc3→D，video1→2-0013→vc2→C，video2→2-0012→vc1→B，
video3→2-0011→vc0→A。`/dev/videoN` 编号由 Linux 分配，换载板后以 dmesg 的
`isx031_single 2-001x: ... probe end` 或 `vc=N` 为准。串行器上电地址 0x40，
运行地址 0x41..0x44；sensor 真实地址 0x1a，通过 `0x11..0x14` 代理访问。

同步为解串器内部 FSYNC 30 Hz（GPIO ID 8）→ GMSL2 backchannel → MAX96717
MFP8 → ISX031；模组保持 `SG_MODE=1`，串行器引脚不改。验证数据：四路各 150 帧
全部完成（150/150），5.047 s 即 29.7 fps，稳态帧间隔 33.333 ms，四路首帧
时间戳偏差约 15 µs 以内；取流期间无 VI/CSI 错误。

### 5. 回滚

```bash
sudo ./driver/uninstall.sh
sudo reboot
```

回滚优先恢复安装前快照（含原模块、dtbo、`extlinux.conf` 和开机初始化文件），
停用并移除开机服务，清理 ISX031 overlay；不会 `rmmod`/重载 `nv_max96712`、
`nv_max9295d` 或执行 sysfs unbind/rebind。详见
[driver/README.md](Jetson%20AGX%20Orin%20Devkit/GMSL/单目isx031/driver/README.md)。

---

## 快速开始：Orin GMSL 双目 OG02D10（彩色）

Jetson AGX Orin Devkit 上两路 1920×1280 YUYV422，约 30 fps（150 帧连续实测
29.7 fps）。同步由 MAX96712 内部 FSYNC 30 Hz（25 MHz 晶振，GPIO ID 8）经
GMSL2 backchannel 到 MAX9295D MFP3（两颗 FH833X ISP 共享 FSIN）产生，
**不需要外部触发引脚**。本包只提供驱动和开机初始化服务，不含 SDK、ROS2、
深度或标定。

> 本包自带 `serdes_core`、`nv_max9295d`、`nv_max96712`、`nv_og02d10`
> 四个模块，必须同批安装。内核、L4T 或载板变化后，需要按目标版本的 Orin L4T
> 源码树重新编译，不能直接复用本包，也不能与 Thor 的 `.ko`/dtbo 混用。

### 0. 系统要求

| 项 | 版本 |
|---|---|
| 平台 | Jetson AGX Orin Devkit（P3737 A05 + P3701-0005） |
| JetPack / L4T | L4T **R39.2.2**（`nvidia-l4t-core 39.2.2-20261112230500`） |
| 内核 | 6.8.12-1029-tegra |
| 拓扑 | 1× MAX96712（0x6b）+ 1× MAX9295D（0x40）+ 2× FH833X ISP（0x20/0x30）+ 2× OG02D10 |
| 初始化 | 开机服务向 i2c-2 的 MPQ77240FS `0x70/0x77` 写 `0x01=0x0F`；CAM1_RST/CAM1_PWDN 由 overlay/驱动控制 |
| 外部供电 | **12V**；禁止 19V（触发 MPQ77240FS 输入过压保护，约 17V 关断 PoC） |

### 1. 获取与预检

```bash
git clone https://github.com/zsibot-camera/nvidia-jetson-camera-drivers.git
cd "nvidia-jetson-camera-drivers/Jetson AGX Orin Devkit/GMSL/双目og02d10"
./preflight.sh
./driver/install.sh --check
```

### 2. 安装

```bash
sudo ./driver/install.sh
sudo reboot
```

安装脚本会备份原文件和 `extlinux.conf`，安装 4 个 `.ko`、dtbo、开机初始化服务
和 modprobe 黑名单，新建/维护 `LABEL og02d10dual`（匹配本板 FDT + 双目
OG02D10 overlay）并设为 `DEFAULT og02d10dual`；已有 `LABEL max96712`、
`LABEL isx031` 和 `LABEL primary` 保持可回退。**不要同时启用 OG02B10 /
ISX031 / 四目 OG02D10 / MAX96712 等共用 MAX96712 `0x6b` 的相机 overlay**，
一个启动周期只保留一种拓扑；若此前装过其他 Orin 相机包，建议先执行其
`uninstall.sh` 并重启。

### 3. 加载与验证

```bash
cd "nvidia-jetson-camera-drivers/Jetson AGX Orin Devkit/GMSL/双目og02d10"
sudo ./driver/load_modules.sh
for f in /sys/class/video4linux/video*/name; do echo "$f: $(cat "$f")"; done
for d in /dev/video0 /dev/video1; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

两路都应为 1920×1280、YUYV，每帧 4,915,200 字节；双路并发各 30 帧时，每个文件
147,456,000 字节。实测节点映射：`/dev/video0` = `vi-output, og02d10 2-0030`
（VC1/B），`/dev/video1` = `vi-output, og02d10 2-0020`（VC0/A）；
`/dev/videoN` 编号由 Linux 分配，以节点名 `2-0020`/`2-0030` 为准。开机服务可用
`systemctl status zscamera-og02d10-dual-init.service` 与
`journalctl -u zscamera-og02d10-dual-init.service -b` 检查，正常应看到 0x70/0x77
回读 `0x0f`、`nv_max96712 bound to 2-006b`、`nv_max9295d bound to 2-0040`、
两条 `og02d10 sensor 2-0020/2-0030 bound` 和 `done`。测试板未安装
`v4l2-ctl` 时 `preflight.sh` 会给出 WARN，可用其他 V4L2 采集程序验证。
双路并发采集示例见
[Orin 双目 OG02D10 README](Jetson%20AGX%20Orin%20Devkit/GMSL/双目og02d10/README.md)。

### 4. 节点映射与同步

实测：`/dev/video0`→`2-0030`→VC1→B，`/dev/video1`→`2-0020`→VC0→A。
`/dev/videoN` 编号由 Linux 分配，换载板或线束后以 dmesg 的
`port2 pipe0/pipe1 ... dst_vc0/dst_vc1` 或节点名 `2-0020`/`2-0030` 为准。
串行器运行地址 `0x40`，两颗 FH833X ISP 地址 `0x20`/`0x30`；单条 GMSL2 链路
锁定在 link C / link-port 2（lock bit `0x4`）；两目共用 4-lane CSI-2 port A
（`serial_a`），通过 VC0/VC1 区分。

同步为解串器内部 FSYNC 30 Hz（25 MHz 晶振，GPIO ID 8）→ GMSL2 backchannel →
MAX9295D MFP3（`mfp-trigger=3`）→ 两颗 FH833X ISP 共享 FSIN → 两颗 OG02D10；
没有 FSIN 时 ISP 不出流。验证数据：双路并发各 150 帧全部完成（150/150），
约 29.7 fps，双路首帧时间戳偏差约 17 µs；取流期间无 VI/CSI 错误。上电前
5 帧可能约 21 fps，属启动瞬态，验收以连续 150 帧为准。

### 5. 回滚

```bash
sudo ./driver/uninstall.sh
sudo reboot
```

回滚优先恢复安装前快照（含原模块、dtbo、`extlinux.conf` 和开机初始化文件），
停用并移除开机服务，清理双目 OG02D10 overlay；不会 `rmmod`/重载
`nv_max96712`、`nv_max9295d` 或执行 sysfs unbind/rebind。详见
[driver/README.md](Jetson%20AGX%20Orin%20Devkit/GMSL/双目og02d10/driver/README.md)。

---

## 常见问题

| 现象 | 处理 |
|---|---|
| `preflight.sh` 报内核 / L4T 不匹配 | Thor 包与 JetPack 7.x（L4T R39.2.1 / 内核 `6.8.12-1021-tegra`）绑定；Orin 四目 OG02B10/ISX031 与双目 OG02D10 绑定 L4T R39.2.2 / 内核 `6.8.12-1029-tegra`；升级后需重新获取对应版本 |
| 无 `/dev/video0/1` | 执行 `driver/install.sh` 后重启，再 `load_modules.sh` |
| `install.sh` 拒绝执行 | 先跑 `sudo ./install.sh --check` 看具体哪项版本不符 |
| `libdepth_sdk.so: cannot open shared object file` | 用 `start_depth_ros.sh` 启动，或手动 `export LD_LIBRARY_PATH=$PWD/sdk/lib` |
| `config_file` / 标定 / engine 找不到 | 用 `start_depth_ros.sh` 启动，脚本会自动改写路径 |
| TensorRT engine 反序列化失败 | engine 与 GPU/TensorRT 版本绑定，确认是 Thor + TensorRT 10.16 |
| 深度全 0 / 异常 | 确认 `stereo_calibration.json` 是本模组的；用 `sdk/bin/demo` 检查视差 |
| `ros2 topic hz` 低于 30/10 | Best Effort + depth=1 会丢帧，用 `--window 30` 多测几秒 |
| 相机打不开 | `/dev/video0/1` 被其它进程占用，先停 `uvdp_streamer`、`ZSViewer`、`demo` |
| 四目 ISX031 没有 `/dev/video0..3` | 确认主启动项只有 ISX031 overlay；重启后执行 `driver/load_modules.sh` |
| 四目 ISX031 只有部分节点 | 检查四条 GMSL 链路、模组供电和线束；不要重载 serdes 驱动 |
| 四目 OG02B10 没有 `/dev/video0..3` | 确认主启动项只有 OG02B10 overlay；重启后执行 `driver/load_modules.sh` |
| 四目 OG02B10 只有部分节点 | 检查四条 GMSL 链路、模组供电和线束；不要重载 serdes 驱动 |
| OG02B10 的 `max96717_read_reg ... reg=0x0000` | 正常地址回退；随后 `set_address` 重映射到 0x43..0x46 |
| 四目 OG02D10 没有 `/dev/video0..3` | 确认主启动项只有 OG02D10 四目 overlay；重启后执行 `driver/load_modules.sh` |
| 四目 OG02D10 只有部分节点 | 检查四条 GMSL 链路、模组供电和线束；不要重载 serdes 驱动 |
| OG02D10 报 `disagrees about version of symbol serdes_` | 本包四个模块未同批安装；用 `driver/install.sh` 重装后重启 |
| OG02D10 节点 `v4l2-ctl` 报 `File name too long` | 装到了长名旧构建；使用本包 `og02d10sgl` 短名驱动 |
| OG02D10 四路不同步 | 模组自由运行，本包不订阅 FSYNC；需要同步请改用外部触发模组 |
| Orin 四目 OG02B10 没有 `/dev/video0..3` | 确认 `DEFAULT max96712`，且 `LABEL max96712` 同时含 `FDT` 和 OG02B10 overlay；查看 `systemctl status zscamera-og02b10-init.service` 与 dmesg；不要重载 serdes 驱动 |
| Orin 四目 OG02B10 只有部分节点 | 检查四条 GMSL link（`0x1/0x2/0x4/0x8`）、模组供电和线束；不要重载 serdes 驱动 |
| Orin 开机服务报 `MPQ77240FS ... did not accept` | 检查 `/dev/i2c-2`、`i2ctransfer` 和 0x70/0x77 电源开关；不要绕过初始化反复加载 |
| Orin 板端没有 `v4l2-ctl` | `v4l2-ctl` 为可选工具，`preflight.sh` 给出 1 项 WARN 属正常；可安装 `v4l2-utils` 或用其他 V4L2 程序验证 |
| Orin OG02B10 报 `Invalid module format` | 本包 `.ko` 绑定内核 `6.8.12-1029-tegra`；内核/L4T 升级后需重编，不要用 `--force` 硬装 |
| Orin OG02B10 四路不同步 | 模组自由运行，本包不订阅 FSYNC，不保证跨路曝光同步 |
| Orin 四目 ISX031 没有 `/dev/video0..3` | 确认 `DEFAULT isx031`，且 `LABEL isx031` 同时含 `FDT` 和 ISX031 overlay；查看 `systemctl status zscamera-isx031-init.service` 与 dmesg；不要重载 serdes 驱动 |
| Orin 四目 ISX031 只有部分节点 | 检查四条 GMSL link（`0x1/0x2/0x4/0x8`）、模组供电和线束；不要重载 serdes 驱动 |
| Orin 四目 ISX031 FSYNC/同步异常 | 确认 dmesg 有 `deser FSYNC period 33333000 ns (833325 xtal cycles), GPIO ID 8` 和并发时 4 个 user；同步由 MAX96712 内部产生，无需外部触发 |
| Orin 四目 ISX031 首帧全灰 / 初期帧率低 | 跳过首帧（取第 2 帧以后）；上电 AE 收敛阶段可能瞬态低于 30 fps，150 帧连续测试稳态为 30 fps（33.333 ms） |
| Orin 四目 ISX031 报 `Invalid module format` | 本包 `.ko` 绑定内核 `6.8.12-1029-tegra`；内核/L4T 升级后需重编，不要用 `--force` 硬装 |
| Orin 双目 OG02D10 没有 `/dev/video0/1` | 确认 `DEFAULT og02d10dual`，且 `LABEL og02d10dual` 同时含 `FDT` 和双目 OG02D10 overlay；查看 `systemctl status zscamera-og02d10-dual-init.service` 与 dmesg；不要重载 serdes 驱动 |
| Orin 双目 OG02D10 只有 1 路节点 | 检查单条 GMSL 链路是否锁定 link C / link-port 2（`link 0x4 locked`）、0x70/0x77 是否回读 `0x0f`、外部 12V 供电和同轴线束；不要重载 serdes 驱动 |
| Orin 双目 OG02D10 节点顺序与预期相反 | `/dev/videoN` 由 Linux 分配；实测 video0=`og02d10 2-0030`（VC1/B）、video1=`og02d10 2-0020`（VC0/A），以节点名为准 |
| Orin 双目 OG02D10 FSYNC/同步异常 | 确认 dmesg 有 `deser FSYNC period 33333000 ns (833325 xtal cycles), GPIO ID 8`，双路并发时 trigger 用户数到 2；同步由 MAX96712 内部产生，无需外部触发 |
| Orin 双目 OG02D10 外部 12V 重新上电后停帧 | 外部电源循环会把 MPQ77240FS 开关寄存器复位为 `0x00`；重新执行 `/usr/local/sbin/zscamera-og02d10-dual-init.sh` 或整机重启恢复，不要重载 serdes 驱动 |
| Orin 适配器 19V 供电不亮 / 无节点 | 19V 会触发 MPQ77240FS 输入过压保护（约 17V）关断 PoC；适配器外部供电必须用 12V |
| Orin 双目 OG02D10 初期帧率低或 `debugfs` 日志 | 前 5 帧约 21 fps 属启动瞬态，连续 150 帧稳态 29.7 fps；`debugfs: Directory 'og02d10_a' ... already present!` 为已知无害日志 |
| 双目/四目 OG02D10、ISX031、OG02B10 能否同时出流 | 不能；共用所在板的 MAX96712 `0x6b`（Thor I2C12 / Orin i2c-2），需按启动项选一种 |

## 相关仓库

- [ZSViewer-delivery](https://github.com/zsibot-camera/ZSViewer-delivery) — 上位机 ZSViewer 独立交付仓库（Linux / Windows）
- [d-robotics-camera-drivers](https://github.com/zsibot-camera/d-robotics-camera-drivers) — D-Robotics RDK S600 / S100P 平台
- [.github](https://github.com/zsibot-camera/.github) — 组织展示页
