# Building Faun

Faun is a C++ + Qt6 application that uses libmpv for media playback. This guide covers setup and build for Linux.

## Requirements

| Dependency | Purpose |
|------------|---------|
| C++17 compiler (gcc/clang) | Build system |
| CMake 3.20+ | Build system |
| Qt6 (Quick, Qml, OpenGL, Network) | UI framework |
| libmpv | Media playback backend |
| pkg-config | Library discovery |

## Install dependencies

### Ubuntu / Debian

```bash
sudo apt install -y \
  build-essential \
  cmake \
  pkg-config \
  qt6-base-dev \
  qt6-declarative-dev \
  qt6-tools-dev \
  libqt6opengl6-dev \
  libmpv-dev
```

### Fedora

```bash
sudo dnf install -y \
  cmake \
  pkgconfig \
  qt6-qtbase-devel \
  qt6-qtdeclarative-devel \
  qt6-qttools-devel \
  mpv-libs-devel
```

### Arch Linux

```bash
sudo pacman -S --needed \
  cmake \
  pkgconf \
  qt6-base \
  qt6-declarative \
  qt6-tools \
  mpv
```

## Build

```bash
# Configure
cmake -B build -DCMAKE_BUILD_TYPE=Release

# Build
cmake --build build

# Debug build
cmake -B build -DCMAKE_BUILD_TYPE=Debug
cmake --build build
```

## Run

```bash
./build/faun-app
```

## Verify dependencies (troubleshooting)

```bash
# Check Qt6 modules
pkg-config --exists Qt6Quick Qt6Qml Qt6OpenGL Qt6Network && echo "Qt6: OK" || echo "Qt6: MISSING"

# Check mpv
pkg-config --exists mpv && echo "mpv: OK" || echo "mpv: MISSING"
```

If Qt6 is installed but not found, set `CMAKE_PREFIX_PATH`:

```bash
cmake -B build -DCMAKE_PREFIX_PATH=/usr/lib/x86_64-linux-gnu/cmake/Qt6
# or on Fedora:
cmake -B build -DCMAKE_PREFIX_PATH=/usr/lib64/cmake/Qt6
```

## macOS (experimental)

```bash
brew install cmake qt@6 mpv
cmake -B build -DCMAKE_PREFIX_PATH="$(brew --prefix qt@6)"
cmake --build build
```

## Windows (experimental)

Install Qt6 via the [official installer](https://www.qt.io/download) and mpv via [mpv-dev](https://sourceforge.net/projects/mpv-player-windows/files/). Set `CMAKE_PREFIX_PATH` to the Qt6 install directory.
