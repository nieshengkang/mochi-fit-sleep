
const desk=document.querySelector('#desk'), params=new URLSearchParams(location.search);
const sys=os=>os==='ios'?'iOS':'Android', num=n=>String(n).padStart(2,'0');
const notes=[
 '先看今日，也可以直接去运动。登录和配对各有一个入口。',
 '登录可走微信或账号密码。iOS 同时展示通过 Apple 登录的设计建议。',
 '这一步发生在微信小程序中。核对设备和请求时间后，返回原 App 确认身份。',
 '账号名登录，保留快捷登录、注册与忘记密码入口。',
 '建议注册时可选填找回邮箱，验证邮箱后才能用于重设密码。',
 '展示已验证邮箱的找回方式。没有绑定邮箱时，需先核实账号归属。',
 '蓝牙扫描示意。核对设备尾号后，在手环上确认配对。',
 '只开一两项，可预览所选指标。全开后查看手环详情，全关后进入纯计时。其他页面为独立示例。',
 '已授权四项的样例。展示设备状态与数据源，可从这里开始运动。',
 '区分全天活动消耗和本次运动消耗，晨记仍来自用户填写。',
 '保留六种快捷运动。点击任一运动，查看对应煤球和适合该项目的指标。',
 '点击手环状态可查看断连样例。右侧结束键可预览报告，计时和心率为静态示例。',
 '断连后保留运动计时，缺测区间不补零。点击重新连接可回到实时示例。',
 '户外慢跑报告示例。活动消耗来自设备估算，曲线只展示有数据的时段。',
 '按自然周查看有效运动时长与消耗，点户外慢跑查看报告。',
 '设备、数据权限、登录方式分开管理。保留了原有的煤球装扮入口。',
 '微信与账号密码可属于同一账号。绑定和解绑都需要验证身份。',
 '读取手环数据与保存个人记录各自授权。可以单独关掉其中一项。',
 '沿用午夜星蓝与原版睡前场景。轻触昨晚记录，查看晨记。',
 '晨记记录醒来感受和自填的卧床时间。手环指标不用于推断睡眠分期。'
];
function board(kind,os){
 const core=kind==='core',first=kind==='A';
 const seq=core?[[2,'ios'],[7,'android'],[12,'ios'],[14,'android']]:Array.from({length:10},(_,i)=>[i+(first?1:11),os]);
 return `<div class="paper"><div class="paperhead"><div><h1>${core?'煤球运动睡眠助手 · 手机 App':sys(os)+'　/　'+(first?'账号登录与手环配对':'运动记录与日常陪伴')}</h1>
 <p>${core?'从登录、连接手环到完成一次户外慢跑':first?'访客首页　 /　 微信小程序确认　 /　 密码注册与找回　 /　 数据读取授权':'实时运动与断连　 /　 单次报告与周趋势　 /　 账号与隐私　 /　 助眠与晨记'}</p></div>
 <div class="platebrand">${cat('mood_greet')}<div>${core?'iOS  ×  Android':'煤球运动睡眠助手'}<small>概念设计　·　数据为示例</small></div></div></div>
 <div class="boards ${core?'core':''}">${seq.map(([n,p],i)=>`<figure>${plate(n,p)}<figcaption><span>${num(core?i+1:n)}</span>${core?['选择登录方式','连接运动手环','运动中的心率与消耗','本次运动报告'][i]:screenNames[n-1]}<small>${n===3?'微信小程序':sys(p)}</small></figcaption></figure>`).join('')}</div></div>`
}
let pageNo=1,platform='ios',runIndex=2,onlyTimer=false,paused=false;
function scalePhone(){
 const mobile=innerWidth<=878;
 const maxW=innerWidth-(mobile?22:innerWidth>1030?650:475);
 document.documentElement.style.setProperty('--scale',Math.min(1,maxW/390,(innerHeight-(mobile?65:40))/844));
}
function show(){
 const match=location.hash.match(/^#(ios|android)\/([1-9]|1[0-9]|20)$/);
 pageNo=match?Number(match[2]):1;platform=match?match[1]:'ios';
 const n=pageNo,i=n-1,grp=Math.floor(i/5);
 const menu=groupNames.map((name,g)=>`<label>${name}</label>${screenNames.slice(g*5,g*5+5).map((tx,k)=>{const j=g*5+k+1;return go(j,n===j?'active':'','<span>'+num(j)+'</span>'+tx)}).join('')}`).join('');
 const frame=plate(n,platform,runIndex,onlyTimer,paused);
 desk.innerHTML=`<div class="viewer">
 <aside class="toc"><div class="logo">${cat()}煤球运动睡眠助手</div>${go('menu','closeMenu',ico('close'))}${menu}</aside>
 <div class="mini-tools">${go('menu','','目录　'+num(n)+'/20')}${go('platform','toggleplatform',sys(platform))}${go('prev','','上一页')}${go('next','','下一页')}</div>
 <div class="frame">${frame}</div>
 <aside class="details"><div class="platform">${['ios','android'].map(p=>go(p,p===platform?'chosen':'',sys(p))).join('')}</div>
 <label>${groupNames[grp]}　/　${num(n)} · 20</label><h2>${screenNames[i]}</h2><p>${notes[i]}</p>
 ${n===12?`<div class="variants"><b>切换手环能力</b>${go('full','','实时心率和消耗')}${go('defer','','消耗结束后同步')}${go('timerOnly','','不连接手环')}</div>`:''}
 <div class="turner">${go('prev','',ico('back',14)+'上一页')}${go('next','','下一页'+ico('next',14))}</div>
 <small>App 概念图集 · 示例数据<br>点击页面或用方向键切换。授权和表单仅作展示，不读取设备，不收集账号信息。</small></aside></div>`;
 scalePhone();
 const active=document.querySelector('.toc .active'),toc=active.parentElement;
 if(active.getBoundingClientRect().bottom>toc.getBoundingClientRect().bottom)toc.scrollTop=active.offsetTop-toc.offsetTop-toc.clientHeight/2;
}
function jump(n,os=platform){
 const nextHash='#'+os+'/'+n;
 if(location.hash===nextHash)show();else location.hash=nextHash;
}
const hints={
 terms:['用户协议','图集仅演示协议入口。真实条款与适用地区需在发布前确认。'],
 privacy:['隐私政策','健康数据项目、用途与保存方式需逐项说明。这里不会请求任何系统权限。'],
 apple:['通过 Apple 登录','实机上将使用系统授权面板。用户取消后停留在原页面。',7,'查看配对页'],
 request:['登录请求','请核对设备和请求时间。若不是你本人发起，请取消登录。',2,'取消登录'],
 expired:['未能返回 App','回到发起登录的手机重新确认。若微信不可用或请求过期，可用账号密码登录。',4,'账号密码登录'],
 code:['发送验证码','只向已绑定且验证过的邮箱发送。图集不会发出邮件。'],
 help:['未绑定找回邮箱','可先用已绑定的微信登录，再到账号与安全中验证邮箱。',2,'其他登录方式'],
 support:['连接前请确认','检查蓝牙和系统权限，并确认手环未被其他应用占用。实时心率和消耗须逐型号验证，图中设备为示意。'],
 health:['健康平台同步','需另行申请系统授权。同步的数据可能延迟，和蓝牙实时读数分开展示。'],
 unlink:['解除手环配对？','解除后停止读取手环，已保存的记录保留。',7,'查看重新配对'],
 finish:['结束本次运动？','图集提供一份完整的户外慢跑报告。此处不会写入运动记录。',14,'查看慢跑报告样例'],
 walk:['轻松走 · 10 分钟','本次活动消耗 44 千卡，平均心率 105 次/分。'],
 outfit:['煤球装扮','保留原版六件单选装扮。本图集聚焦账号、手环和运动。'],
 theme:['自动昼夜','沿用白天的暖白与夜间的星蓝。可前往助眠页查看夜间效果。',19,'查看夜间页面'],
 unbind:['解除微信绑定？','需要先验证身份，并确认还有可用登录方式。本图集不会解绑任何账号。'],
 erase:['注销账号','正式操作需要验证身份，说明数据范围和后果，并再次确认。此处只展示入口。'],
 player:['雨声与猫呼噜','保留睡前定时听音。这里预览次日晨记，不播放音频。',20,'查看次日晨记'],
 time:['编辑卧床时间','23:15 上床，次日 07:00 起床，共 7 小时 45 分钟。由用户自行填写。'],
 login:['查看登录后的样例','本页仅展示表单样式，不会读取账号、验证密码或提交协议。',7,'查看添加手环'],
 consent:['阅读并同意协议','请先勾选页面底部的协议，再预览登录流程。仅为界面演示。']
};
function sheet(key){
 const [name,desc,to,btn]=hints[key];
 document.querySelector('.shade')?.remove();
 document.querySelector('.phone').insertAdjacentHTML('beforeend',`<div class="shade"><div class="sheet" role="dialog" aria-modal="true"><h2>${name}</h2><p>${desc}</p>${to?cta(to,btn):''}${cta('dismiss',to?'返回':'知道了','plain')}</div></div>`);
 document.querySelector('.sheet button').focus({preventScroll:true})
}
function resetIllustration(){
 access=[true,true,true,true];deferredEnergy=false;runIndex=2;onlyTimer=paused=false
}
function handle(e){
 if(e.target.matches('.shade')){e.target.remove();return}
 const b=e.target.closest('button');if(!b)return;
 if(b.hasAttribute('data-check')||b.hasAttribute('data-toggle')){
  const key=b.hasAttribute('data-toggle')?'aria-checked':'aria-pressed';
  b.setAttribute(key,b.getAttribute(key)!=='true');return
 }
 const to=b.dataset.go;
 if(!to)return;
 if(to==='menu'){document.querySelector('.toc').classList.toggle('menu');return}
 if(to==='prev'||to==='next'){resetIllustration();jump((pageNo+(to==='prev'?18:20))%20+1);return}
 if(to==='dismiss'){document.querySelector('.shade')?.remove();return}
 if(to==='platform'||to==='ios'||to==='android'){jump(pageNo,to==='platform'?(platform==='ios'?'android':'ios'):to);return}
 if(to==='mood'){document.querySelector('.picked').classList.remove('picked');b.classList.add('picked');return}
 if(to==='revoke'){document.querySelectorAll('.p18 .permissions:nth-of-type(2) [data-toggle]').forEach(el=>el.setAttribute('aria-checked','false'));return}
 if(to==='pause'){paused=!paused;show();return}
 if(to==='grant'){
  const choices=Array.from(document.querySelectorAll('.permissions [data-toggle]'),x=>x.getAttribute('aria-checked')==='true');
  resetIllustration();access=choices;
  onlyTimer=choices.every(v=>!v);
  jump(choices.every(Boolean)?9:12);return
 }
 if(['timerOnly','defer','full'].includes(to)){
  resetIllustration();onlyTimer=to==='timerOnly';deferredEnergy=to==='defer';
  if(deferredEnergy)access=[true,true,false,false];
  jump(12);return
 }
 if(to==='reconnect'){paused=false;onlyTimer=false;jump(12);return}
 if(to==='stretch'){resetIllustration();runIndex=1;jump(12);return}
 if(to==='apple'&&pageNo===2&&!document.querySelector('[data-check][aria-pressed=true]'))return sheet('consent');
 if(hints[to]){sheet(to);return}
 if(/^\d+$/.test(to)){
   if(b.closest('.phone')&&['3','7'].includes(to)&&[2,4,5].includes(pageNo)&&!b.closest('.sheet')){
    if(!document.querySelector('[data-check][aria-pressed=true]'))return sheet('consent');
    if(to==='7')return sheet('login')
   }
   if(b.closest('.toc')||b.hasAttribute('data-run')||![12,13].includes(Number(to))){resetIllustration();runIndex=Number(b.dataset.run??2)}
   if(to==='13')paused=false;
   jump(Number(to))
 }
}
if(params.has('board'))desk.innerHTML=board(params.get('board'),params.get('os')==='android'?'android':'ios');
else{
 show();
 addEventListener('resize',scalePhone);addEventListener('hashchange',show);desk.addEventListener('click',handle);
 addEventListener('keydown',e=>{
  if(e.key==='Escape'){document.querySelector('.shade')?.remove();document.querySelector('.toc')?.classList.remove('menu')}
  if(e.key==='ArrowRight'||e.key==='ArrowLeft')document.querySelector('.turner [data-go="'+(e.key==='ArrowRight'?'next':'prev')+'"]').click()
 });
}
