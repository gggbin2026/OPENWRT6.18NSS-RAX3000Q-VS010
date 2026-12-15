// R151 · 高级后台综合 UI 修复（浏览器端，零轮询、零常驻、零新增端点）
// 由 luci-fix 既有「非 *.ut 模板」注入点加载，与 nwrt-port-status.js 同款。
// ① 中文兜底：i18n 包未随固件编出时 LuCI 回落英文（实机 Status/System/Hostname…），
//    只替换可见文本节点，不改表单 name/value/uci，不影响 dispatcher。
// ② 白色控件 DOM 兜底：CSS 之外再把 inline style 白底强行压掉（ucode 动态控件）。
// ③ 5G 功率双值：出厂配置 28 dBm / iw 实测 23 dBm（CN regdb 钳制），
//    补一行口径说明，不再只显「当前功率: 23 dBm」一个数。
(function(){
  if(document.body && document.body.classList.contains('nw-ui')) return;
  var MAP = {
    'Status':'状态','System':'系统','Network':'网络','Overview':'概览',
    'Routing':'路由','Firewall':'防火墙','System Log':'系统日志','Processes':'进程',
    'Channel Analysis':'信道分析','Realtime Graphs':'实时图表',
    'Administration':'管理权','Software':'软件包','Startup':'启动项',
    'Scheduled Tasks':'计划任务','Mount Points':'挂载点','Terminal':'终端',
    'Backup / Flash Firmware':'备份/升级固件','File Manager':'文件管理',
    'Reboot':'重启','PowerOff':'关机','Services':'服务','Control':'控制',
    'General Settings':'常规设置','Logging':'日志','Time Synchronization':'时间同步',
    'Language and Style':'语言和界面','System Properties':'系统属性',
    'Enable NTP client':'启用 NTP 客户端','Provide NTP server':'提供 NTP 服务',
    'Bind NTP server':'绑定 NTP 服务','Use DHCP advertised servers':'使用 DHCP 通告的服务器',
    'NTP server candidates':'NTP 服务器候选','Hostname':'主机名','Model':'机型',
    'Architecture':'架构','Target Platform':'目标平台','Firmware Version':'固件版本',
    'Kernel Version':'内核版本','Local Time':'本地时间','Uptime':'运行时间',
    'Load Average':'负载均值','Memory':'内存','Total Available':'总可用',
    'Log in':'登录','Authorization Required':'需要授权',
    'Here you can configure the basic aspects of your device like its hostname or the timezone.':
      '在此配置设备的基本属性，如主机名与时区。'
  };
  var seen = 0;
  function isZh(){ return /zh/i.test(document.documentElement.lang||'')
      || /[\u4e00-\u9fa5]/.test((document.querySelector('#topmenu')||document.body).textContent||''); }
  function walk(node){
    var it=document.createTreeWalker(node,NodeFilter.SHOW_TEXT,null,false),n;
    while((n=it.nextNode())){
      var p=n.parentNode; if(!p) continue;
      var tag=p.nodeName;
      if(tag==='SCRIPT'||tag==='STYLE'||tag==='OPTION'||tag==='TEXTAREA') continue;
      var t=n.nodeValue||'', k=t.replace(/\s+/g,' ').trim();
      if(MAP[k]){ n.nodeValue=t.replace(k,MAP[k]); seen++; }
      // ③ 功率：只显实测一个数 → 双值 + 口径
      if(t.indexOf('当前功率')>=0){
        n.nodeValue=t.replace(/当前功率[:：]\s*(\d+)\s*dBm/,
          '当前功率: 出厂配置 28 dBm / iw 实测 $1 dBm（CN 法规钳制时以 iw 实测为准）');
      }
    }
  }
  function dewhite(){
    var els=document.querySelectorAll('input,select,textarea,.cbi-input-text,.cbi-input-select,.cbi-dropdown,.cbi-value-field');
    for(var i=0;i<els.length;i++){ var e=els[i];
      var bg=(e.style&&e.style.backgroundColor)||'';
      if(/white|#fff|rgb\(255,\s*255,\s*255\)/i.test(bg)){
        e.style.setProperty('background-color','#132033','important');
        e.style.setProperty('color','#e8eef7','important');
      }
    }
  }
  function powNote(){
    // 功率行后补一行「配置/实测/EIRP」口径，避免只剩 23 一个数
    var cells=document.querySelectorAll('.cbi-section-table td,.cbi-value-field,dd');
    for(var i=0;i<cells.length;i++){
      var e=cells[i]; if(e.dataset&&e.dataset.r151pow) continue;
      var t=(e.textContent||'');
      if(t.indexOf('出厂配置 28 dBm / iw 实测')<0) continue;
      if(e.dataset) e.dataset.r151pow='1';
      var d=document.createElement('div');
      d.className='r151-pow-note';
      d.style.cssText='font-size:11px;line-height:1.7;color:#8fa3bd;margin-top:5px';
      d.textContent='5G 射频：信道 auto / HE160 / 出厂 28 dBm；iw 实测受 CN regdb 与 BDF CTL 钳制，EIRP 以实测为准（不伪装硬件能力）';
      e.appendChild(d);
    }
  }
  function run(){
    if(!isZh()) walk(document.body);
    dewhite(); powNote();
  }
  if(document.readyState==='loading') document.addEventListener('DOMContentLoaded',run);
  else run();
  // ucode 动态渲染的表格/表单：只观察，不轮询
  if(window.MutationObserver){
    var mo=new MutationObserver(function(ms){
      var hit=false;
      for(var i=0;i<ms.length;i++) if(ms[i].addedNodes&&ms[i].addedNodes.length) hit=true;
      if(hit) run();
    });
    mo.observe(document.documentElement,{childList:true,subtree:true});
  }
})();
