#!/bin/bash
# Licensed CC BY-NC 4.0 by Sun Xinghao, Esq. · Dacheng Law Offices (author affiliation)
# 用法: smoke_test.sh <定位卡HTML路径>
# 向导（逐步问答式）状态机冒烟：不再逐 DOM 点击，而是把 <script> 载入带 DOM 桩的沙箱，
# 用"每题选第一个选项"的贪心策略驱动 nextOpen/give/ansString，验证：
#   1) 脚本可编译、build() 不抛错；
#   2) 沿贪心路径能在有限步内走到 END（分支收敛、无死循环、无卡住的题）；
#   3) 打印收敛时的答案串，供人工核对是否定位到某管制编码或"未落入"。
# 依赖：awk、osascript（不依赖 python3/node）。
set -e
html="$1"
[ -f "$html" ] || { echo "文件不存在: $html"; exit 1; }
d=/tmp/dcc_smoke; mkdir -p "$d"
awk '/<script>/{f=1;next} /<\/script>/{f=0} f' "$html" > "$d/card.js"
[ -s "$d/card.js" ] || { echo "未提取到 <script>，骨架可能被改坏"; exit 1; }

cat > "$d/harness.js" <<'JSEOF'
ObjC.import("Foundation");
function EL(){ return { textContent:"", innerHTML:"", value:"", style:{}, dataset:{},
  classList:{add:function(){},remove:function(){},contains:function(){return false},toggle:function(){}},
  appendChild:function(){},addEventListener:function(){},querySelector:function(){return null},
  querySelectorAll:function(){return []},scrollIntoView:function(){} }; }
function mkDoc(){ return {getElementById:EL,createElement:EL,querySelector:function(){return null},
  querySelectorAll:function(){return []},addEventListener:function(){},body:EL()}; }
var navigator={}; var window={scrollTo:function(){},addEventListener:function(){}};
var src = $.NSString.stringWithContentsOfFileEncodingError("/tmp/dcc_smoke/card.js", $.NSUTF8StringEncoding, null).js;
var make = new Function("document","navigator","window", src +
  "\n;return {reset:function(){answers={};confirmed={};},"+
  "next:function(){var q=nextOpen();return q?{id:q.id,type:q.type,first:(q.opts&&q.opts[0])?q.opts[0][0]:null}:null;},"+
  "give:function(id,type,v){answers[id]=(type==='multi')?[v]:v;confirmed[id]=true;},"+
  "str:ansString,count:function(){return CARD.questions.length;}};");
// 正向贪心：每题选第一选项直到 END
function greedy(){ var api=make(mkDoc(),navigator,window); api.reset(); var steps=0,cur,guard=0;
  while((cur=api.next()) && guard++<500){ api.give(cur.id,cur.type,cur.first); steps++; }
  return {end:(cur===null),steps:steps,ans:api.str()}; }
var g1=greedy();
var out={ "题目数":make(mkDoc(),navigator,window).count(),
  "贪心步数":g1.steps, "走到END":g1.end, "答案串":g1.ans,
  "结论": g1.end ? "PASS：状态机沿贪心路径收敛，无死循环" : "FAIL：未收敛（分叉或 cond 有误）" };
JSON.stringify(out,null,1);
JSEOF

res="$(osascript -l JavaScript "$d/harness.js")"
echo "$res"
echo "$res" | grep -q '"结论": "PASS' || { echo "冒烟未通过"; exit 1; }
echo "smoke OK"
