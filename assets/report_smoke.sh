#!/bin/bash
# 游刃辨物 © 孙兴豪 · 北京大成律师事务所〔作者执业机构〕 · 署名-非商业 CC BY-NC 4.0
# report_smoke.sh —— 报告页整页自检（结构 + 脚本回编）。
# 用法: report_smoke.sh <报告.html> [独立定位卡.html]
# 任一硬项失败即 exit 1。可机检项自动过；编译校验依赖 osascript(不可用则跳过并提示)。
set -uo pipefail
REP="${1:?用法: report_smoke.sh <report.html> [card.html]}"
CARD="${2:-}"
[ -f "$REP" ] || { echo "✗ 报告不存在: $REP"; exit 1; }
fail=0; ok(){ echo "  ✓ $1"; }
no(){ echo "  ✗ $1"; fail=1; }

# 分模式判定：表②·用途要件段存在＝命中版(有定位卡)；不存在＝nomatch(搜不到物项，改出「定性」框)
if grep -q '表② · 用途要件' "$REP"; then
  MODE="hit"; ok "模式判定: 命中版(表②＋定位卡)"
else
  MODE="nomatch"; ok "模式判定: nomatch(搜不到物项，剥离表②＋定位卡)"
fi
# 恒定四段（物项名称 / 管制清单分析 / 进一步分析 / 全面管制条款；nomatch 时表①去编号只留「管制清单分析」，命中版含「表① ·」前缀亦命中此串）
for s in 物项名称 管制清单分析 进一步分析 全面管制; do
  grep -q "$s" "$REP" && ok "段落存在: $s" || no "缺段落: $s"
done
if [ "$MODE" = "hit" ]; then
  for s in 表② 管制编码定位卡; do
    grep -q "$s" "$REP" && ok "段落存在: $s" || no "缺段落: $s"
  done
  # iframe + 单一 srcdoc
  grep -q 'id="card"' "$REP" && ok 'iframe id="card" 在位' || no 'iframe 缺 id="card"'
  n=$(grep -o 'srcdoc=' "$REP" | wc -l | tr -d ' ')
  [ "$n" = "1" ] && ok "srcdoc 恰好 1 处" || no "srcdoc 应为 1，实为 $n"
  # 内层卡片 CARD 数
  cn=$(grep -o 'var CARD' "$REP" | wc -l | tr -d ' ')
  [ "$cn" = "1" ] && ok '内联定位卡 var CARD = 1' || no "var CARD 出现 $cn 次(应 1)"
  grep -q 'id="qualsec"' "$REP" && no '命中版仍残留「定性」独立框(应剥离)' || ok '命中版已剥离定性框'
else
  # nomatch：定性须是独立于表①的第二个平级框(QUALSEC)、且表②/定位卡已剥离
  grep -q 'id="qualsec"' "$REP" && ok '「定性」独立框在位(qualsec)' || no 'nomatch 缺「定性」独立框(应有 id="qualsec" 平级段，非嵌进表①)'
  grep -q 'id="card"' "$REP" && no 'nomatch 仍残留定位卡 iframe(应剥离)' || ok 'nomatch 已剥离定位卡段'
  grep -q '表② · 用途要件' "$REP" && no 'nomatch 仍残留表②·用途要件段(应剥离)' || ok 'nomatch 已剥离表②段'
  grep -Eq '>\s*表①\s*·?\s*管制清单分析' "$REP" && no 'nomatch 表①标题未去掉编号(应只写「管制清单分析」)' || ok 'nomatch 表①已去编号→「管制清单分析」'
fi
# 自适应脚本已焊入且非老写法
grep -q 'getBoundingClientRect' "$REP" && grep -q 'requestAnimationFrame' "$REP" \
  && ok '自适应脚本为新版(getBoundingClientRect+rAF)' || no '自适应脚本疑似旧版/缺失(应含 getBoundingClientRect+requestAnimationFrame)'
# 自适应脚本：只在内层卡正文 + 外层 resize 区判；scrollHeight 累加坏味只扫 </iframe> 之后的外层脚本
awk '/<\/iframe>/{f=1} f' "$REP" > /tmp/.rpt_outer.$$ 2>/dev/null || cp "$REP" /tmp/.rpt_outer.$$
grep -q 'scrollHeight' /tmp/.rpt_outer.$$ \
  && no '外层 resize 残留老写法 scrollHeight 累加' || ok '外层无 scrollHeight 累加写法'
rm -f /tmp/.rpt_outer.$$
# 无残留占位符
grep -q '{{' "$REP" && no '残留未填占位符 {{...}}' || ok '无未填占位符'
# 无跨文件外链(app 预览会白屏)
grep -Eq '(src|href)="\./' "$REP" && no '存在跨文件相对链接 ./ → app 预览白屏风险' || ok '无跨文件相对外链(自包含)'

# 时效胶囊（2026-12-11 用户定稿防复发）：报告壳定义了 .pill + .p-on(现行绿)/.p-sus(暂停橙)/.p-off(废止红)。
# 表①时效单元格一律须写 <span class="pill p-on|p-sus|p-off">现行有效/暂停…/已废止</span>；
# 裸文本或误用壳未定义的 class="ok" 会静默降级成普通文字（首版即踩此坑）。以下硬项任一不过即 exit 1。
if grep -Eq '>(现行有效|已废止|暂停)' "$REP"; then
  grep -q 'class="ok"' "$REP" \
    && no '时效单元格误用未定义 class="ok"（应为 class="pill p-on/p-sus/p-off"）' || ok '时效未误用 class="ok"'
  grep -Eq '<td>[[:space:]]*(现行有效|已废止|暂停)' "$REP" \
    && no '时效裸文本未包进 pill 胶囊（应为 <span class="pill …">…</span>）' || ok '时效标签已包进 <span class="pill">'
  grep -Eq 'class="pill p-(on|sus|off)"' "$REP" \
    && ok '时效色标 pill 类在位' || no '存在时效标签但整页无 pill 色标类'
fi

# 编译校验：抽内层 srcdoc script + 外层 resize script 各 new Function 编一遍
if command -v osascript >/dev/null 2>&1; then
  TMPJ="$(mktemp /tmp/rpt_chk_XXXX)"
  cat > "$TMPJ" <<'JXA'
ObjC.import('Foundation');
function rd(p){return ObjC.unwrap($.NSString.stringWithContentsOfFileEncodingError(p,$.NSUTF8StringEncoding,null)).toString();}
function chk(a){
  var rep=rd(a[0]); var out=[];
  var m=rep.match(/srcdoc="([\s\S]*?)"\s+scrolling/);
  if(!m) return 'SKIP (no srcdoc)';
  var inner=m[1].replace(/&quot;/g,'"').replace(/&amp;/g,'&');
  var sm=inner.match(/<script>([\s\S]*?)<\/script>/);
  try{ new Function(sm[1]); out.push('inner-card:OK'); }catch(e){ out.push('inner:FAIL '+e); }
  var om=rep.match(/<\/iframe>[\s\S]*?<script>([\s\S]*?)<\/script>/);
  try{ new Function(om[1]); out.push('outer-resize:OK'); }catch(e){ out.push('outer:FAIL '+e); }
  return out.join(' | ');
}
JXA
  printf '\nchk(["%s"]);\n' "$REP" >> "$TMPJ"
  RES=$(osascript -l JavaScript "$TMPJ" 2>&1 || true); rm -f "$TMPJ"
  echo "  • 回编: $RES"
  case "$RES" in
    *FAIL*) no "脚本回编未通过";;
    *OK*)   ok "内层+外层脚本回编通过";;
    *)      : ;;  # SKIP 等，不判失败
  esac
else
  echo "  • (跳过回编校验：无 osascript；请人工确认脚本可运行)"
fi

echo "----"
[ "$fail" = 0 ] && { echo "RESULT: PASS ✅"; exit 0; } || { echo "RESULT: FAIL ❌"; exit 1; }
