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

if [ "$DISABLE_FTP" = "true" ]; then
  echo '禁用明文 FTP（vsftpd）。若它被 luci 合集强制依赖，这里的禁用会被 defconfig 忽略'
  del_pkg luci-app-vsftpd
  del_pkg vsftpd
fi
echo '=========Package selection OK!========='
