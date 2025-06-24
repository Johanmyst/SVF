#!/usr/bin/env bash

set -euo pipefail
IFS=$'\n\t'

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &> /dev/null && pwd)

export CC=${CC:-clang-21}
export CXX=${CXX:-clang++-21}

ROOT_DIR=${SCRIPT_DIR}
BUILD_DIR=${BUILD_DIR:-"$ROOT_DIR/Release-build"}
INSTALL_DIR=${INSTALL_DIR:-"$ROOT_DIR/install"}
BUILD_TYPE="${1:-Release}"

cleanup_old() {
  local dir=$1
  if [[ -d $dir ]]; then
    echo "Erasing $dir..."
    rm -rf "$dir"
  fi
}

# Check required tools
for tool in cmake ninja realpath; do
  if ! command -v "$tool" &> /dev/null; then
    echo >&2 "Error: $tool is not installed."
    exit 1
  fi
done

# Decide whether to use ccache
export CCACHE_ENABLE="${CCACHE_ENABLE:-1}"
use_ccache=false
if [[ ${CCACHE_ENABLE} -eq 1 && -x "$(command -v ccache)" ]]; then
  use_ccache=true
fi

# Erase old artifacts
cleanup_old "$BUILD_DIR"
cleanup_old "$INSTALL_DIR"

# Set CMake build flags
cmake_flags=(
  "-DBUILD_SHARED_LIBS=ON"
  "-DCMAKE_COLOR_DIAGNOSTICS=ON"
  "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON"
  "-DCMAKE_C_COMPILER=${CC}"
  "-DCMAKE_CXX_COMPILER=${CXX}"
  "-DCMAKE_BUILD_TYPE=${BUILD_TYPE}"
  "-DCMAKE_INSTALL_PREFIX=${INSTALL_DIR}"
)

# If we're using ccache, tell CMake to launch every compile through it
if [[ ${use_ccache} == true ]]; then
  cmake_flags+=(
    "-DCMAKE_C_COMPILER_LAUNCHER=ccache"
    "-DCMAKE_CXX_COMPILER_LAUNCHER=ccache"
  )
  echo "Enabling ccache via CMake launcher"
fi

# Set SVF build flags
svf_flags=(
  "-DSVF_USE_PIC=ON"
  "-DSVF_USE_LLD=ON"
  "-DSVF_USE_LTO=OFF"
  "-DSVF_COVERAGE=OFF"
  "-DSVF_DEBUG_INFO=ON"
  "-DSVF_WARN_AS_ERROR=ON"
  "-DSVF_EXPORT_DYNAMIC=ON"
  "-DSVF_ENABLE_ASSERTIONS=ON"
  "-DSVF_INSTALL_EXTAPIDIR=include/SVF"
  "-DSVF_INSTALL_INCLUDEDIR=include/SVF"
)

# Configure the build
cmake -G "Ninja" -S "${ROOT_DIR}" -B "${BUILD_DIR}" "${cmake_flags[@]}" "${svf_flags[@]}"

# Actually run the build
cmake --build "${BUILD_DIR}" --parallel $(nproc) --verbose

# Install the build tree
cmake --install "${BUILD_DIR}" --verbose
