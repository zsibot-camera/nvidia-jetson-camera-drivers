# 四目 ISX031 驱动安装说明（Jetson AGX Orin）

本目录是 Jetson AGX Orin Devkit 四目 ISX031 的二进制驱动包。安装内容和脚本行为
与包根目录 [README](../README.md) 一致；本文件补充安装细节和排障命令。

## 1. 文件

```text
driver/
├── ko/
│   ├── serdes_core.ko
│   ├── nv_max96712.ko
│   ├── nv_max96717.ko
│   └── nv_isx031_single.ko
├── dtb/
│   └── tegra234-p3737-camera-isx031-quad-overlay.dtbo
├── boot/
│   ├── zscamera-isx031-init.sh
│   ├── zscamera-isx031-init.service
│   └── zscamera-isx031.conf
├── install.sh
├── load_modules.sh
├── uninstall.sh
└── backup/              # 运行 install.sh 后生成，已加入 .gitignore
```

与 Thor 交付包不同，Orin 本包自带 `serdes_core`、`nv_max96712`、`nv_max96717`、
`nv_isx031_single` 四个模块，并且安装开机初始化服务（打开 MPQ77240FS 电源开关）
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

## 3. 安装

```sh
sudo ./install.sh --check   # 只检查，不写系统
sudo ./install.sh           # 安装模块、dtbo、开机服务，并更新 extlinux
sudo reboot
sudo ./load_modules.sh      # 执行初始化并确认 4 个节点
```

安装路径：

```text
/lib/modules/6.8.12-1029-tegra/updates/drivers/media/i2c/serdes_core.ko
/lib/modules/6.8.12-1029-tegra/updates/drivers/media/i2c/nv_max96712.ko
/lib/modules/6.8.12-1029-tegra/updates/nv_max96717.ko
/lib/modules/6.8.12-1029-tegra/updates/nv_isx031_single.ko
/boot/tegra234-p3737-camera-isx031-quad-overlay.dtbo
/usr/local/sbin/zscamera-isx031-init.sh
/etc/systemd/system/zscamera-isx031-init.service
/etc/modprobe.d/zscamera-isx031.conf
```

备份路径：

```text
driver/backup/<YYYYmmdd_HHMMSS>/   # 每次安装前的快照（审计/单次回滚）
driver/backup/pre-install/         # 首次安装前快照；uninstall.sh 优先使用
```

### 3.1 启动项修改规则

`install.sh` 默认维护 `/boot/extlinux/extlinux.conf` 中的 `LABEL isx031`
启动项，并将其设为默认：

- 如果已有 `LABEL isx031`：
  - 保留其 `LINUX`/`INITRD`/`APPEND` 和已有 `FDT`；
  - 缺少 `FDT` 时，按 `/proc/device-tree/compatible` 找到的 Orin 模块型号
    自动补入 `/boot/dtb/kernel_tegra234-p3737-0000+p3701-<sku>-nv.dtb`；
  - 从其 `OVERLAYS` 行移除
    `tegra234-p3737-camera-og02b10-quad-overlay.dtbo`、
    `tegra234-p3737-camera-og02d10-quad-overlay.dtbo`、
    `tegra234-p3737-camera-max96712-overlay.dtbo`，再写入
    `tegra234-p3737-camera-isx031-quad-overlay.dtbo`。
- 如果没有 `LABEL isx031`：
  - 复制 `LABEL primary` 的 `LINUX`/`INITRD`/`APPEND`，新建
    `LABEL isx031`，写入 `FDT` 和本包 `OVERLAYS`；
  - `LABEL primary` 以及已有 `LABEL max96712`（OG02B10 启动项）保持原样，
    可作为回退启动项。
- 把文件头部的 `DEFAULT` 设为 `isx031`（没有则插入）。

只改 `LABEL isx031`，不会把其他启动项的相机 overlay 清掉。若此前装过本仓库
其他 Orin 相机包，建议先执行其 `uninstall.sh` 并重启，再安装本包。若启动项由
外部工具管理：

```sh
sudo ./install.sh --no-extlinux
```

然后手工设置默认启动项为 `DEFAULT isx031`，并保证 `LABEL isx031` 包含：

```text
FDT /boot/dtb/kernel_tegra234-p3737-0000+p3701-0005-nv.dtb
OVERLAYS /boot/tegra234-p3737-camera-isx031-quad-overlay.dtbo
```

`FDT` 路径按本板实际模块型号选择 `/boot/dtb/` 下对应 DTB。

### 3.2 跳过版本检查

`--force` 会跳过内核/L4T 检查，但**不会**改变模块的 vermagic 绑定。内核不一致时
模块仍然无法加载，只建议在明确知道风险时用于排查。

## 4. 开机初始化服务

`install.sh` 安装并启用 `zscamera-isx031-init.service`（oneshot，
`RemainAfterExit=yes`，`TimeoutStartSec=150`）。开机时脚本会：

1. 等待 `/dev/i2c-2`；
2. 向 CAM I2C 上的两个 MPQ77240FS 电源开关 `0x70`、`0x77` 写寄存器
   `0x01 = 0x0F`，并回读确认；
3. 等待 1 秒让模组供电和串行器稳定；
4. `modprobe serdes_core`、`modprobe nv_max96717`；
5. 等待 `2-006b/driver` 出现（`nv_max96712` 由设备树经 udev 加载，其 probe
   驱动 CAM1_PWDN）；
6. 等待 1 秒后 `modprobe nv_isx031_single`，再等待 `2-0011..2-0014` 四个
   sensor 绑定。

`/etc/modprobe.d/zscamera-isx031.conf` 将 `nv_isx031_single`、
`nv_og02b10_single` 和 `nv_og02d10_single` 加入黑名单，防止 udev 在电源开关
打开前自动 probe。overlay 中的 `cam1-rst-hog` 会在启动早期把 CAM1_RST
（PAC.01，line 139）拉高。

检查服务与 GPIO：

```sh
systemctl status zscamera-isx031-init.service --no-pager
journalctl -u zscamera-isx031-init.service -b --no-pager
gpioinfo | grep -E 'PAC\.0[01]|line +13[89]'
```

正常日志：

```text
zscamera-isx031-init: MPQ77240FS 0x70 reg 0x01 <= 0x0F (readback: 0x0f)
zscamera-isx031-init: MPQ77240FS 0x77 reg 0x01 <= 0x0F (readback: 0x0f)
zscamera-isx031-init: nv_max96712 bound to 2-006b
zscamera-isx031-init: isx031 sensor 2-0011 bound
zscamera-isx031-init: isx031 sensor 2-0012 bound
zscamera-isx031-init: isx031 sensor 2-0013 bound
zscamera-isx031-init: isx031 sensor 2-0014 bound
zscamera-isx031-init: done
```

**不要**为了“先出图”绕过该服务反复 `modprobe`/`rmmod` sensor 驱动；
也不要重载 `nv_max96712`。

## 5. 加载与验证

```sh
sudo ./load_modules.sh
```

脚本：

1. 如果 `nv_isx031_single` 尚未加载，先执行
   `/usr/local/sbin/zscamera-isx031-init.sh`（打开电源开关并加载驱动）；
2. 补齐缺失的 `serdes_core → nv_max96712 → nv_max96717 → nv_isx031_single`；
3. 等待最多 20 秒；
4. 统计名称含 `isx031` 的视频节点，少于 4 个时打印 dmesg 和服务状态并失败；
5. 有 `v4l2-ctl` 时打印各节点格式；没有时提示 WARN 并跳过。

手工检查：

```sh
lsmod | grep -E 'serdes_core|nv_max96712|nv_max96717|nv_isx031_single'
for f in /sys/class/video4linux/video*/name; do echo "$f: $(cat "$f")"; done
for d in /dev/video0 /dev/video1 /dev/video2 /dev/video3; do
    v4l2-ctl -d "$d" --get-fmt-video
done
```

期望每路 `1920x1536`、`YUYV`、`Bytes per Line 3840`、`Size Image 5898240`。
四路并发采集示例见包根 README。

## 6. 节点映射

| 链路 | 代理地址 | 串行器运行地址 | VC | 实测 devnode |
|---|---|---|---|---|
| A | 0x11 | 0x41 | 0 | `/dev/video3` |
| B | 0x12 | 0x42 | 1 | `/dev/video2` |
| C | 0x13 | 0x43 | 2 | `/dev/video1` |
| D | 0x14 | 0x44 | 3 | `/dev/video0` |

节点名形如 `vi-output, isx031sgl 2-0014`。传感器真实地址为 `0x1a`，四颗共用；
驱动通过串行器地址翻译使用 `0x11..0x14` 代理。串行器上电初始化地址为 `0x40`，
probe 后运行地址为 `0x41..0x44`。

映射随载板、线束和 overlay 变化。需要固定映射时，以 dmesg 的
`VI capture setup ... vc=N` 或 `isx031_single 2-001x: ... probe end` 为准。

## 7. FSYNC 同步

- 同步源：MAX96712 内部 FSYNC 30 Hz，GPIO ID 8；
- 路径：GMSL2 backchannel → 4× MAX96717 MFP8（默认 RX ID 8）→ ISX031；
- 模组保持 `SG_MODE=1`（外部脉冲同步），驱动不重写串行器触发引脚；
- 四路并发取流日志应出现 `deser FSYNC period 33333000 ns (833325 xtal cycles),
  GPIO ID 8` 和 `deser FSYNC trigger on (4 user(s))`。

## 8. 回滚

```sh
sudo ./uninstall.sh
sudo reboot
```

脚本优先恢复 `backup/pre-install/`（首次安装前快照），没有时恢复最近一次
`backup/<时间戳>/`，都没有时删除本包四个模块、dtbo 和开机初始化文件，停用并
移除开机服务，再从 `OVERLAYS` 行移除 ISX031。不会卸载或重载
`nv_max96712`、`nv_max9295d`。

## 9. 故障排查

### 9.1 模块无法加载

```sh
uname -r
modinfo ./ko/nv_isx031_single.ko | grep -E 'vermagic|depends'
```

- 内核不是 `6.8.12-1029-tegra`：用目标版本的 Orin L4T 源码树重编。
- `depends` 含 `serdes_core`、`tegra-camera` 等：确认四个模块同批安装，
  且系统 `tegra-camera` 等模块可用。
- `Invalid module format`：不要用 `--force` 硬装，vermagic 不匹配无法解决。
- `disagrees about version of symbol serdes_`：四个模块不是同一批构建；用本包
  `install.sh` 重装并重启。

### 9.2 没有节点或少于 4 路

```sh
sudo ./load_modules.sh
systemctl status zscamera-isx031-init.service --no-pager
journalctl -u zscamera-isx031-init.service -b --no-pager
dmesg | grep -Ei 'isx031|max96717|max96712|nvcsi|vi capture' | tail -n 80
```

检查：

- `extlinux.conf` 中 `DEFAULT isx031`，`LABEL isx031` 同时含 `FDT` 和
  ISX031 overlay，且没有其他相机 overlay；
- 开机服务是否运行成功，0x70/0x77 是否回读 `0x0f`；
- 四条 GMSL link 是否锁定（dmesg 的 `link 0x1/0x2/0x4/0x8 locked`）；
- 模组供电、同轴线、接插件是否可靠；
- 是否有其他进程占用节点：`fuser /dev/video0 /dev/video1 /dev/video2 /dev/video3`。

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
- 若读回不是 `0x0f` 或 I2C 返回错误，检查载板 12 V 供电、MPQ77240FS 开关及
  接线；不要跳过供电开关直接宣称驱动问题。
- 写开关操作应在 sensor probe 前完成；`install.sh` 通过开机服务保证顺序。

### 9.4 串行器 probe 打印 `max96717_read_reg ... reg=0x0000`

这是驱动在 probe 阶段出现的正常回退日志；只要随后出现 `max96717_set_pipe`
和四条 link lock，就不是故障。注意本包运行地址为 `0x41..0x44`。

### 9.5 `i2cdetect` 看不到 0x6b/0x41..0x44

驱动绑定后，`i2ctransfer` 访问 `0x6b` 会返回 `Device or resource busy`，
`i2cdetect -y 2` 也可能不直接显示这些地址。以 dmesg 的
`nv_max96712 2-006b`、`max96717 2-0041..0044` 和 link lock 为准，不要据此
判定链路失败。

### 9.6 板端没有 `v4l2-ctl`

`v4l2-ctl` 属于可选工具（`v4l2-utils`）。未安装时 `load_modules.sh` 和
`preflight.sh` 会给出 WARN 并跳过格式打印，不影响驱动/节点。可用其他 V4L2
采集程序验证格式和取流，或安装 `v4l2-utils` 后重试。

### 9.7 首帧全灰或初期帧率偏低

- 冷启动或单路首次 STREAMON 后，首帧可能为平场（验证中观测到一次）；跳过首帧，
  取第 2 帧以后判断画面和验收。
- 刚上电 AE 收敛阶段可能瞬时低于 30 fps 或偶发 20 fps；连续采集 150 帧稳态
  帧间隔为 33.333 ms（30 fps）。

## 10. 兼容性

| 项目 | 值 |
|---|---|
| 内核 | 6.8.12-1029-tegra（vermagic 含 `SMP preempt mod_unload modversions aarch64`） |
| 模块依赖 | `serdes_core`：无；`nv_max96712`：`serdes_core`；`nv_max96717`：`serdes_core`；`nv_isx031_single`：`v4l2-async,tegra-camera,serdes_core,videodev,mc,v4l2-fwnode` |
| dtbo compatible | `nvidia,p3737-0000+p3701-0000`、`nvidia,p3737-0000+p3701-0004`、`nvidia,p3737-0000+p3701-0005`、`nvidia,p3737-0000+p3701-0008` |
| 验证平台 | P3737 + P3701-0005（L4T R39.2.2） |
| 冲突 overlay | OG02B10 quad、OG02D10 quad、MAX96712 baseline（同一 MAX96712 `0x6b` / CAM I2C） |

内核、L4T 或载板变更后必须重新编译并重新验证，不能跨版本复用二进制。
