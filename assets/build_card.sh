#!/bin/bash
# © 孙兴豪 · 北京大成律师事务所〔作者执业机构〕 · CC BY-NC 4.0
# 用法: build_card.sh <配置文件.js> <输出卡.html> [骨架路径]
# 一步完成: 配置防呆 → cp骨架 → 动态切分注入 → 结构校验 → 冒烟。
# 配置文件要求: 首行 /* ===CARD-CONFIG=== ... */ 必须以 */ 闭合，随后 var CARD = {...};
#              末行 /* ===CARD-CONFIG=== */
# 防呆由来: 首行注释未闭合会把整个 var CARD 吞进注释，编译不报错、运行才报
#          Can't find variable: CARD（2026-09-20 实踩，6 步才定位），故前置剥离注释校验。
set -euo pipefail
CFG="${1:?用法: build_card.sh <配置.js> <输出.html> [骨架路径]}"
OUT="${2:?缺输出路径}"
HERE="$(cd "$(dirname "$0")" && pwd)"
SKEL="${3:-$HERE/answer_card.html}"
[ -f "$CFG" ] || { echo "配置不存在: $CFG" >&2; exit 1; }
[ -f "$SKEL" ] || { echo "骨架不存在: $SKEL" >&2; exit 1; }

# 0) 防呆: 剥离 /* */ 注释后 var CARD 与 questions 必须仍存活
STRIPPED=$(perl -0777 -pe 's{/\*.*?\*/}{}gs' "$CFG")
echo "$STRIPPED" | grep -q 'var CARD' || {
  echo "防呆拦截: 配置块注释未闭合——首行 /* ===CARD-CONFIG=== ... 必须以 */ 结尾，否则整个 var CARD 被吞进注释" >&2; exit 1; }
echo "$STRIPPED" | grep -q 'questions' || {
  echo "防呆拦截: 剥注释后未见 questions 数组，配置不完整" >&2; exit 1; }

cp "$SKEL" "$OUT"
SCRIPT_LINE=$(grep -nE '^<script>' "$OUT" | head -1 | cut -d: -f1)
CLOSE_LINE=$(grep -n '===CARD-CONFIG=== \*/' "$OUT" | tail -1 | cut -d: -f1)
[ -n "$SCRIPT_LINE" ] && [ -n "$CLOSE_LINE" ] || { echo "骨架标记缺失（^<script> 或 ===CARD-CONFIG=== */）" >&2; exit 1; }
head -n "$SCRIPT_LINE" "$OUT" > "$OUT.tmp"
cat "$CFG" >> "$OUT.tmp"
tail -n "+$((CLOSE_LINE+1))" "$OUT" >> "$OUT.tmp"
mv "$OUT.tmp" "$OUT"

# 结构校验
N=$(grep -c '^var CARD' "$OUT" || true)
[ "$N" = "1" ] || { echo "结构校验失败: ^var CARD 出现 $N 次（应为 1）" >&2; exit 1; }
for fn in conclOf conclStr conclKind build; do
  grep -q "function $fn" "$OUT" || { echo "结构校验失败: 缺函数 $fn" >&2; exit 1; }
done

# 冒烟（向导状态机贪心收敛）
bash "$HERE/smoke_test.sh" "$OUT"
