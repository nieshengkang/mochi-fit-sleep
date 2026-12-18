const WX=I.wechatBubbles();
const roles=['轻松走','睡前拉伸','户外慢跑','跳绳','力量训练','壶铃训练'];
const mins=[10,10,20,15,20,10];
const exPics=['ip/ip_sport_warmup','ui/workout_stretch','ui/workout_run','ui/workout_rope','ip/ip_sport_strength','ip/ip_sport_kettlebell'];
const titleDate='12月18日　星期五', sampleDevice='运动手环 · 3A';
function today(linked){
 const stat=(ic,name,pct,clr,body,txt,to)=>go(to,'card ringstat',`<b>${ic}${name}${next()}</b>
   <div class="ring" style="--angle:${pct*3.6}deg;--tone:${clr}"><div>${body}</div></div>
   <small>${txt}</small>`);
 return `${topHeader('早安 '+draw('sun'),btnWatch(linked),titleDate)}
 <div class="stack">
 <section class="card warm homehero">
   <label>${linked?'今日陪伴':'轻松开始'}</label>
   <h2>${linked?'完成两次运动，<br>歇一歇吧':'早上好，<br>一起走走吧'}</h2>
   <p>${linked?'拉伸一下，放松肩颈':'选一项喜欢的运动'}</p>
   <div class="bubble">${linked?'今天真棒！':'陪你动一动'}</div>
   ${cat(linked?'mood_victory':'mood_greet')}
   ${go(11,'tiny black',draw('step',18)+(linked?'看看运动':'开始运动')+ico('right',16))}
 </section>
 <div class="duo">
 ${stat(draw('step',22),linked?'今日步数':'今日运动',linked?80:0,'#11c28a',linked?'<strong>6,420</strong><small>步</small>':cat('sport_warmup'),linked?'手环 · 刚刚同步':'开始第一次运动',linked?15:11)}
 ${stat(draw('moon',21),'昨晚记录',linked?100:0,'#9b77f9',linked?'<strong>7<em>小时</em>45<em>分</em></strong><small>卧床时长</small>':cat('sleep_drowsy'),linked?'睡得不错':'记下醒来感受',20)}
 </div>
 ${linked?go(9,'card pulsecard',`${micro(ico('heart',16,'#f45468',true),'最新心率','76','次/分')}${plot([72,77,76,75,81,78,80,83,79,75,76],'#f65b76',44)}
   ${micro(ico('fire',17,'#ff9914',true),'活动消耗','286','千卡')}${next()}`):
   go(7,'card connectstrip',`${device()}<span class="grow"><b>连接运动手环</b><small>运动时看心率和活动消耗</small></span>${next()}`)}
 ${linked?go(19,'card slim',draw('moon')+'睡前放松 · 听雨声'+next()):go(2,'card slim',draw('saved')+'登录管理我的记录'+next())}
 </div>${nav(0,!linked)}`;
}
const consent=()=>`<div class="consent"><button type="button" data-check aria-label="同意协议" aria-pressed="false">${ico('ok',13)}</button>我已阅读并同意${textBtn('terms','用户协议')}和${textBtn('privacy','隐私政策')}</div>`;
const field=(icon,label,hint,right='')=>`<div class="field"><label>${label}</label><div>${ico(icon,20)}<span>${hint}</span>${right}</div></div>`;
function auth(n){
 if(n===2)return `<div class="skip">${textBtn(1,'先逛逛')}</div><section class="loginart">${sparks()}${cat()} </section>
   <center><h1>煤球运动睡眠助手</h1><p>白天轻盈运动，夜晚安心好眠</p></center>
   <div class="dock loginbuttons">${cta(3,WX+'微信小程序快捷登录','wechat')}
   ${android?'':cta('apple',apple+'通过 Apple 登录','black')}
   ${cta(4,ico('user',20)+'账号密码登录','plain')}
   ${textBtn(5,'注册新账号')}${consent()}</div>`;
 if(n===3)return `<div class="wxbar"><b>煤球运动睡眠助手</b>${go(2,'capsule',I.capsule())}</div>
  <section class="wxconfirm"><div class="wxart">${cat()}${I.wechatBubbles().replace('<svg','<svg class="wxlogo"')}</div>
   <h2>确认登录煤球 App？</h2><p>请确认是你本人发起的登录</p></section>
   <section class="card rows">${row(ico('phone'),'登录设备',android?'Android 手机':'iPhone','request')}
   ${row(ico('clock'),'请求时间','今天 09:41','request')}</section>
   <p class="note">本次仅用于确认账号身份，不会开启健康数据读取或记录保存。</p>
   <div class="dock">${cta(7,'确认登录并返回 App','wechat')}${cta(2,'取消登录','plain')}${textBtn('expired','无法返回 App？')}</div>`;
 const reg=n===5, forgot=n===6;
 const title=reg?'创建账号':forgot?'找回密码':'账号登录';
 return `${header('',n===4?2:4,textBtn(reg?4:5,reg?'去登录':'注册账号'))}
 <div class="authform">
 <section class="formhero"><h1>${title}</h1><p>${reg?'给自己取一个好记的账号名':forgot?'用已验证的邮箱重设密码':'欢迎回来，煤球在等你'}</p>${cat(forgot?'state_empty':reg?'mood_happy':'mood_greet')}</section>
 ${!forgot?field('user','账号',reg?'设置账号名':'输入账号名'):''}
 ${reg?field('mail','找回邮箱（选填）','输入邮箱地址'):''}
 ${forgot?field('mail','已绑定邮箱','输入找回邮箱')+field('lock','验证码','邮箱验证码',textBtn('code','获取验证码')):''}
 ${field('lock',forgot?'新密码':'密码',reg?'设置登录密码':forgot?'设置新密码':'输入密码',ico('eye',19))}
 ${reg||forgot?field('lock','确认密码','再次输入密码',ico('eye',19)):'<div class="righttext">'+textBtn(6,'忘记密码？')+'</div>'}
 ${forgot?'':consent()}
 ${cta(forgot?4:7,reg?'注册并登录':forgot?'重设密码':'登录')}
 ${n===4?go(3,'wechatalt',WX+'微信小程序快捷登录'):forgot?textBtn('help','没有绑定邮箱？'):textBtn(4,'已有账号，去登录')}
 </div>`;
}
const permitRows=on=>swrow(bit('heart','red'),'心率','运动中显示读数与变化曲线',on)+swrow(bit('fire','orange'),'活动消耗','读取设备估算的活动千卡',on)+swrow(bit('steps','green'),'步数与步频','用于走路和慢跑记录',on)+swrow(bit('distance','lilac'),'运动距离','用于计算里程和平均配速',on);
const advice=(title,desc)=>`<div class="advice">${draw('shield',22)}<span><b>${title}</b><small>${desc}</small></span></div>`;
function band(n){
 if(n===7)return `${header('添加手环',1,textBtn('support','兼容设备'))}
 <section class="radar"><i></i><i></i><i></i>${device()}<span>${ico('bt',24)}</span></section>
 <center><h2>发现附近的手环</h2><p>把手环靠近手机，核对设备尾号</p></center>
 <div class="stack">
  ${go(8,'card found',device()+'<div class="grow"><b>'+sampleDevice+'</b><small>信号良好　·　可直接连接</small></div><b class="tiny">连接</b>')}
  ${go('support','card slim',draw('book',21)+'没有找到手环？'+next())}
  <div class="hintcat">${cat('sport_remind')}<span>${android?'开启蓝牙并允许访问附近设备。':'打开蓝牙，允许煤球使用蓝牙。'}<br>在手环上确认配对。</span></div>
 </div>
 <div class="dock">${textBtn(1,'稍后再连')}</div>`;
 if(n===8)return `${header('健康数据授权',7)}
 <section class="card warm notice">${cat('sport_remind')}<div>${badge('手环已配对')}<h2>选择读取项目</h2><p>只读取你允许的数据</p></div></section>
 <div class="stack compact">${titleRow('手环数据','<small>可随时更改</small>')}
 <section class="card rows permissions">${permitRows(false)}</section>
 ${advice('读取和保存分开授权','只有开启记录保存后，才会把运动存入账号。')}</div>
 <div class="dock">${cta('grant','确认所选项目')}${textBtn('timerOnly','暂不读取，只用计时')}</div>`;
 return `${header('我的手环',10,textBtn('support','帮助'))}
 <section class="card warm gadget">${device()}${badge('已连接')}<h2>${sampleDevice}</h2>
 <div class="power"><i></i>82% 电量</div><small>最近同步　09:41</small></section>
 <div class="stack compact">
 <section class="card rows">${titleRow('实时读数',badge('接收中'))}
 <div class="lastline">${micro(ico('heart',16,'#ed4765',true),'心率','76','次/分')}${plot([79,72,75,74,76,80,76,77,74,76],'#fa516a',51)}</div>
 <div class="twofacts"><div>今日步数 <b>6,420</b> 步</div><div>活动消耗 <b>286</b> 千卡</div></div>
 </section>
 <section class="card rows">${row(draw('shield'),'读取权限','4 项已允许',18)}
 ${row(bit('sync','lilac'),'从 '+health()+' 同步','未开启','health')}
 ${row(bit('bt','blue'),'手环连接','蓝牙直连','support')}</section>
 </div>
 <div class="dock">${cta(11,'开始运动')}${textBtn('unlink','解除配对')}</div>`;
}

function sport(){
 return `${topHeader('运动打卡',btnWatch())}
 <div class="stack compact">
   <div class="weekline">${weekShort.map((d,i)=>`<span>${d}<i>${i<5?I.check():''}</i></span>`).join('')}</div>
   <section class="card warm sporthero">${cat('sport_warmup')}<p>本周打卡</p><div><b>5</b> 天　·　共 6 次</div>${go(12,'tiny','户外慢跑 20 分钟 '+ico('right',15),'data-run="2"')}</section>
   ${titleRow('快捷运动','<small>量力而行，感到不适就停下</small>')}
   <div class="exercises">${roles.map((name,i)=>go(12,'card exercise',picture(exPics[i]+'.webp','exip','煤球')+`<span class="grow"><b>${name}</b><small>${mins[i]} 分钟</small></span>${next()}`,`data-run="${i}"`)).join('')}</div>
   ${go(15,'card sporttrend',titleRow('本周运动时长','<b>95 <small>分钟</small> ›</b>')+weekBars([15,20,10,20,30,0,0]))}
 </div>${nav(1)}`
}
const beat=()=>ico('heart',18,'#f05168',true), flame=()=>ico('fire',18,'#ff951a',true);
const axis=(a,b,c)=>`<div class="axis"><span>${a}</span><span>${b}</span><span>${c}</span></div>`;
const dim=(v,u)=>`<b>${v}</b><small>${u}</small>`;
const facts=(items)=>`<div class="facts">${items.map(([label,val,u])=>`<div><span>${label}</span>${dim(val,u)}</div>`).join('')}</div>`;
let access=[true,true,true,true], deferredEnergy=false;
const runData=[
 ['0.56','10′21″','118','107','38'],['—','—','—','90','25'],
 ['1.63','7′01″','166','142','99'],['—','—','—','148','83'],
 ['—','—','—','126','67'],['—','—','—','131','50']];
function live(gap=false,index=2,only=false,paused=false){
 const running=index===2||index===0, reading=!gap&&!only&&!paused;
 const elapsed=mins[index]===10?'05:48':'11:24';
 const remain=mins[index]===10?'04:12':index===3?'03:36':'08:36';
 const [distance,pace,cadence,pulse,kcal]=runData[index];
 const [heartOn,energyOn,stepsOn,distanceOn]=access;
 const energy=energyOn&&!deferredEnergy, showPace=distanceOn&&running, steps=stepsOn&&running;
 const heartChart=hr.map(v=>Math.max(55,v+Number(pulse)-142));
 const factsNow=[energy?micro(flame(),gap?'上次消耗':'活动消耗',gap?Math.round(Number(kcal)*.78):kcal,'千卡'):'',
  showPace?micro(ico('distance',17,'#06b081'),gap?'上次距离':'运动距离',gap?(index===2?'1.27':'0.44'):distance,'公里'):''].filter(Boolean);
 if(factsNow.length===1)factsNow.push(micro(draw('timer',17),'已运动',elapsed,''));
 const series=heartChart.slice(0,gap?25:heartChart.length);
 const avg=Math.round(series.reduce((x,y)=>x+y)/series.length);
 return `${header(roles[index]+' · '+(paused?'已暂停':'进行中'),11,go(gap?'reconnect':only?7:13,'pill '+(gap?'offline':only?'':'linked'),ico('watch',17)+(gap?'已断开':only?'纯计时':'已连接')))}
 <section class="card livehero">
   <div class="livetimer"><label>剩余时间</label><strong>${remain}</strong>
     <div class="track"><i style="width:${index===3?76:57}%"></i></div><small>已运动 ${elapsed} / ${mins[index]}:00</small></div>
    ${picture((index===3?'ip/ip_sport_rope':exPics[index])+'.webp','cat','煤球')}
 </section>
 <div class="stack livebody">
 ${gap?go('reconnect','warn',ico('alert')+'手环已断开，'+(paused?'计时暂停':'计时继续')+' <b>重新连接</b>'):''}
 ${only||!(heartOn||energyOn||showPace||steps)?`<section class="card solo">${cat('sport_remind')}<h2>专心动一动</h2><p>不连接手环，也能完成本次计时。</p></section>`:`
 ${heartOn?`<section class="card pulsebox">
 ${titleRow(beat()+' 运动心率',badge(reading?'刚刚更新':gap?'等待重连':'已暂停',reading?'ok':'gray'))}
 <div class="bigreading">${dim(reading?pulse:'—','次/分')} <span>平均 ${avg}　峰值 ${Math.max(...series)}</span></div>
 ${plot(series,'#fa5269',68,gap?'missing':'')}
 ${axis('开始',mins[index]===10?'2:54':'5:42',elapsed)}
 </section>`:''}
 ${factsNow.length?`<section class="card livefacts">${factsNow.join('')}</section>`:''}
 ${deferredEnergy&&energyOn?`<div class="card runline">${flame()} 活动消耗 <b>运动结束后同步</b></div>`:''}
 ${(showPace||steps)&&!gap?`<div class="card runline">${showPace?`<span>配速 <b>${pace}</b> /公里</span>`:''}${steps?`<span>步频 <b>${cadence}</b> 步/分</span>`:''}</div>`:''}
 <center class="fine">${gap?'上次更新于 '+(mins[index]===10?'04:31':'08:53')+' · 中断期间不补算':energy?'数据来自运动手环 · 活动消耗为设备估算值':'只展示手环可提供且已授权的项目'}</center>`}
 </div>
 <div class="controls">${go('pause','pause',paused?I.play(23):I.pause(23),'aria-label="'+(paused?'继续':'暂停')+'"')}${go('finish','stop',I.stopSquare(),'aria-label="结束运动"')}<small>${paused?'继续':'暂停'}</small><small>长按结束</small></div>`
}
function report(){
 return `${header('运动报告',11,textBtn(11,'完成'))}
 <section class="card warm win">${cat('sport_win')}<div>${badge('已完成')}<h2>户外慢跑</h2><p>12 月 18 日　09:21 – 09:41</p><strong>20:00</strong> <small>运动时长</small></div></section>
 <div class="stack compact">
 <section class="card pad">${facts([['活动消耗','174','千卡'],['运动距离','2.86','公里'],['平均配速','7′00″','/公里']])}
 ${facts([['运动步数','3,320','步'],['平均步频','166','步/分'],['有效时长','20:00','']])}</section>
 <section class="card pulsebox">
 ${titleRow(beat()+' 心率变化','<small>次/分</small>')}
 <div class="sumhr">平均 <b>139</b>　 峰值 <b>156</b></div>
 ${plot(hr.concat([146,152,148,140,152,156,146,139,149,151,150,146,140,128,118]),'#f55672',85)}
 ${axis('0 分','10 分','20 分')}
 </section>
 <div class="fine centered">来自${sampleDevice}　活动消耗为设备估算值</div>
 </div>
 <div class="dock">${cta(15,'查看本周趋势')}${textBtn(19,'睡前放松 · 听雨声')}</div>`
}
function trends(){
 return `${header('本周运动趋势',11)}
 <div class="stack">
 <section class="card pad totals">
  ${titleRow('12 月 14 日 — 12 月 20 日','<small>本周</small>')}
  ${facts([['打卡','5','天'],['次数','6','次'],['总时长','95','分钟']])}
 </section>
 <section class="card pad stretched">
 ${titleRow(flame()+' 活动消耗','<small>6 次有数据</small>')}
 <div class="bigreading">${dim('664','千卡')} <span>仅统计运动记录</span></div>
 ${weekBars([84,158,63,141,218,0,0],'energy')}
 </section>
 <section class="card rows">
 ${titleRow('今天 · 12 月 18 日','<small>共 2 次</small>')}
 ${row(picture('ui/workout_run.webp','smallex'),'户外慢跑','174 千卡',14,'20 分钟　平均心率 139 次/分')}
 ${row(cat('sport_warmup','smallex'),'轻松走','44 千卡','walk','10 分钟　平均心率 105 次/分')}
 </section>
 ${advice('关于活动消耗','采用手环的运动估算值，空白日期不计入。')}
 </div>`
}

function mine(){
 return `${topHeader('我的',textBtn(17,'账号与安全'),titleDate)}
 <div class="stack">
  <section class="card usercard"><div class="avatar">${cat('mood_greet')}</div><span class="grow"><b>我和煤球</b><small>${exampleAccount}</small></span>${go('outfit','pill',draw('hanger',19)+'煤球装扮')}</section>
  <section class="card profilegrid">${[[15,draw('step',30),'累计运动','48','次'],[20,draw('morning',30),'近七天晨记','7','晚'],['outfit',draw('tee',30),'已解锁装扮','6','/ 6']].map(([to,icon,k,v,u])=>go(to,'',icon+'<small>'+k+'</small><span>'+dim(v,u)+'</span>')).join('')}</section>
  ${go(9,'card strip',device()+'<div class="grow"><b>我的手环</b><small>已连接　·　电量 82%</small></div>'+next())}
  <section class="card rows list">
   ${row(draw('book'),'我的记录','运动 · 助眠 · 晨记',15)}
   ${row(draw('shield'),'数据与隐私','管理权限',18)}
   ${row(draw('dayNight'),'主题模式','自动昼夜','theme')}
   ${row(draw('terms'),'用户协议与隐私政策','','terms')}
  </section>
  ${go('outfit','awarded card warm',cat('sport_win')+'<span><b>冠军星光奖杯</b><small>已解锁 · 第一次有效打卡</small></span>')}
 </div>${nav(3)}`;
}
function identity(){
 return `${header('账号与安全',16)}
  <div class="stack">
   <div class="card usercard"><div class="avatar">${cat()}</div><div><b>我和煤球</b><small>账号名　${exampleAccount}</small></div></div>
   ${titleRow('登录方式')}
   <section class="card rows list">
    ${row('<span class="brandgreen">'+WX+'</span>','微信','已绑定','unbind')}
    ${android?'':row(apple,'Apple 账号','未绑定','apple')}
    ${row(draw('privacy'),'登录密码','已设置',6)}
    ${row(bit('mail','lilac'),'找回邮箱','m•••@example.com',6)}
   </section>
   ${advice('切换登录方式','绑定后可用不同方式进入同一账号。若微信已关联其他账号，需先确认归属。')}
   <section class="card rows list">${row(draw('shield'),'数据与隐私','',18)}${row(draw('remove'),'注销账号','','erase')}</section>
  </div>
  <div class="dock">${cta(1,'退出登录','plain')}</div>`;
}
function privacy(){
 return `${header('数据与隐私',16)}
 <div class="stack compact">
  <section class="card rows permissions">${swrow(draw('saved',26),'个人记录保存','保存运动、助眠和晨记到账号',false)}</section>
  ${titleRow('手环数据读取',textBtn('revoke','全部关闭'))}
  <section class="card rows permissions">${permitRows(true)}</section>
  ${titleRow('数据管理')}
  <section class="card rows list">
   ${row(draw('shield'),health(),'未开启','health')}
   ${row(draw('book'),'查看和删除记录','',15)}
   ${row(draw('privacy'),'隐私政策','','privacy')}
  </section>
  <p class="note">关掉保存后，不再上传新记录。已保存的记录仍可查看或删除。关闭读取后停止采集相应数据。</p>
 </div>`;
}
function nightScreen(journal){
 const media=picture('scenes/scene_sleep_'+(journal?'deep':'pillow')+'.webp','landscape','睡眠场景中的煤球');
 if(journal)return `${media}${header('昨晚记录',19)}
  <div class="rest-title"><b>12 月 18 日　周五 · 今天</b><h2>醒来时的感受</h2></div>
  <div class="stack compact"><section class="card pad choice"><p>昨晚听了 15 分钟雨声。</p>
   <div>${['good','fine','poor'].map((m,i)=>go('mood','mood '+(i?'':'picked'),I.portrait(m)+['睡得不错','一般','没休息好'][i])).join('')}</div>
   <center class="fine">已记录，点其他感受可修改</center></section>
   <section class="card rows">${row(draw('timer'),'卧床 7 小时 45 分','编辑','time','23:15 上床　·　07:00 起床')}</section>
   <section class="card pad sleepbars">${titleRow('近七天卧床时长','<small>小时 : 分钟</small>')}${weekBars([389,433,416,458,402,478,465],'rest',['六','日','一','二','三','四','今']).replace(/<b>(\d+)<\/b>/g,(_,n)=>'<b>'+Math.floor(n/60)+':'+String(n%60).padStart(2,'0')+'</b>')}</section>
   <section class="card nightword">${draw('stars',20)}<span>煤球的回信<small>睡得不错呀！今天也一起动一动吧。</small></span></section>
  </div>`;
 return `${media}<div class="dream-title"><h1>安心好眠</h1><p>今晚好好休息</p><i></i></div>
 <div class="stack compact nightstack">
 ${go('player','card player',`${bit('pulse','gold',26)}<div class="grow"><b>雨声与猫呼噜 · 30 分钟</b><small>轻触选择播放时长</small><div class="wave">${Array.from({length:30},(_,i)=>`<i style="height:${3+Math.abs(Math.sin(i*2.4))*10}px"></i>`).join('')}</div></div><i>${I.play(20)}</i>`)}
 ${go('stretch','card stretch',picture('ui/workout_stretch.webp','smallex')+'<span class="grow"><b>先拉伸 10 分钟</b><small>留足空间，感到不适就停下</small></span>'+next())}
 ${go(20,'card pad review',titleRow(draw('moon',20)+' 昨晚记录','<small>查看晨记　›</small>')+`<p>睡得不错　·　卧床 7 小时 45 分</p>
  <svg viewBox="0 0 322 62" width="100%" height="62"><defs><linearGradient id="restColor" x2="0" y2="1"><stop stop-color="#ffcc6c"/><stop offset=".41" stop-color="#80abff"/><stop offset="1" stop-color="#9370ee" stop-opacity=".35"/></linearGradient></defs>
  <path d="M0 43 Q0 36 8 36 H38C52 36 35 15 55 15H83C99 15 85 32 99 32H129C147 32 129 49 146 49H175C190 49 176 28 192 28H220C236 28 222 8 238 8H266C283 8 265 4 284 4H314 Q322 4 322 12V62H0Z" fill="url(#restColor)"/></svg>
  <div class="days">六 日 一 二 三 四 今</div><div class="fine">近七天醒来感受</div>`)}
 </div>${nav(2)}`;
}
function plate(n,platform='ios',run=2,only=false,paused=false){
 android=platform==='android';
 const make=[null,()=>today(false),()=>auth(2),()=>auth(3),()=>auth(4),()=>auth(5),()=>auth(6),()=>band(7),()=>band(8),()=>band(9),()=>today(true),sport,()=>live(false,run,only,paused),()=>live(true,run,false,paused),report,trends,mine,identity,privacy,()=>nightScreen(false),()=>nightScreen(true)];
 return chromePage(n,make[n](),n>=19);
}
