#!/bin/bash
#
#Copyright 2021-2024 yangxu52<https://github.com/yangxu52>
#
#Licensed under the Apache License, Version 2.0 (the "License");
#you may not use this file except in compliance with the License.
#You may obtain a copy of the License at
#
#    http://www.apache.org/licenses/LICENSE-2.0
#
#Unless required by applicable law or agreed to in writing, software
#distributed under the License is distributed on an "AS IS" BASIS,
#WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
#See the License for the specific language governing permissions and
#limitations under the License.

# 在 feeds install 和 .config 就位之后运行（工作目录：openwrt 源码根目录）

sed -i 's/192.168.1.1/192.168.10.1/g' package/base-files/files/bin/config_generate

# Modify default theme
sed -i 's/luci-theme-bootstrap/luci-theme-argon/g' feeds/luci/collections/luci/Makefile

GOLANG_BRANCH="${GOLANG_BRANCH:-26.x}"
echo "替换golang到 ${GOLANG_BRANCH}"
rm -rf feeds/packages/lang/golang
git clone --depth 1 -b "$GOLANG_BRANCH" https://github.com/sbwml/packages_lang_golang feeds/packages/lang/golang
echo '=========Replace golang OK!========='

# sbwml 的 Makefile 里 PKG_HASH 偶尔和官方源码包对不上（2026-12 的 go1.26.12 就出现过），
# 这里用 go.dev 官方发布的 sha256 做核对：与 Makefile 一致就不动；不一致则以官方值为准修正。
# 官方清单取不到，或没有这个版本时，什么都不改，保持原样。
fix_go_hash() {
  local MK=feeds/packages/lang/golang/golang/Makefile MAJ PAT OLD VER OFF
  [ -f "$MK" ] || { echo "找不到 $MK，跳过 Go 哈希核对"; return 0; }
  MAJ=$(sed -n 's/^GO_VERSION_MAJOR_MINOR:=//p' "$MK" | head -n1 | tr -d ' \r')
  PAT=$(sed -n 's/^GO_VERSION_PATCH:=//p' "$MK" | head -n1 | tr -d ' \r')
  OLD=$(sed -n 's/^PKG_HASH:=//p' "$MK" | head -n1 | tr -d ' \r')
  if [ -z "$MAJ" ] || [ -z "$OLD" ]; then echo "Makefile 的版本或哈希写法与预期不同，跳过 Go 哈希核对"; return 0; fi
  VER="$MAJ${PAT:+.$PAT}"
  OFF=$(curl -fsSL --retry 3 'https://go.dev/dl/?mode=json&include=all' | GOVER="$VER" python3 -c '
import json, os, sys
v = "go" + os.environ["GOVER"]
fn = v + ".src.tar.gz"
for r in json.load(sys.stdin):
    if r.get("version") == v:
        for f in r.get("files", []):
            if f.get("filename") == fn:
                print(f["sha256"]); sys.exit(0)
sys.exit(1)
' 2>/dev/null) || OFF=""
  if ! echo "$OFF" | grep -qE '^[0-9a-f]{64}$'; then echo "没能从 go.dev 取得 go$VER 的官方哈希，保持 Makefile 原样"; return 0; fi
  if [ "$OFF" = "$OLD" ]; then
    echo "go$VER 的 PKG_HASH 与官方一致"
  else
    echo "go$VER 的 PKG_HASH 与官方不一致：Makefile=$OLD 官方=$OFF，已改为官方值"
    sed -i "s/^PKG_HASH:=.*/PKG_HASH:=$OFF/" "$MK"
  fi
}
fix_go_hash

# 启用 / 禁用软件包：先删旧行，再追加，最后由 make defconfig 补全依赖
add_pkg() {
  sed -i "/^CONFIG_PACKAGE_$1=/d;/^# CONFIG_PACKAGE_$1 is not set/d" .config
  echo "CONFIG_PACKAGE_$1=y" >> .config
}
del_pkg() {
  sed -i "/^CONFIG_PACKAGE_$1=/d;/^# CONFIG_PACKAGE_$1 is not set/d" .config
  echo "# CONFIG_PACKAGE_$1 is not set" >> .config
}

echo '补充基础软件包'
for p in luci-proto-ipv6 e2fsprogs tar unzip; do add_pkg "$p"; done

echo '补充 U 盘存储与文件系统模块（新版 lede 默认不再带，上一次编出来的固件里没有）'
for p in kmod-usb-storage kmod-usb-storage-uas kmod-fs-ext4 kmod-fs-vfat kmod-fs-ntfs3 kmod-fs-exfat; do add_pkg "$p"; done

if [ "$DISABLE_FTP" = "true" ]; then
  echo '禁用明文 FTP（vsftpd）。若它被 luci 合集强制依赖，这里的禁用会被 defconfig 忽略'
  del_pkg luci-app-vsftpd
  del_pkg vsftpd
fi
if [ "$EXCLUDE_NAIVE" = "true" ]; then
  echo '不编译 NaiveProxy（GN/Chromium 工具链，体积大、易失败）'
  del_pkg luci-app-passwall_INCLUDE_NaiveProxy
  del_pkg naiveproxy
fi
if [ "$EXCLUDE_HYSTERIA" = "true" ]; then
  echo '不编译 Hysteria'
  del_pkg luci-app-passwall_INCLUDE_Hysteria
  del_pkg hysteria
fi

if [ -n "$DISTFEEDS_REPO" ]; then
  if echo "$DISTFEEDS_REPO" | grep -qE '^https?://[A-Za-z0-9._/:-]+$'; then
    echo "设置固件软件源根地址：$DISTFEEDS_REPO"
    sed -i '/^CONFIG_VERSION_REPO=/d' .config
    echo "CONFIG_VERSION_REPO=\"$DISTFEEDS_REPO\"" >> .config
  else
    echo "::error::distfeeds_repo 只能是 http(s) 地址，且不能含引号或空格"; exit 1
  fi
fi
echo '=========Package selection OK!========='
