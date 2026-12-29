#!/bin/sh
# ZSCamera AGX Orin boot init: externally powered MAX96712 + 4x ISX031 on J509.
#
# Runs at boot before the sensor driver probes:
#   1. Enable all four MPQ77240FS load-switch channels (0x01 = 0x0F) at
#      0x70 and 0x77 on CAM_I2C (i2c-2).  The switches reset to 0x00 on every
#      power cycle and feed the GMSL camera modules.
#   2. Load serdes_core, nv_max96717 and nv_isx031_single.
#
# nv_max96712 is auto-loaded by udev from the DT node; its probe drives
# CAM1_PWDN high.  Never reload or unbind nv_max96712.
set -u

LOG_TAG="zscamera-isx031-init"
I2C_BUS=2
I2C_DEV="/dev/i2c-2"
DSER_DEV="/sys/bus/i2c/devices/2-006b"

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

rc=0
for addr in 0x70 0x77; do
    ok=0
    n=0
    while [ "$n" -lt 300 ]; do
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
        log "ERROR: MPQ77240FS $addr did not accept 0x01=0x0F"
        rc=1
    fi
done

[ "$rc" -eq 0 ] || exit 1

# Let the camera module supplies and GMSL serializers settle.
sleep 1

modprobe serdes_core || log "WARNING: modprobe serdes_core failed"
modprobe nv_max96717 || log "WARNING: modprobe nv_max96717 failed"
wait_module serdes_core 50 || true
wait_module nv_max96717 50 || true

if wait_path "$DSER_DEV/driver" 100; then
    log "nv_max96712 bound to 2-006b"
else
    log "WARNING: nv_max96712 not bound at 2-006b yet; sensor probe will defer"
fi

# ISX031 modules need the serializers and deserializer links settled before
# sensor probe pulses FLASH SCLM / reset through the serializer MFP pins.
sleep 1
modprobe nv_isx031_single || log "WARNING: modprobe nv_isx031_single failed"
wait_module nv_isx031_single 150 || log "WARNING: nv_isx031_single did not finish loading"

# Give the four sensor probes (reset 300 ms low + 350 ms high each) time to
# complete before the unit is marked active.
sleep 2

for dev in 2-0011 2-0012 2-0013 2-0014; do
    if wait_path "/sys/bus/i2c/devices/$dev/driver" 100; then
        log "isx031 sensor $dev bound"
    else
        log "WARNING: isx031 sensor $dev not bound"
    fi
done

log "done"
exit 0
