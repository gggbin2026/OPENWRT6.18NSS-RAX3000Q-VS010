#!/bin/sh
# R106 最小补包包内校验
set -eu
D=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
(cd "$D" && sha256sum -c 包内校验.sha256)
echo "RESULT: PASS 包内文件完整"
