#!/usr/bin/env bash
set -euo pipefail

script_dir="/home/torosamy/workspace/project/torosamy-os/scripts"
project_dir="/home/torosamy/workspace/project/torosamy-os"
build_dir="/home/torosamy/workspace/project/torosamy-os/build"

if [ -d "${build_dir}" ]; then
    rm -rf ${build_dir}/*
else
    mkdir -p "${build_dir}"
fi

cmake -S "${project_dir}" -B "${build_dir}"
cmake --build "${build_dir}" --target iso

exec qemu-system-x86_64 \
    -cdrom "${build_dir}/torosamy-os.iso" \
    -m 256M \
    -S \
    -gdb tcp::1234 \
    -no-reboot \
    -no-shutdown