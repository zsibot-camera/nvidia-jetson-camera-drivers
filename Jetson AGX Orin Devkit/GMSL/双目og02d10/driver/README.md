# 双目 OG02D10 驱动安装说明（Jetson AGX Orin）

本目录是 Jetson AGX Orin Devkit 双目 OG02D10 的二进制驱动包。安装内容和脚本行为
与包根目录 [README](../README.md) 一致；本文件补充安装细节和排障命令。

## 1. 文件

```text
driver/
├── ko/
│   ├── serdes_core.ko
│   ├── nv_max9295d.ko
│   ├── nv_max96712.ko
│   └── nv_og02d10.ko
├── dtb/
│   └── tegra234-p3737-camera-og02d10-dual-overlay.dtbo
├── boot/
│   ├── zscamera-og02d10-dual-init.sh
│   ├── zscamera-og02d10-dual-init.service
│   └── zscamera-og02d10-dual.conf
├── install.sh
├── load_modules.sh
├── uninstall.sh
└── backup/              # 运行 install.sh 后生成，已加入 .gitignore
```

本包自带 `serdes_core`、`nv_max9295d`、`nv_max96712`、`nv_og02d10` 四个模块，
均由 Orin L4T 内核源码树重编，并安装开机初始化服务（打开 MPQ77240FS 电源开关）
和 gpio-hog overlay。四个模块必须同批安装。

## 2. 环境

| 项目 | 要求 |
|---|---|
| 平台 | Jetson AGX Orin Devkit（P3737 A05 + P3701-0005） |
| L4T | R39.2.2（`nvidia-l4t-core 39.2.2-20261112230500`） |
| 内核 | `6.8.12-1029-tegra` |
| 架构 | aarch64 |
| 系统依赖 | `nvidia-l4t-camera`、`nvidia-l4t-core`、`i2c-tools`（`i2ctransfer`） |
| 工具 | `python3`、`systemd`、`depmod`、`modinfo`、`v4l2-ctl`（建议） |
| 外部供电 | **12V**；禁止 19V（触发 MPQ77240FS 输入过压保护） |

## 3. 安装

```sh
sudo ./install.sh --check   # 只检查，不写系统
sudo ./install.sh           # 安装模块、dtbo、开机服务，并更新 extlinux
sudo reboot
sudo ./load_modules.sh      # 执行初始化并确认 2 个节点
```

安装路径：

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

备份路径：

```text
driver/backup/<YYYYmmdd_HHMMSS>/   # 每次安装前的快照（审计/单次回滚）
driver/backup/pre-install/         # 首次安装前快照；uninstall.sh 优先使用
```

### 3.1 启动项修改规则

`install.sh` 默认维护 `/boot/extlinux/extlinux.conf` 中的 `LABEL og02d10dual`
启动项，并将其设为默认：

- 如果已有 `LABEL og02d10dual`：
  - 保留其 `LINUX`/`INITRD`/`APPEND` 和已有 `FDT`；
  - 缺少 `FDT` 时，按 `/proc/device-tree/compatible` 找到的 Orin 模块型号
    自动补入 `/boot/dtb/kernel_tegra234-p3737-0000+p3701-<sku>-nv.dtb`；
  - 从其 `OVERLAYS` 行移除
    `tegra234-p3737-camera-og02b10-quad-overlay.dtbo`、
    `tegra234-p3737-camera-isx031-quad-overlay.dtbo`、
    `tegra234-p3737-camera-og02d10-quad-overlay.dtbo`、
    `tegra234-p3737-camera-max96712-overlay.dtbo`，再写入
    `tegra234-p3737-camera-og02d10-dual-overlay.dtbo`。
- 如果没有 `LABEL og02d10dual`：
  - 复制 `LABEL primary` 的 `LINUX`/`INITRD`/`APPEND`，新建
    `LABEL og02d10dual`，写入 `FDT` 和本包 `OVERLAYS`；
  - `LABEL primary` 以及已有 `LABEL max96712`（OG02B10）、`LABEL isx031`
    （ISX031）保持原样，可作为回退启动项。
- 把文件头部的 `DEFAULT` 设为 `og02d10dual`（没有则插入）。

只改 `LABEL og02d10dual`，不会把其他启动项的相机 overlay 清掉。若此前装过本仓库
其他 Orin 相机包，建议先执行其 `uninstall.sh` 并重启，再安装本包。若启动项由
外部工具管理：

```sh
sudo ./install.sh --no-extlinux
```

然后手工设置默认启动项为 `DEFAULT og02d10dual`，并保证
`LABEL og02d10dual` 包含：

```text
FDT /boot/dtb/kernel_tegra234-p3737-0000+p3701-0005-nv.dtb
OVERLAYS /boot/tegra234-p3737-camera-og02d10-dual-overlay.dtbo
```

`FDT` 路径按本板实际模块型号选择 `/boot/dtb/` 下对应 DTB。

### 3.2 跳过版本检查

`--force` 会跳过内核/L4T 检查，但**不会**改变模块的 vermagic 绑定。内核不一致时
模块仍然无法加载，只建议在明确知道风险时用于排查。

## 4. 开机初始化服务

`install.sh` 安装并启用 `zscamera-og02d10-dual-init.service`（oneshot，
`RemainAfterExit=yes`，`TimeoutStartSec=150`）。开机时脚本会：

1. 等待 `/dev/i2c-2`；
2. 向 CAM I2C 上的两个 MPQ77240FS 电源开关 `0x70`、`0x77` 写寄存器
   `0x01 = 0x0F`，并回读确认；不存在或 NACK 只告警继续；
3. 如检测到 MAX20086 POC（`0x28`），写 `0x01 = 0x1F`（可选）；
4. 等待 1 秒让模组供电和串行器稳定；
5. `modprobe serdes_core`、`modprobe nv_max9295d`、`modprobe nv_max96712`；
6. 等待 `2-006b/driver` 与 `2-0040/driver` 出现（解串器/串行器绑定）；
7. 等待 1 秒后 `modprobe nv_og02d10`，再等待 `2-0020`、`2-0030` 两个
   sensor 绑定。

`/etc/modprobe.d/zscamera-og02d10-dual.conf` 将 `nv_og02d10`、
`nv_og02d10_single`、`nv_og02b10_single`、`nv_isx031_single` 加入黑名单，
防止 udev 在电源开关打开前自动 probe。overlay 中的 `cam1-rst-hog` 会在启动
早期把 CAM1_RST（PAC.01，line 139）拉高；CAM1_PWDN（PAC.00，line 138）由
`nv_max96712` 的 `pwdn-gpios` 驱动。

检查服务与 GPIO：

```sh
systemctl status zscamera-og02d10-dual-init.service --no-pager
journalctl -u zscamera-og02d10-dual-init.service -b --no-pager
gpioinfo | grep -E 'PAC\.0[01]|line +13[89]'
```

正常日志：

```text
zscamera-og02d10-dual-init: MPQ77240FS 0x70 reg 0x01 <= 0x0F (readback: 0x0f)
zscamera-og02d10-dual-init: MPQ77240FS 0x77 reg 0x01 <= 0x0F (readback: 0x0f)
zscamera-og02d10-dual-init: nv_max96712 bound to 2-006b
zscamera-og02d10-dual-init: nv_max9295d bound to 2-0040
zscamera-og02d10-dual-init: og02d10 sensor 2-0020 bound
zscamera-og02d10-dual-init: og02d10 sensor 2-0030 bound
zscamera-og02d10-dual-init: done
```

**不要**为了“先出图”绕过该服务反复 `modprobe`/`rmmod` sensor 驱动；
也不要重载 `nv_max96712` 或 `nv_max9295d`。

**供电注意**：适配器必须外部供 **12V**；19V 会触发 MPQ77240FS 输入过压保护
（约 17V）关断 PoC 输出。外部 12V 断电重上会把 MPQ77240FS 开关寄存器复位为
`0x00`，同时模组/串行器掉电重启；驱动仍处于绑定状态时仅重跑初始化脚本只能
恢复寄存器回读，无法让 sensor 重新 probe，需整机重启由开机服务重新完成供电与
probe。

## 5. 加载与验证

```sh
sudo ./load_modules.sh
```

脚本：

1. 如果 `nv_og02d10` 尚未加载，先执行
   `/usr/local/sbin/zscamera-og02d10-dual-init.sh`（打开电源开关并加载驱动）；
2. 补齐缺失的 `serdes_core → nv_max9295d → nv_max96712 → nv_og02d10`；
3. 等待最多 20 秒；
4. 统计名称含 `og02d10` 的视频节点，少于 2 个时打印 dmesg 和服务状态并失败；
5. 有 `v4l2-ctl` 时打印各节点格式；没有时提示 WARN 并跳过。

手工检查：

```sh
lsmod | grep -E 'serdes_core|nv_max9295d|nv_max96712|nv_og02d10'
for f in /sys/class/video4linux/video*/name; do echo "$f: $(cat "$f")"; done
for d in /dev/video0 /dev/video1; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

期望每路 `1920x1280`、`YUYV`、`Bytes per Line 3840`、`Size Image 4915200`。
30 帧文件大小 147,456,000 字节；两路并发采集示例见包根 README。

## 6. 节点映射

| 设备树节点 | 串行器 pipe | VC | 节点名 | 实测 devnode |
|---|---|---|---|---|
| A（`og02d10_a@20`） | pipe0 | VC0 | `vi-output, og02d10 2-0020` | `/dev/video1` |
| B（`og02d10_b@30`） | pipe1 | VC1 | `vi-output, og02d10 2-0030` | `/dev/video0` |

- 单条 GMSL2 链路实测锁定在 link C / link-port 2（lock bit `0x4`）；
- MAX9295D 运行地址 `0x40`，两颗 FH833X ISP 地址 `0x20`/`0x30`；
- 两目共用 4-lane CSI-2 port A（`serial_a`），通过 VC0/VC1 区分；
- 映射随载板、线束和 overlay 变化。需要固定映射时，以 dmesg 的
  `port2 pipe0/pipe1 ... dst_vc0/dst_vc1` 或节点名 `2-0020`/`2-0030` 为准。

## 7. FSYNC 同步

- 同步源：MAX96712 内部 FSYNC 30 Hz，25 MHz 晶振，GPIO ID 8；
- 路径：GMSL2 backchannel → MAX9295D MFP3（`mfp-trigger=3`）→ 两颗
  FH833X ISP 共享 FSIN → 两颗 OG02D10；
- 没有 FSIN 时 ISP 不出流；overlay 使用 `nvidia,fsync-internal` 和
  `nvidia,fsync-xtal-hz=<25000000>`；
- 双路并发取流日志应出现
  `deser FSYNC period 33333000 ns (833325 xtal cycles), GPIO ID 8` 和
  `deser FSYNC trigger on (2 user(s))`。

## 8. 回滚

```sh
sudo ./uninstall.sh
sudo reboot
```

脚本优先恢复 `backup/pre-install/`（首次安装前快照），没有时恢复最近一次
`backup/<时间戳>/`，都没有时删除本包四个模块、dtbo 和开机初始化文件，停用并
移除开机服务，再从 `OVERLAYS` 行移除双目 OG02D10。不会卸载或重载
`nv_max96712`、`nv_max9295d`。

## 9. 故障排查

### 9.1 模块无法加载

```sh
uname -r
modinfo ./ko/nv_og02d10.ko | grep -E 'vermagic|depends'
```

- 内核不是 `6.8.12-1029-tegra`：用目标版本的 Orin L4T 源码树重编。
- `depends` 含 `serdes_core`、`tegra-camera` 等：确认四个模块同批安装，
  且系统 `tegra-camera` 等模块可用。
- `Invalid module format`：不要用 `--force` 硬装，vermagic 不匹配无法解决。
- `disagrees about version of symbol serdes_`：四个模块不是同一批构建；用本包
  `install.sh` 重装并重启。

### 9.2 没有节点或少于 2 路

```sh
sudo ./load_modules.sh
systemctl status zscamera-og02d10-dual-init.service --no-pager
journalctl -u zscamera-og02d10-dual-init.service -b --no-pager
dmesg | grep -Ei 'og02d10|max9295d|max96712|nvcsi|vi capture' | tail -n 80
```

检查：

- `extlinux.conf` 中 `DEFAULT og02d10dual`，`LABEL og02d10dual` 同时含 `FDT`
  和双目 OG02D10 overlay，且没有其他相机 overlay；
- 开机服务是否运行成功，0x70/0x77 是否回读 `0x0f`；
- GMSL link 是否锁定（预期 `link 0x4 locked`，即 link C / link-port 2）；
- 适配器外部供电是否为 12V，同轴线、接插件是否可靠；
- 是否有其他进程占用节点：`fuser /dev/video0 /dev/video1`。

**不要**通过 `rmmod`/重载 `nv_max96712`、`nv_max9295d` 或 sysfs unbind/rebind
来排查。

### 9.3 开机服务报电源开关写入失败

```sh
ls -l /dev/i2c-2
i2ctransfer -y -f 2 w1@0x70 0x01 r1
i2ctransfer -y -f 2 w1@0x77 0x01 r1
```

- 确认 `/dev/i2c-2` 存在（CAM I2C 总线）。
- 确认 `i2ctransfer` 来自 `i2c-tools` 且安装脚本已通过工具检查。
- 若读回不是 `0x0f` 或 I2C 返回错误，检查外部 12V 供电、MPQ77240FS 开关及
  接线；不要跳过供电开关直接宣称驱动问题。
- 写开关操作应在 sensor probe 前完成；`install.sh` 通过开机服务保证顺序。

### 9.4 外部 12V 重新上电后停帧

MPQ77240FS 开关寄存器会被外部电源循环复位为 `0x00`（PoC 输出关闭），模组和
串行器同时掉电重启；开机服务仅在启动时执行一次。只重跑初始化脚本：

```sh
sudo /usr/local/sbin/zscamera-og02d10-dual-init.sh
```

可把 `0x70/0x77` 回读恢复到 `0x0f`，但驱动仍保持绑定，sensor 不会重新 probe，
实测两路仍为 0/5 帧。需整机重启，由开机服务在 sensor probe 前重新完成供电
开关和驱动加载；重启后 `0x70/0x77` 应回读 `0x0f` 且两路可出流。不要通过重载
解串器驱动排查。

### 9.5 `i2cdetect` 看不到 0x6b/0x40/0x20/0x30

驱动绑定后，`i2ctransfer` 访问 `0x6b` 会返回 `Device or resource busy`，
`i2cdetect -y 2` 也可能不直接显示这些地址。以 dmesg 的
`nv_max96712 2-006b`、`max9295d 2-0040` 和 link lock 为准，不要据此判定
链路失败。

### 9.6 板端没有 `v4l2-ctl`

`v4l2-ctl` 属于可选工具（`v4l2-utils`）。未安装时 `load_modules.sh` 和
`preflight.sh` 会给出 WARN 并跳过格式打印，不影响驱动/节点。可用其他 V4L2
采集程序验证格式和取流，或安装 `v4l2-utils` 后重试。

### 9.7 初期帧率偏低或 `debugfs` 日志

- 取流前 5 帧实测约 21 fps，属启动初期缓冲瞬态；连续 150 帧稳态为 29.7 fps。
- 开机/probe 日志出现
  `debugfs: Directory 'og02d10_a' with parent '/' already present!` 为已知无害
  日志；两个 sensor 均可正常绑定和出流。

## 10. 兼容性

| 项目 | 值 |
|---|---|
| 内核 | 6.8.12-1029-tegra（vermagic 含 `SMP preempt mod_unload modversions aarch64`） |
| 模块依赖 | `serdes_core`：无；`nv_max9295d`：`serdes_core`；`nv_max96712`：`serdes_core`；`nv_og02d10`：`v4l2-async,tegra-camera,serdes_core,videodev,mc,v4l2-fwnode` |
| dtbo compatible | `nvidia,p3737-0000+p3701-0000`、`nvidia,p3737-0000+p3701-0004`、`nvidia,p3737-0000+p3701-0005`、`nvidia,p3737-0000+p3701-0008` |
| 验证平台 | P3737 + P3701-0005（L4T R39.2.2） |
| 冲突 overlay | OG02B10 quad、ISX031 quad、OG02D10 quad、MAX96712 baseline（同一 MAX96712 `0x6b` / CAM I2C） |

内核、L4T 或载板变更后必须重新编译并重新验证，不能跨版本复用二进制。
