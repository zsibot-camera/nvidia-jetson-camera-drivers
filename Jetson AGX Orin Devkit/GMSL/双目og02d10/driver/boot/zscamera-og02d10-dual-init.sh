#!/bin/sh
# ZSCamera AGX Orin boot init: externally powered MAX96712 + MAX9295D + dual
# OG02D10 stereo module on J509.
#
# Runs at boot before the OG02D10 sensor driver probes:
#   1. If the adapter carries MPQ77240FS load switches at 0x70/0x77 on
#      CAM_I2C (i2c-2), enable all four channels (0x01 = 0x0F).  Absent or
#      NACKing switches are only a warning: the stereo adapter may be
#      self-powered or use a different POC.
#   2. If a MAX20086 POC is present at 0x28, enable its outputs
#      (CONFIG 0x01 = 0x1F).
#   3. Load serdes_core, nv_max9295d, nv_max96712 and nv_og02d10.
#
# nv_max96712 / nv_max9295d probes do not touch the hardware; their probe
# only registers the SerDes device.  Never reload or unbind nv_max96712.
set -u

LOG_TAG="zscamera-og02d10-dual-init"
I2C_BUS=2
I2C_DEV="/dev/i2c-2"
DSER_DEV="/sys/bus/i2c/devices/2-006b"
SER_DEV="/sys/bus/i2c/devices/2-0040"

log() {
    echo "$LOG_TAG: $*"
    logger -t "$LOG_TAG" -- "$*" 2>/dev/null || true
}

wait_path() {
    path="$1"
    tries="${2:-100}"
    n=0
    while [ ! -e "$path" ] && [ "$n" -lt "$tries" ]; do
        n=$((n + 1))
        sleep 0.1
    done
    [ -e "$path" ]
}

wait_module() {
    name="$1"
    tries="${2:-150}"
    n=0
    while [ ! -e "/sys/module/$name" ] && [ "$n" -lt "$tries" ]; do
        n=$((n + 1))
        sleep 0.1
    done
    [ -e "/sys/module/$name" ]
}

if ! wait_path "$I2C_DEV" 100; then
    log "ERROR: $I2C_DEV did not appear"
    exit 1
fi

# Optional MPQ77240FS load switches (present on the Orin quad adapters).
for addr in 0x70 0x77; do
    ok=0
    n=0
    while [ "$n" -lt 50 ]; do
        if i2ctransfer -y -f "$I2C_BUS" w2@"$addr" 0x01 0x0F 2>/dev/null; then
            readback="$(i2ctransfer -y -f "$I2C_BUS" w1@"$addr" 0x01 r1 2>/dev/null || true)"
            log "MPQ77240FS $addr reg 0x01 <= 0x0F (readback: ${readback:-none})"
            ok=1
            break
        fi
        n=$((n + 1))
        sleep 0.1
    done
    if [ "$ok" -ne 1 ]; then
        log "WARNING: MPQ77240FS $addr absent or did not accept 0x01=0x0F; continuing"
    fi
done

# Optional MAX20086 POC (present on the Thor deserializer board).
if i2ctransfer -y -f "$I2C_BUS" w1@0x28 0x01 r1 >/dev/null 2>&1; then
    if i2ctransfer -y -f "$I2C_BUS" w2@0x28 0x01 0x1F 2>/dev/null; then
        readback="$(i2ctransfer -y -f "$I2C_BUS" w1@0x28 0x01 r1 2>/dev/null || true)"
        log "MAX20086 POC 0x28 CONFIG 0x01 <= 0x1F (readback: ${readback:-none})"
    else
        log "WARNING: MAX20086 POC 0x28 write failed"
    fi
fi

# Let the camera module supplies and GMSL serializers settle.
sleep 1

modprobe serdes_core || log "WARNING: modprobe serdes_core failed"
modprobe nv_max9295d || log "WARNING: modprobe nv_max9295d failed"
modprobe nv_max96712 || log "WARNING: modprobe nv_max96712 failed"
wait_module serdes_core 50 || true
wait_module nv_max9295d 50 || log "WARNING: nv_max9295d not loaded"
wait_module nv_max96712 50 || log "WARNING: nv_max96712 not loaded"

if wait_path "$DSER_DEV/driver" 100; then
    log "nv_max96712 bound to 2-006b"
else
    log "WARNING: nv_max96712 not bound at 2-006b yet"
fi
if wait_path "$SER_DEV/driver" 100; then
    log "nv_max9295d bound to 2-0040"
else
    log "WARNING: nv_max9295d not bound at 2-0040 yet"
fi

# The serializer and deserializer must be registered before the sensor
# driver resolves its serdes phandles.
sleep 1
modprobe nv_og02d10 || log "WARNING: modprobe nv_og02d10 failed"
wait_module nv_og02d10 150 || log "WARNING: nv_og02d10 did not finish loading"

# Give the sensor probes time to complete before the unit is marked active.
sleep 2

for dev in 2-0020 2-0030; do
    if wait_path "/sys/bus/i2c/devices/$dev/driver" 100; then
        log "og02d10 sensor $dev bound"
    else
        log "WARNING: og02d10 sensor $dev not bound"
    fi
done

log "done"
exit 0
