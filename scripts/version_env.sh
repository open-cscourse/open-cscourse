#!/usr/bin/env bash
# 解析构建版本号、时间戳与仓库地址，供各构建脚本通过 typst --input 写入封面。
# 优先级：RELEASE_VERSION（CI 手动指定或 tag 触发）> 当前提交精确 tag > 短哈希。
if [ -n "${RELEASE_VERSION:-}" ]; then
  BUILD_VERSION="$RELEASE_VERSION"
elif tag=$(git describe --tags --exact-match 2>/dev/null); then
  BUILD_VERSION="$tag"
elif sha=$(git rev-parse --short HEAD 2>/dev/null); then
  BUILD_VERSION="$sha"
else
  BUILD_VERSION="dev"
fi
BUILD_DATE="${BUILD_DATE:-$(date -u '+%Y-%m-%d %H:%M UTC')}"
BUILD_REPO="${BUILD_REPO:-github.com/open-cscourse/open-cscourse}"
TYPST_META_ARGS=(--input "version=$BUILD_VERSION" --input "date=$BUILD_DATE" --input "repo=$BUILD_REPO")
