/* R126/R140/R141 · LuCI 状态总览「端口状态 / Port status」按 sysfs 真值补连接状态 + 速率 + 上下行字节
   · 纯前端、零依赖、零定时器、零常驻；只在找到端口卡容器时工作，找不到静默退出。
   · 真值来自 /cgi-bin/nwrt-state?light=1 的 port_detail 字段
     （name=carrier:speed:duplex:rx:tx，内核从 PHY 读的协商真值；-1/非数字留空，绝不推测）。
   · NSS 硬件卸载报文不进 Linux 计数器，▲▼ 字节只是参考，判速以 eth0/eth1 + NSS debugfs 为准。
   🔴 不改 ucode *.ut 模板、不覆盖上游 JS、不写 UCI、不新增设备端进程。 */
(function(){
  var SEL='[id*="port"],[class*="port-status"],[class*="portstatus"],.ifacebox,.cbi-section,.panel,.card';
  function qa(s,r){ return Array.prototype.slice.call((r||document).querySelectorAll(s)); }
  function parse(t){
    var o={}; String(t||'').split(/[\r\n]+/).forEach(function(L){
      var i=L.indexOf('\t'); if(i>0) o[L.slice(0,i)]=L.slice(i+1);
    }); return o;
  }
  /* R139 · 累计字节按二进制 MiB/KiB（与 human() / LuCI / meminfo 同口径） */
  function human(n){
    n=Number(n)||0;
    if(n>=1048576) return (n/1048576).toFixed(1)+' MiB';
    if(n>=1024) return (n/1024).toFixed(1)+' KiB';
    return n+' B';
  }
  function cards(){
    // ① 优先找「端口状态 / Port status」标题之后的卡片组
    var hs=qa('h1,h2,h3,h4,legend,.cbi-section-title,.panel-title,.section-title');
    for(var i=0;i<hs.length;i++){
      if(!/端口状态|Port\s*status/i.test(hs[i].textContent||'')) continue;
      var box=hs[i].parentElement||hs[i];
      var cs=qa(SEL,box).filter(function(c){return c!==box;});
      if(!cs.length){
        var nx=hs[i].nextElementSibling;
        if(nx) cs=qa(SEL,nx);
        if(!cs.length && nx) cs=qa('.ifacebox,.cbi-section,.panel,.card,div',nx).slice(0,4);
      }
      if(cs.length) return cs.slice(0,4);
    }
    // ② 兜底：全页按 id / class 含 port 的候选容器
    var all=qa(SEL).filter(function(c){
      var k=(c.id||'')+' '+(c.className||'');
      return /port/i.test(k) || c.classList.contains('ifacebox');
    });
    return all.slice(0,4);
  }
  /* R139/R140/R141 · 三态 + 实际速率；R141 起整行恒绿，红色只给速率片段 */
  function label(d){
    if(d.c!=='1' && d.c!=='0') return {cls:'nw-port-down',txt:'状态不可测',rate:'',slow:false};
    if(d.c!=='1') return {cls:'nw-port-down',txt:'未连接',rate:'',slow:false};
    var n=Number(d.sp)||0, s='', du=(d.du==='full')?' 全双工':((d.du==='half')?' 半双工':'');
    if(n>0 && d.sp!=='-1') s=(n>=1000?(n/1000)+'G':n+'M');
    return {cls:'nw-port-state',txt:'已连接',
            rate:s?(s+du):'速率不可测',
            slow:(n>0 && n<1000)};
  }
  function paint(o){
    var cs=cards(); if(!cs.length) return;
    var det=String(o.port_detail||'').split(';'), byname={}, order=[];
    det.forEach(function(x){
      if(!x) return; var kv=x.split('='), a=(kv[1]||'').split(':');
      byname[kv[0]]={c:a[0]||'0',sp:a[1]||'',du:a[2]||'',rx:a[3]||'0',tx:a[4]||'0'};
      order.push(kv[0]);
    });
    if(!order.length) return;
    var slowList=[];
    cs.forEach(function(card,idx){
      var name=order[idx]||order[0];
      // 卡片文字里若已写端口名，用名字对齐；否则按 4 口顺序
      var txt=card.textContent||'';
      for(var j=0;j<order.length;j++) if(txt.indexOf(order[j])>=0){name=order[j];break;}
      var d=byname[name]; if(!d) return;
      var st=label(d);
      var old=card.querySelector('.nw-port-state,.nw-port-down');
      if(old) old.parentNode.removeChild(old);
      var el=document.createElement('div');
      // R141 · 行恒绿（nw-port-state），只有速率片段可红；已连接什么时候都绿色
      el.className=st.cls;
      el.style.cssText='margin-top:6px;font-size:11.5px;line-height:1.6';
      var rateHtml=st.rate
        ? ' · <span'+(st.slow?' class="nw-port-slow"':'')+'>'+es(st.rate)+'</span>' : '';
      el.innerHTML=es(name)+' · '+es(st.txt)+rateHtml
        +' · ▲ '+human(d.rx)+' / ▼ '+human(d.tx);
      if(st.slow){
        slowList.push(name+' '+st.rate);
        var nt=document.createElement('div');
        nt.className='nw-port-slow-note';
        nt.textContent='⚠ 低于 1G 提示：'+name+' 实际速率 '+st.rate+'（已连接保持绿色）';
        el.appendChild(nt);
      }
      card.appendChild(el);
    });
    // R141 · 三界面之一：状态总览整页提示条（有降速口逐口列出，无则常态口径提示）
    var old=document.getElementById('nwPortSlowAlert');
    if(old && old.parentNode) old.parentNode.removeChild(old);
    var al=document.createElement('div');
    al.id='nwPortSlowAlert'; al.className='nw-port-slow-alert';
    al.textContent=slowList.length
      ? '⚠ 低于 1G 提示：'+slowList.join('、')+' 协商速率低于 1G（已连接状态恒绿）；三界面都会提示'
      : '当前无低于 1G 的已连接口 · 低于 1G 会标红并提示，已连接恒绿';
    (cs[0].parentNode||document.body).appendChild(al);
  }
  function es(s){return String(s==null?'':s).replace(/[&<>"]/g,function(c){
    return {'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c];});}
  function boot(){
    fetch('/cgi-bin/nwrt-state?light=1',{credentials:'same-origin',cache:'no-store'})
      .then(function(r){ if(!r.ok) throw 0; return r.text(); })
      .then(function(t){ paint(parse(t)); })
      .catch(function(){ /* 端点不可用：保持上游原样，不伪造 */ });
  }
  if(document.readyState==='loading') document.addEventListener('DOMContentLoaded',boot,{once:true});
  else boot();
})();
