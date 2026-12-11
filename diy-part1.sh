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

# 在 feeds update 之前运行（工作目录：openwrt 源码根目录）
# 环境变量 PASSWALL_REF / PASSWALL_PACKAGES_REF 可填提交号或标签，用来固定 feeds 版本（留空 = 最新）
echo '添加Passwall依赖feeds'
[ -n "$PASSWALL_REF" ] && PW_SUFFIX="^$PASSWALL_REF" || PW_SUFFIX=""
[ -n "$PASSWALL_PACKAGES_REF" ] && PWPK_SUFFIX="^$PASSWALL_PACKAGES_REF" || PWPK_SUFFIX=""
echo "src-git passwall https://github.com/Openwrt-Passwall/openwrt-passwall.git${PW_SUFFIX}" >> feeds.conf.default
echo "src-git passwall_packages https://github.com/xiaorouji/openwrt-passwall-packages.git${PWPK_SUFFIX}" >> feeds.conf.default
echo '=========Add passwall feeds source OK!========='

# Uncomment a feed source
# sed -i 's/^#\(.*helloworld\)/\1/' feeds.conf.default

# 删除现存 helloworld
sed -i '/helloworld/d' feeds.conf.default
