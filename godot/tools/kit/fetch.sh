#!/bin/bash
# 영상에 나온 공개 도구 열 가지(Aseprite MCP는 두 개)를 확인한 판 그대로 받는다. 실행: bash fetch.sh 받을폴더
set -e; mkdir -p "$1"; cd "$1"
get() { local d="${1//\//_}"; [ -d "$d" ] || { git init -q "$d"; git -C "$d" fetch -q --depth 1 "https://github.com/$1" "$2"; git -C "$d" checkout -q FETCH_HEAD; }; echo "$d"; }
get EYamanS/texel-studio cde7bdd5fe47c9bfe2106248dc4d8a8a0cfb6873
get MalloyTheDev/aseprite-mcp 461ebd9d2ab5d88a52b50c6f97272291e0933e62
get MozeeB/pixel-asset-gen 9fad12beaa0b1f5b9a52a2cc2fb9dd7efcacfde1
get NO6KIKO/gorest-2d-animation-spritesheet-generator a6144b4538406c4d74cc9cb0ee57f09ae24abb9a
get Orama-Interactive/Pixelorama 9328f96ee21933e63c618895de2e958a11025ba8
get See-Sol-Lab/Picxel debf8b424fdd477d0dcece5624fb368ed9bea01a
get Sunghwan0112/spritecast 61a1a79ccd6b946ad5f812721c919d43fe72e7d1
get cayden970207/nb3-pixel-character-craft 5858d5d0ede7011ceab3e191880832d75d26828c
get diivi/aseprite-mcp a7cda6ae73e288007df83e0b100248b26dc57d3f
get mankidev/codixel 604a9dcbcc4e386bc48188b5f7f49099f5d04db7
get pyros-projects/pixel-cat ed61f78b9e92bace0128f5149ea0f40853a75b9d
