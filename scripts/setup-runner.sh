#!/usr/bin/env bash
# Android host dependencies for Ubuntu 24.04 GitHub runners.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
sudo apt-get update -qq
sudo apt-get install -y -qq --no-install-recommends \
  bc bison build-essential ccache curl flex g++-multilib gcc-multilib \
  git git-lfs gnupg gperf imagemagick lib32readline-dev lib32z1-dev \
  libelf-dev lz4 libsdl1.2-dev libssl-dev libxml2 libxml2-utils lzop \
  pngcrush rsync schedtool squashfs-tools xsltproc zip unzip zlib1g-dev \
  p7zip-full python3 python3-venv python-is-python3 zstd pigz fontconfig openjdk-17-jdk-headless \
  patchelf >/dev/null
sudo apt-get clean

# Old prebuilt tools (RenderScript clang-3289846 on Android 13 and older) are linked against
# libncurses.so.5 / libtinfo.so.5, which Ubuntu 24.04 no longer ships. The .so.6 files work.
LIBDIR="${NCURSES_LIBDIR:-/usr/lib/x86_64-linux-gnu}"
for l in ncurses tinfo; do
  if [[ ! -e "$LIBDIR/lib$l.so.5" && -e "$LIBDIR/lib$l.so.6" ]]; then
    sudo ln -s "lib$l.so.6" "$LIBDIR/lib$l.so.5"
  fi
done

mkdir -p "$HOME/bin"
curl -fsSL https://storage.googleapis.com/git-repo-downloads/repo -o "$HOME/bin/repo"
chmod +x "$HOME/bin/repo"

git config --global user.name "blossom-ci"
git config --global user.email "ci@blossom-ci.invalid"
git config --global color.ui false
# Some ROM manifests (e.g. BlissOS) use ssh://git@github.com/... remotes; the runner has no SSH
# key, so fetch every GitHub remote over HTTPS instead.
git config --global url."https://github.com/".insteadOf "ssh://git@github.com/"
git config --global --add url."https://github.com/".insteadOf "git@github.com:"
git config --global http.postBuffer 524288000
# Handy listing tools for the debug SSH session (Ubuntu 24.04 universe). A miss only warns.
sudo apt-get install -y -qq --no-install-recommends eza lsd || echo "::warning::could not install eza/lsd"
git lfs install --skip-repo

sudo sysctl -qw fs.inotify.max_user_watches=524288 || true
ulimit -n 65535 || true
java -version
free -h
nproc
df -h
