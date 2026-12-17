// © Sun Xinghao, Esq. · Dacheng Law Offices (author affiliation) · CC BY-NC 4.0
<script>
/* 报告页 iframe 自适应高度 —— 标准可复用片段（cp 进报告 </body> 前）。
 * 用法：报告页里内联定位卡的 iframe 写成 <iframe id="card" srcdoc="…"></iframe>（不设 min-height），
 *      本片段按内容容器真实高度精确设高，杜绝“空框无限撑大”。
 * 关键坑：勿用 body.scrollHeight + 常量累加，勿 ResizeObserver 观察 body——iframe 高与被观察元素互为因果会正反馈越刷越大。
 * 正确：量 .wrap 的 getBoundingClientRect().height + body 上下 padding（与 iframe 高无关）；rAF 去抖、仅变化才赋值；RO 只观察 .wrap；超 max 则内部滚动。
 * 依赖：定位卡骨架最外层容器为 .wrap（answer_card.html 已如此）；若换骨架请同步改下方选择器。
 */
(function(){
  var f=document.getElementById('card');if(!f)return;
  var last=0, raf=0, MAX=1400;
  function measure(){
    raf=0;
    try{
      var d=f.contentWindow.document;
      var w=d.querySelector('.wrap')||d.body;
      var cs=d.defaultView.getComputedStyle(d.body);
      var pad=(parseFloat(cs.paddingTop)||0)+(parseFloat(cs.paddingBottom)||0);
      var h=Math.ceil(w.getBoundingClientRect().height)+pad+2;
      if(h<120)h=120;
      if(h>MAX){h=MAX;}
      if(h!==last){last=h;f.style.height=h+'px';}
    }catch(e){}
  }
  function schedule(){if(!raf)raf=requestAnimationFrame(measure);}
  f.addEventListener('load',function(){f.contentWindow.document.body.style.overflowY='auto';measure();setTimeout(schedule,250);});
  try{ new ResizeObserver(schedule).observe(f.contentWindow.document.querySelector('.wrap')||f.contentWindow.document.body); }catch(e){}
  document.addEventListener('click',schedule,true);
})();
</script>
