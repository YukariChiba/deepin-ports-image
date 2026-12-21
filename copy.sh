#!/bin/bash

uploadarch=${1:-riscv64}
uploaddir=/storage/repos/deepin-ports/cdimage/$(date "+%Y%m%d")/$uploadarch

ssh deepin@10.20.64.70 -p 2222 mkdir -p $uploaddir

scp -P 2222 ./results-img/*.tar.xz deepin@10.20.64.70:$uploaddir/
