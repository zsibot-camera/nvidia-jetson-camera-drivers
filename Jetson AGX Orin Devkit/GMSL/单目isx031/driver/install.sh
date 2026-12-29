#!/usr/bin/env bash
# 四目 ISX031 驱动安装脚本（Jetson AGX Orin Devkit）
#
# 安装内容：
#   - serdes_core.ko / nv_max96712.ko -> /lib/modules/<kver>/updates/drivers/media/i2c
#   - nv_max96717.ko / nv_isx031_single.ko -> /lib/modules/<kver>/updates
#   - tegra234-p3737-camera-isx031-quad-overlay.dtbo -> /boot
#   - zscamera-isx031-init.sh / .service / .conf -> 开机打开 MPQ77240FS 电源开关
#     后再加载 sensor 驱动
#   - 在 /boot/extlinux/extlinux.conf 中维护 LABEL isx031（FDT + ISX031 overlay）
#     并将其设为 DEFAULT
#
# 本脚本不会加载/卸载任何模块，也不会重载 nv_max96712 / nv_max9295d。
# 安装完成后必须重启使 overlay 和开机初始化服务生效。
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

KVER_EXPECTED="6.8.12-1029-tegra"
L4T_EXPECTED="39.2.2"
DTBO_NAME="tegra234-p3737-camera-isx031-quad-overlay.dtbo"
KOS_I2C=(serdes_core nv_max96712)
KOS_TOP=(nv_max96717 nv_isx031_single)
KOS=("${KOS_I2C[@]}" "${KOS_TOP[@]}")
CONFLICT_DTBOS=(
    "tegra234-p3737-camera-og02b10-quad-overlay.dtbo"
    "tegra234-p3737-camera-og02d10-quad-overlay.dtbo"
    "tegra234-p3737-camera-max96712-overlay.dtbo"
)
BOOT_FILES=(
    "zscamera-isx031-init.sh"
    "zscamera-isx031-init.service"
    "zscamera-isx031.conf"
)

MODDIR="/lib/modules/${KVER_EXPECTED}/updates"
MODDIR_I2C="${MODDIR}/drivers/media/i2c"
BOOT_DTBO="/boot/${DTBO_NAME}"
EXTLINUX="/boot/extlinux/extlinux.conf"
INIT_SCRIPT="/usr/local/sbin/zscamera-isx031-init.sh"
INIT_UNIT="/etc/systemd/system/zscamera-isx031-init.service"
MODPROBE_CONF="/etc/modprobe.d/zscamera-isx031.conf"

CHECK_ONLY=0
FORCE=0
EDIT_EXTLINUX=1
BACKUP_ROOT="$SCRIPT_DIR/backup"
PRE_INSTALL_DIR="$BACKUP_ROOT/pre-install"
BACKUP_DIR=""

info() { echo "[INFO] $*"; }
warn() { echo "[WARN] $*"; }
fail() { echo "[FAIL] $*" >&2; exit 1; }

usage() {
    cat <<EOF
用法: sudo $0 [选项]

  --check         只做环境、文件和依赖检查，不安装
  --force         跳过内核/L4T 版本检查（不推荐；模块仍与 ${KVER_EXPECTED} 绑定）
  --no-extlinux   只安装模块、dtbo 和开机服务，不修改 extlinux.conf
  -h, --help      显示本帮助
EOF
}

for arg in "$@"; do
    case "$arg" in
        --check) CHECK_ONLY=1 ;;
        --force) FORCE=1 ;;
        --no-extlinux) EDIT_EXTLINUX=0 ;;
        -h|--help) usage; exit 0 ;;
        *) fail "未知参数: $arg（--help 查看用法）" ;;
    esac
done

require_root() {
    [ "$(id -u)" -eq 0 ] || fail "请用 sudo 运行"
}

check_files() {
    local ko f
    for ko in "${KOS[@]}"; do
        [ -f "$SCRIPT_DIR/ko/${ko}.ko" ] || fail "缺少 driver/ko/${ko}.ko"
    done
    [ -f "$SCRIPT_DIR/dtb/${DTBO_NAME}" ] || fail "缺少 driver/dtb/${DTBO_NAME}"
    for f in "${BOOT_FILES[@]}"; do
        [ -f "$SCRIPT_DIR/boot/${f}" ] || fail "缺少 driver/boot/${f}"
    done
    command -v depmod >/dev/null 2>&1 || fail "缺少 depmod"
    command -v modinfo >/dev/null 2>&1 || fail "缺少 modinfo"
    command -v systemctl >/dev/null 2>&1 || fail "缺少 systemctl"
    command -v i2ctransfer >/dev/null 2>&1 ||
        fail "缺少 i2ctransfer（i2c-tools 用于开机打开 MPQ77240FS 电源开关）"
    if [ "$EDIT_EXTLINUX" -eq 1 ]; then
        command -v python3 >/dev/null 2>&1 || fail "缺少 python3（用于修改 extlinux.conf）"
    fi
}

check_platform() {
    [ "$(uname -m)" = "aarch64" ] || fail "本包只支持 aarch64（当前 $(uname -m)）"

    if [ "$FORCE" -eq 1 ]; then
        warn "--force：跳过内核/L4T 版本检查"
        return 0
    fi

    [ "$(uname -r)" = "$KVER_EXPECTED" ] ||
        fail "内核不匹配：当前 $(uname -r)，需要 ${KVER_EXPECTED}（确认后可用 --force）"

    local l4t_ver
    l4t_ver="$(dpkg-query -W -f='${Version}' nvidia-l4t-core 2>/dev/null |
        cut -d- -f1 || true)"
    if [ -z "$l4t_ver" ]; then
        warn "无法读取 nvidia-l4t-core 版本，跳过 L4T 检查"
    else
        case "$l4t_ver" in
            "$L4T_EXPECTED"|"$L4T_EXPECTED".*) ;;
            *) fail "L4T 版本不匹配：当前 ${l4t_ver}，需要 ${L4T_EXPECTED}" ;;
        esac
    fi
}

check_deps() {
    local dep
    for dep in tegra-camera v4l2-async v4l2-fwnode videodev mc; do
        modinfo "$dep" >/dev/null 2>&1 ||
            fail "缺少系统依赖模块 ${dep}（请确认 nvidia-l4t-camera 已安装）"
    done
}

detect_fdt() {
    local compat line dtb found
    if [ -r /proc/device-tree/compatible ]; then
        compat="$(tr '\0' '\n' < /proc/device-tree/compatible)"
        for line in $compat; do
            case "$line" in
                nvidia,p3701-0000|nvidia,p3701-0004|nvidia,p3701-0005|nvidia,p3701-0008)
                    dtb="/boot/dtb/kernel_tegra234-p3737-0000+p3701-${line##*-}-nv.dtb"
                    if [ -f "$dtb" ]; then
                        echo "$dtb"
                        return 0
                    fi
                    ;;
            esac
        done
    fi
    found=(/boot/dtb/kernel_tegra234-p3737-0000+p3701-*-nv.dtb)
    if [ "${#found[@]}" -eq 1 ] && [ -f "${found[0]}" ]; then
        echo "${found[0]}"
        return 0
    fi
    return 1
}

backup_existing() {
    BACKUP_DIR="$BACKUP_ROOT/$(date +%Y%m%d_%H%M%S)"
    mkdir -p "$BACKUP_DIR"

    local first=0
    if [ ! -e "$PRE_INSTALL_DIR/.snapshot" ]; then
        first=1
        mkdir -p "$PRE_INSTALL_DIR"
    fi

    local f
    for f in "$MODDIR_I2C/serdes_core.ko" "$MODDIR_I2C/nv_max96712.ko" \
             "$MODDIR/nv_max96717.ko" "$MODDIR/nv_isx031_single.ko" \
             "$BOOT_DTBO" "$EXTLINUX" \
             "$INIT_SCRIPT" "$INIT_UNIT" "$MODPROBE_CONF"; do
        if [ -e "$f" ]; then
            cp -a "$f" "$BACKUP_DIR/"
            if [ "$first" -eq 1 ]; then
                cp -a "$f" "$PRE_INSTALL_DIR/"
            fi
        fi
    done

    if [ "$first" -eq 1 ]; then
        touch "$PRE_INSTALL_DIR/.snapshot"
        info "首次安装前快照: $PRE_INSTALL_DIR"
    fi
    info "本次安装前备份: $BACKUP_DIR"
}

warn_duplicate_modules() {
    local ko p expected
    for ko in "${KOS[@]}"; do
        case "$ko" in
            serdes_core|nv_max96712) expected="$MODDIR_I2C/${ko}.ko" ;;
            *) expected="$MODDIR/${ko}.ko" ;;
        esac
        while IFS= read -r p; do
            [ -z "$p" ] && continue
            [ "$p" = "$expected" ] && continue
            warn "发现另一份 ${ko}.ko: $p（可能与新装模块重名，depmod 会告警）"
        done < <(find "/lib/modules/${KVER_EXPECTED}" -name "${ko}.ko" 2>/dev/null || true)
    done
}

warn_conflicting_services() {
    local unit
    for unit in zscamera-og02b10-init.service zscamera-og02d10-init.service; do
        if systemctl is-enabled "$unit" >/dev/null 2>&1; then
            warn "检测到其他相机开机服务已启用: $unit"
            warn "切换相机拓扑前建议先执行原相机包的 uninstall.sh 并重启；一个启动周期只保留一种相机拓扑"
        fi
    done
}

install_files() {
    local ko
    for ko in "${KOS_I2C[@]}"; do
        install -D -m 0644 "$SCRIPT_DIR/ko/${ko}.ko" "$MODDIR_I2C/${ko}.ko"
        info "已安装 $MODDIR_I2C/${ko}.ko"
    done
    for ko in "${KOS_TOP[@]}"; do
        install -D -m 0644 "$SCRIPT_DIR/ko/${ko}.ko" "$MODDIR/${ko}.ko"
        info "已安装 $MODDIR/${ko}.ko"
    done
    install -D -m 0644 "$SCRIPT_DIR/dtb/${DTBO_NAME}" "$BOOT_DTBO"
    info "已安装 $BOOT_DTBO"
    install -D -m 0755 "$SCRIPT_DIR/boot/zscamera-isx031-init.sh" "$INIT_SCRIPT"
    info "已安装 $INIT_SCRIPT"
    install -D -m 0644 "$SCRIPT_DIR/boot/zscamera-isx031-init.service" "$INIT_UNIT"
    info "已安装 $INIT_UNIT"
    install -D -m 0644 "$SCRIPT_DIR/boot/zscamera-isx031.conf" "$MODPROBE_CONF"
    info "已安装 $MODPROBE_CONF"

    depmod -a "$KVER_EXPECTED"
    info "已执行 depmod -a ${KVER_EXPECTED}"

    systemctl daemon-reload
    systemctl enable zscamera-isx031-init.service >/dev/null
    info "已启用 zscamera-isx031-init.service（下次启动先打开电源开关再加载驱动）"
}

edit_extlinux() {
    [ -f "$EXTLINUX" ] || fail "找不到 $EXTLINUX；如由外部管理启动项，请用 --no-extlinux"

    local fdt_path
    fdt_path="$(detect_fdt || true)"

    python3 - "$EXTLINUX" "$DTBO_NAME" "$fdt_path" "${CONFLICT_DTBOS[@]}" <<'PY'
import os
import re
import sys

conf_path, dtbo_name, fdt_path, *conflicts = sys.argv[1:]
dtbo_path = "/boot/" + dtbo_name
target = dtbo_name
conflict_names = set(conflicts)

with open(conf_path, "r", encoding="utf-8") as fh:
    lines = fh.readlines()


def basename(token):
    return token.rsplit("/", 1)[-1]


def indent_of(line):
    return line[: len(line) - len(line.lstrip())]


def set_default():
    for i, line in enumerate(lines):
        if not line.lstrip().startswith("DEFAULT "):
            continue
        stripped = line.strip()
        if stripped == "DEFAULT isx031":
            return
        lines[i] = re.sub(r"^\s*DEFAULT\s+\S+", "DEFAULT isx031", line, count=1)
        print("[INFO] 已将 DEFAULT 设为 isx031")
        return
    lines.insert(0, "DEFAULT isx031\n")
    print("[INFO] 已设置 DEFAULT isx031")


def find_blocks():
    blocks = []
    for i, line in enumerate(lines):
        m = re.match(r"^\s*LABEL\s+(\S+)\s*$", line)
        if m:
            blocks.append([m.group(1), i, len(lines)])
    for j in range(len(blocks) - 1):
        blocks[j][2] = blocks[j + 1][1]
    return blocks


def find_key(block, key):
    for i in range(1, len(block)):
        s = block[i].strip()
        if s == key or s.startswith(key + " "):
            return i
    return None


def require_fdt():
    if not fdt_path:
        sys.exit("无法从 /proc/device-tree/compatible 和目标 DTB 推断 FDT 路径")
    if not os.path.isfile(fdt_path):
        sys.exit("FDT 文件不存在: %s" % fdt_path)


def update_overlay_line(block, idx, removed):
    line = block[idx]
    tokens = line.strip().split()
    kept = [tokens[0]]
    for token in tokens[1:]:
        name = basename(token)
        if name == target:
            continue
        if name in conflict_names:
            removed.append(token)
            continue
        kept.append(token)
    kept.append(dtbo_path)
    deduped = []
    for token in kept:
        if token not in deduped:
            deduped.append(token)
    block[idx] = indent_of(line) + " ".join(deduped) + "\n"


set_default()
blocks = find_blocks()
isx031_block = next((b for b in blocks if b[0] == "isx031"), None)

if isx031_block is not None:
    start, end = isx031_block[1], isx031_block[2]
    block = lines[start:end]
    removed = []

    fdt_idx = find_key(block, "FDT")
    if fdt_idx is None:
        require_fdt()
        linux_idx = find_key(block, "LINUX")
        if linux_idx is not None:
            insert_at = linux_idx + 1
            indent = indent_of(block[linux_idx])
        else:
            insert_at = 1
            indent = "\t"
        block.insert(insert_at, indent + "FDT " + fdt_path + "\n")
        fdt_idx = insert_at
        print("[INFO] 已在 LABEL isx031 补充 FDT: %s" % fdt_path)

    overlay_idx = [
        i for i, line in enumerate(block[1:], start=1)
        if line.strip().startswith("OVERLAYS ")
    ]
    if not overlay_idx:
        insert_at = fdt_idx + 1
        indent = indent_of(block[fdt_idx]) if fdt_idx is not None else "\t"
        block.insert(insert_at, indent + "OVERLAYS " + dtbo_path + "\n")
        print("[INFO] 已在 LABEL isx031 写入 ISX031 overlay: %s" % dtbo_path)
    else:
        update_overlay_line(block, overlay_idx[0], removed)
        for token in removed:
            print("[INFO] 已从 LABEL isx031 移除冲突 overlay: %s" % token)
        print("[INFO] 已写入 ISX031 overlay: %s" % dtbo_path)
        if len(overlay_idx) > 1:
            print("[WARN] LABEL isx031 有多个 OVERLAYS 行，仅修改第一个")

    lines[start:end] = block
else:
    primary = next((b for b in blocks if b[0] == "primary"), blocks[0] if blocks else None)
    if primary is None:
        sys.exit("extlinux.conf 中没有可用 LABEL 块，拒绝修改")
    require_fdt()
    p_start, p_end = primary[1], primary[2]
    copied = {}
    for line in lines[p_start + 1:p_end]:
        s = line.strip()
        for key in ("LINUX", "INITRD", "APPEND"):
            if s.startswith(key + " ") and key not in copied:
                copied[key] = s
    if "LINUX" not in copied:
        sys.exit("LABEL %s 中没有 LINUX 行，无法生成 LABEL isx031" % primary[0])

    new_block = [
        "LABEL isx031\n",
        "\tMENU LABEL Jetson AGX Orin Camera Quad-ISX031 (GMSL2)\n",
        "\t" + copied["LINUX"] + "\n",
        "\tFDT " + fdt_path + "\n",
    ]
    if "INITRD" in copied:
        new_block.append("\t" + copied["INITRD"] + "\n")
    if "APPEND" in copied:
        new_block.append("\t" + copied["APPEND"] + "\n")
    new_block.append("\tOVERLAYS " + dtbo_path + "\n")

    if lines and not lines[-1].endswith("\n"):
        lines[-1] += "\n"
    if lines and lines[-1].strip() != "":
        lines.append("\n")
    lines.extend(new_block)
    print("[INFO] 已创建 LABEL isx031（FDT + ISX031 overlay）")

tmp = conf_path + ".tmp"
with open(tmp, "w", encoding="utf-8") as fh:
    fh.writelines(lines)
os.replace(tmp, conf_path)
PY
}

check_files
check_platform
check_deps

if [ "$CHECK_ONLY" -eq 1 ]; then
    info "检查通过：平台、文件、依赖均满足安装条件"
    info "未做任何修改。执行 sudo $0 进行安装。"
    exit 0
fi

require_root
backup_existing
warn_duplicate_modules
warn_conflicting_services
install_files

if [ "$EDIT_EXTLINUX" -eq 1 ]; then
    edit_extlinux
    info "已更新 $EXTLINUX（LABEL isx031 / DEFAULT isx031）"
else
    fdt_hint="$(detect_fdt || echo '/boot/dtb/kernel_tegra234-p3737-0000+p3701-0005-nv.dtb')"
    cat <<EOF
[INFO] 未修改 extlinux.conf。请手工确认 DEFAULT 指向 isx031，且 LABEL isx031 包含：
      FDT /boot/...
      OVERLAYS /boot/${DTBO_NAME}
[INFO] 可用的 FDT 路径为：${fdt_hint}
[INFO] 并移除 OG02B10/OG02D10/MAX96712 等使用同一 MAX96712 的相机 overlay。
EOF
fi

cat <<EOF

安装完成。overlay 和开机初始化服务需要重启后生效：

  sudo reboot

重启后加载并检查四路节点：

  sudo ${SCRIPT_DIR}/load_modules.sh

回滚：

  sudo ${SCRIPT_DIR}/uninstall.sh

注意：不要 rmmod/重载 nv_max96712 或 nv_max9295d，也不要 sysfs unbind/rebind。
EOF
