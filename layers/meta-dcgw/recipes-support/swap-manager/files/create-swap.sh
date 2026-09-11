#!/bin/bash

SWAPFILE="/mnt/data/swapfile"
SWAPSIZE=1024

# Ensure on-disk swap file exists and is active
if [ ! -f "$SWAPFILE" ]; then
    echo "[swap-manager] Creating swap file at $SWAPFILE (${SWAPSIZE}M)" >&2
    fallocate -l ${SWAPSIZE}M "$SWAPFILE"
    chmod 600 "$SWAPFILE"
    mkswap "$SWAPFILE"
fi

if ! swapon -s | grep -q "^$SWAPFILE"; then
    echo "[swap-manager] Enabling swap on $SWAPFILE" >&2
    swapon "$SWAPFILE"
fi

# Enable zswap if supported by the kernel
if [ -d /sys/module/zswap/parameters ]; then
    echo "[swap-manager] Enabling zswap" >&2

    # Best-effort parameter tuning; ignore failures if kernel lacks options
    if [ -w /sys/module/zswap/parameters/max_pool_percent ]; then
        echo 20 > /sys/module/zswap/parameters/max_pool_percent || true
    fi

    if [ -w /sys/module/zswap/parameters/compressor ]; then
        # Prefer zstd if available, otherwise leave kernel default
        if grep -qw zstd /sys/module/zswap/parameters/compressor 2>/dev/null; then
            echo zstd > /sys/module/zswap/parameters/compressor || true
        fi
    fi

    if [ -w /sys/module/zswap/parameters/zpool ]; then
        # Prefer z3fold or zsmalloc based on what the kernel supports
        if grep -qw z3fold /sys/module/zswap/parameters/zpool 2>/dev/null; then
            echo z3fold > /sys/module/zswap/parameters/zpool || true
        fi
    fi

    if [ -w /sys/module/zswap/parameters/enabled ]; then
        echo Y > /sys/module/zswap/parameters/enabled || true
    fi
fi
