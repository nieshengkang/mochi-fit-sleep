
/* Concept review only. The time shown is an evening fixture, independent of the colour control. */
const originalPlate=plate, originalShow=show, originalBoard=board;
const rootStyle=document.documentElement;
let darkPreview=params.get('mode')!=='base';
const twinkles=`<svg class="sky-points" aria-hidden="true" width="390" height="424" viewBox="0 0 390 424">
 ${[[24,144,1],[90,107,.75],[75,83,1],[223,98,.72],[327,58,1],[118,68,.8],[154,126,.7],[56,194,.55],[325,191,.85],[362,229,.5],[300,126,.65],[366,122,.55],[339,269,1],[98,335,.55],[72,276,.6],[57,317,1],[351,330,.7],[43,374,.62],[300,378,.75],[228,365,.5],[150,50,.54],[273,48,.62],[316,225,1],[115,154,.8],[98,373,.9],[23,266,.75]].map(([x,y,r],i)=>`<circle cx="${x}" cy="${y}" r="${r}" fill="${i%3?'#ffe5ba':'#d0dbff'}" opacity="${.44+i%4*.14}"/>`).join('')}
 ${[[113,106,3],[345,146,4],[32,206,3.5],[346,308,2.5],[270,82,2.5],[91,305,3]].map(([x,y,r])=>`<path transform="translate(${x} ${y}) scale(${r})" fill="#ffdea0" d="M0-1Q.06-.06 .75 0 .06.06 0 1Q-.06.06-.75 0-.06-.06 0-1"/>`).join('')}
</svg>`;
function nightPage(n,html){
  if(n>18)return html;
  const time=n===12||n===13?'20:32':'20:41';
  return html.replace('class="phone ','class="phone midnight ')
   .replace('<div class="status">',twinkles+'<div class="status">')
   .replace('<b>9:41</b>','<b>'+time+'</b>')
   .replace('早安 '+draw('sun'),'晚上好 '+draw('moon'))
   .replace('早上好，<br>一起走走吧','趁着晚风，<br>一起走走吧')
   .replace('09:21 – 09:41','20:21 – 20:41')
   .replaceAll('09:41','20:41')
   .replace('自动昼夜','夜间模式');
}
plate=function(n,...args){
  const html=originalPlate(n,...args);
  return darkPreview?nightPage(n,html):html;
};
const featureBoards={
 core:{title:'煤球运动睡眠助手 · 夜间模式',sub:'登录与配对　 /　 运动中的心率与活动消耗　 /　 运动报告',pages:[[2,'ios'],[7,'android'],[12,'ios'],[14,'android']]},
 home:{title:'煤球运动睡眠助手 · 夜间主页',sub:'晚间活动　 /　 快捷运动　 /　 睡前放松　 /　 个人中心',pages:[[10,'ios'],[11,'android'],[19,'ios'],[16,'android']]}
};
board=function(kind,os){
 const cfg=featureBoards[kind];
 if(!cfg)return originalBoard(kind,os)
   .replace('煤球运动睡眠助手<small>','煤球 · 夜间模式<small>');
 return `<div class="paper"><div class="paperhead"><div><h1>${cfg.title}</h1><p>${cfg.sub}</p></div>
 <div class="platebrand">${cat('mood_greet')}<div>iOS　×　Android<small>概念设计　·　数据为示例</small></div></div></div>
 <div class="boards core">${cfg.pages.map(([n,p],i)=>`<figure>${plate(n,p)}<figcaption><span>${num(i+1)}</span>${screenNames[n-1]}<small>${sys(p)}</small></figcaption></figure>`).join('')}</div></div>`
};
function updateMode(){rootStyle.dataset.review=darkPreview?'night':'base'}
updateMode();
function choices(){
 return `<div class="compare" role="group" aria-label="外观对照">${go('baseView','',draw('sun',18)+'原版',`aria-pressed="${!darkPreview}"`)}${go('darkView','',draw('moon',18)+'夜间',`aria-pressed="${darkPreview}"`)}</div>`;
}
show=function(){
 originalShow();
 desk.querySelector('.details .platform').insertAdjacentHTML('afterend',choices());
 desk.querySelector('.mini-tools .toggleplatform').insertAdjacentHTML('afterend',go('contrast','quickmode',darkPreview?'看原版':'看夜间'));
 if(pageNo>=19)desk.querySelector('.details p').insertAdjacentHTML('beforeend',' 原版已使用星蓝夜景。');
};
function switchMode(on){
 const snapshot=[...desk.querySelectorAll('.frame [data-check],.frame [data-toggle]')].map(node=>[node.getAttribute('aria-pressed'),node.getAttribute('aria-checked')]);
 const mood=[...desk.querySelectorAll('.frame .mood')].findIndex(x=>x.classList.contains('picked'));
 if(on===darkPreview){desk.querySelector('.shade')?.remove();return}
 darkPreview=on;updateMode();show();
 desk.querySelectorAll('.frame [data-check],.frame [data-toggle]').forEach((node,i)=>{
   if(snapshot[i])node.setAttribute(node.hasAttribute('data-toggle')?'aria-checked':'aria-pressed',snapshot[i].find(v=>v!==null));
 });
 if(mood>=0)desk.querySelectorAll('.mood').forEach((b,i)=>b.classList.toggle('picked',i===mood));
}
desk.addEventListener('click',e=>{
 const action=e.target.closest('button')?.dataset.go;
 if(!['baseView','darkView','theme','contrast'].includes(action))return;
 e.stopImmediatePropagation();
 if(action==='theme'){
  desk.querySelector('.phone').insertAdjacentHTML('beforeend',`<div class="shade"><div role="dialog" aria-modal="true" class="sheet"><h2>主题模式</h2><p>对照查看原版和夜间效果。只在本图集预览，不更改设备设置。</p>${choices()}${cta('dismiss','完成')}</div></div>`);
  desk.querySelector('.sheet [aria-pressed=true]').focus({preventScroll:true});
 }else switchMode(action==='contrast'?!darkPreview:action==='darkView');
},true);
