#!/usr/bin/env bash
# 双目 OG02D10 驱动包预检（只读，不修改系统）。
#
# 用法:
#   ./preflight.sh           普通预检，WARN 不影响退出码
#   ./preflight.sh --strict  WARN 也视为失败
set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_DIR="$SCRIPT_DIR"

KVER_EXPECTED="6.8.12-1029-tegra"
L4T_EXPECTED="39.2.2"
DTBO_NAME="tegra234-p3737-camera-og02d10-dual-overlay.dtbo"
KOS=(serdes_core nv_max9295d nv_max96712 nv_og02d10)
BOOT_FILES=(
    zscamera-og02d10-dual-init.sh
    zscamera-og02d10-dual-init.service
    zscamera-og02d10-dual.conf
)
EXTLINUX="/boot/extlinux/extlinux.conf"
INIT_SCRIPT="/usr/local/sbin/zscamera-og02d10-dual-init.sh"
INIT_UNIT="/etc/systemd/system/zscamera-og02d10-dual-init.service"
MODPROBE_CONF="/etc/modprobe.d/zscamera-og02d10-dual.conf"

FAILED=0
WARNED=0
STRICT=0
[ "${1:-}" = "--strict" ] && STRICT=1

pass() { echo "  [PASS] $*"; }
warn() { echo "  [WARN] $*"; WARNED=$((WARNED + 1)); }
fail() { echo "  [FAIL] $*"; FAILED=$((FAILED + 1)); }

echo "=== 平台 ==="
if [ "$(uname -m)" = "aarch64" ]; then
    pass "架构 aarch64"
else
    fail "架构不是 aarch64（当前 $(uname -m)）"
fi

if [ "$(uname -r)" = "$KVER_EXPECTED" ]; then
    pass "内核 $KVER_EXPECTED"
else
    fail "内核 $(uname -r) != $KVER_EXPECTED"
fi

L4T_VER="$(dpkg-query -W -f='${Version}' nvidia-l4t-core 2>/dev/null |
    cut -d- -f1 || true)"
if [ -z "$L4T_VER" ]; then
    warn "无法读取 nvidia-l4t-core 版本"
elif [ "$L4T_VER" = "$L4T_EXPECTED" ] || [[ "$L4T_VER" == "$L4T_EXPECTED".* ]]; then
    pass "L4T R$L4T_VER"
else
    fail "L4T $L4T_VER != $L4T_EXPECTED"
fi

echo
echo "=== 包文件 ==="
for ko in "${KOS[@]}"; do
    f="$PKG_DIR/driver/ko/${ko}.ko"
    if [ -f "$f" ]; then
        pass "存在 driver/ko/${ko}.ko"
    else
        fail "缺少 driver/ko/${ko}.ko"
    fi
done
if [ -f "$PKG_DIR/driver/dtb/$DTBO_NAME" ]; then
    pass "存在 driver/dtb/$DTBO_NAME"
else
    fail "缺少 driver/dtb/$DTBO_NAME"
fi
for f in "${BOOT_FILES[@]}"; do
    if [ -f "$PKG_DIR/driver/boot/$f" ]; then
        pass "存在 driver/boot/$f"
    else
        fail "缺少 driver/boot/$f"
    fi
done

echo
echo "=== 内核模块绑定 ==="
if command -v modinfo >/dev/null 2>&1; then
    for ko in "${KOS[@]}"; do
        f="$PKG_DIR/driver/ko/${ko}.ko"
        [ -f "$f" ] || continue
        vm="$(modinfo -F vermagic "$f" 2>/dev/null || true)"
        case "$vm" in
            "$KVER_EXPECTED "*) pass "${ko}.ko vermagic 匹配" ;;
            "") warn "无法读取 ${ko}.ko vermagic" ;;
            *) fail "${ko}.ko vermagic 不匹配: $vm" ;;
        esac
    done
else
    warn "缺少 modinfo，跳过 vermagic 检查"
fi

echo
echo "=== 依赖与工具 ==="
if command -v modinfo >/dev/null 2>&1; then
    for dep in tegra-camera v4l2-async v4l2-fwnode videodev mc; do
        if modinfo "$dep" >/dev/null 2>&1; then
            pass "系统依赖 $dep 可用"
        else
            fail "缺少系统依赖 $dep（请确认 nvidia-l4t-camera 已安装）"
        fi
    done
else
    warn "缺少 modinfo，跳过依赖检查"
fi
for cmd in python3 depmod systemctl i2ctransfer; do
    if command -v "$cmd" >/dev/null 2>&1; then
        pass "工具 $cmd 可用"
    else
        fail "缺少工具 $cmd"
    fi
done

echo
echo "=== 启动项与开机服务 ==="
if [ -f "$EXTLINUX" ]; then
    DUAL_BLOCK="$(awk '
        /^[[:space:]]*LABEL[[:space:]]+/ {
            inblock = ($2 == "og02d10dual")
            next
        }
        inblock { print }
    ' "$EXTLINUX")"
    if [ -n "$DUAL_BLOCK" ]; then
        if printf '%s\n' "$DUAL_BLOCK" |
            grep -qE "og02b10-quad-overlay|isx031-quad-overlay|og02d10-quad-overlay|camera-max96712-overlay"; then
            warn "LABEL og02d10dual 仍含 OG02B10/ISX031/OG02D10/MAX96712 相机 overlay；install.sh 会清理 og02d10dual 启动项中的冲突项"
        else
            pass "LABEL og02d10dual 未发现冲突相机 overlay"
        fi
        if printf '%s\n' "$DUAL_BLOCK" | grep -q "$DTBO_NAME"; then
            pass "extlinux.conf 的 LABEL og02d10dual 已启用双目 OG02D10 overlay"
        else
            warn "LABEL og02d10dual 尚未启用双目 OG02D10 overlay（安装并重启后生效）"
        fi
        if grep -Eq '^[[:space:]]*DEFAULT[[:space:]]+og02d10dual([[:space:]]|$)' "$EXTLINUX"; then
            pass "DEFAULT 指向 og02d10dual"
        else
            warn "DEFAULT 未指向 og02d10dual，重启后可能不会使用双目 OG02D10 overlay"
        fi
    else
        warn "extlinux.conf 中尚无 LABEL og02d10dual（安装并重启后生效）"
    fi
else
    warn "找不到 $EXTLINUX"
fi

if [ -f "$INIT_UNIT" ] && [ -f "$INIT_SCRIPT" ] && [ -f "$MODPROBE_CONF" ]; then
    pass "开机初始化文件已安装"
    if command -v systemctl >/dev/null 2>&1; then
        if systemctl is-enabled zscamera-og02d10-dual-init.service >/dev/null 2>&1; then
            pass "zscamera-og02d10-dual-init.service 已启用"
        else
            warn "zscamera-og02d10-dual-init.service 未启用"
        fi
        if systemctl is-active zscamera-og02d10-dual-init.service >/dev/null 2>&1; then
            pass "zscamera-og02d10-dual-init.service 已运行"
        else
            warn "zscamera-og02d10-dual-init.service 未运行（安装并重启后应 active/exited）"
        fi
    fi
else
    warn "开机初始化文件尚未安装（执行 install.sh 并重启后生效）"
fi

echo
echo "=== 运行态（可选） ==="
NODE_COUNT=0
NODES=()
for name_file in /sys/class/video4linux/video*/name; do
    [ -e "$name_file" ] || continue
    if grep -q "og02d10" "$name_file"; then
        NODE_COUNT=$((NODE_COUNT + 1))
        NODES+=("/dev/$(basename "$(dirname "$name_file")")")
    fi
done
if [ "$NODE_COUNT" -ge 2 ]; then
    pass "发现 $NODE_COUNT 个 og02d10 视频节点"
elif [ -e /dev/video0 ]; then
    warn "只发现 $NODE_COUNT 个 og02d10 视频节点（需要 2 个）"
else
    warn "尚无 og02d10 视频节点；若尚未安装/重启，属正常"
fi

if [ "$NODE_COUNT" -ge 2 ]; then
    if command -v v4l2-ctl >/dev/null 2>&1; then
        fmt_ok=1
        for dev in "${NODES[@]}"; do
            fmt="$(v4l2-ctl -d "$dev" --get-fmt-video 2>/dev/null || true)"
            if [[ "$fmt" == *"1920"* && "$fmt" == *"1280"* && "$fmt" == *"YUYV"* ]]; then
                pass "$dev 格式 1920x1280 YUYV"
            else
                warn "$dev 格式不是预期的 1920x1280 YUYV"
                fmt_ok=0
            fi
        done
        [ "$fmt_ok" -eq 1 ] || true
    else
        warn "未安装 v4l2-ctl，跳过格式检查"
    fi

    if command -v fuser >/dev/null 2>&1; then
        busy="$(fuser "${NODES[@]}" 2>/dev/null || true)"
        if [ -n "$busy" ]; then
            warn "视频节点被占用（PID: $busy），取流前请先释放"
        else
            pass "视频节点未被占用"
        fi
    fi
fi

if lsmod 2>/dev/null | grep -Eq '^(nv_og02d10_single|nv_og02b10_single|nv_isx031_single|nv_max96717)'; then
    warn "已加载其他 Orin 相机拓扑模块；重启后应只保留双目 OG02D10 拓扑"
fi

echo
if [ "$FAILED" -gt 0 ]; then
    echo "预检失败: $FAILED 项 FAIL, $WARNED 项 WARN"
    exit 1
fi
if [ "$STRICT" -eq 1 ] && [ "$WARNED" -gt 0 ]; then
    echo "严格模式失败: $WARNED 项 WARN"
    exit 1
fi
echo "预检通过: 0 项 FAIL, $WARNED 项 WARN"
exit 0
