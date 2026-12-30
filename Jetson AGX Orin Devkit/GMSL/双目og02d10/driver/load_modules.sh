#!/usr/bin/env bash
# 加载双目 OG02D10 相机栈并检查节点（Jetson AGX Orin Devkit）。
#
# 若 sensor 尚未加载，先执行开机初始化脚本打开 MPQ77240FS 电源开关，
# 再 modprobe 缺失模块；不会卸载任何模块，也不会重载 nv_max96712。
set -euo pipefail

MODULES=(serdes_core nv_max9295d nv_max96712 nv_og02d10)
INIT_SCRIPT="/usr/local/sbin/zscamera-og02d10-dual-init.sh"
WAIT_SECONDS=20

info() { echo "[INFO] $*"; }
warn() { echo "[WARN] $*"; }
fail() { echo "[FAIL] $*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || fail "请用 sudo 运行"

module_loaded() {
    lsmod | awk '{print $1}' | grep -qx "$1"
}

if ! module_loaded nv_og02d10; then
    if [ -x "$INIT_SCRIPT" ]; then
        info "执行 ${INIT_SCRIPT}（先打开 0x70/0x77 电源开关，再加载驱动）"
        "$INIT_SCRIPT" || warn "初始化脚本返回非 0，继续检查模块状态"
    else
        warn "未找到 ${INIT_SCRIPT}；直接 modprobe 可能因电源开关未打开而失败"
        warn "请先执行 sudo driver/install.sh 并重启"
    fi
fi

for mod in "${MODULES[@]}"; do
    if module_loaded "$mod"; then
        info "已加载: $mod"
    else
        info "加载: $mod"
        modprobe "$mod" || fail "modprobe $mod 失败"
    fi
done

deadline=$((SECONDS + WAIT_SECONDS))
count=0
while [ "$SECONDS" -lt "$deadline" ]; do
    count=0
    for name_file in /sys/class/video4linux/video*/name; do
        [ -e "$name_file" ] || continue
        if grep -q "og02d10" "$name_file"; then
            count=$((count + 1))
        fi
    done
    [ "$count" -ge 2 ] && break
    sleep 0.5
done

echo
info "video4linux 节点:"
ls -l /dev/video* 2>/dev/null || true

echo
info "节点名称:"
for name_file in /sys/class/video4linux/video*/name; do
    [ -e "$name_file" ] || continue
    printf '  %s: %s\n' "${name_file%/name}" "$(cat "$name_file")"
done

if [ "$count" -lt 2 ]; then
    echo
    echo "最近相机内核日志:"
    dmesg 2>/dev/null |
        grep -Ei 'og02d10|max9295d|max96712|nvcsi|vi capture|camera' |
        tail -n 40 || true
    echo
    echo "初始化服务状态:"
    systemctl status zscamera-og02d10-dual-init.service --no-pager 2>/dev/null | head -n 20 || true
    fail "只找到 ${count} 个 og02d10 视频节点（需要 2 个）。检查 overlay、开机初始化服务、GMSL 链路和 12V 模组供电"
fi

info "找到 ${count} 个 og02d10 视频节点"

if command -v v4l2-ctl >/dev/null 2>&1; then
    echo
    info "视频格式:"
    for name_file in /sys/class/video4linux/video*/name; do
        [ -e "$name_file" ] || continue
        grep -q "og02d10" "$name_file" || continue
        dev="/dev/$(basename "$(dirname "$name_file")")"
        echo "--- $dev ---"
        v4l2-ctl -d "$dev" --get-fmt-video 2>&1 | sed -n '1,12p'
    done
else
    warn "未安装 v4l2-ctl，跳过格式检查"
fi

echo
info "两路节点就绪。同步由 MAX96712 内部 FSYNC 30 Hz（GPIO ID 8）提供；节点映射以 dmesg 的 port2/VC 为准，不要按节点编号假定相机字母。"
