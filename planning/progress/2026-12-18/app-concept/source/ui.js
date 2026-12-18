/* UI plates only. Account and sensor values are fixture illustrations. */
const I=MochiApp.Icons, draw=I.draw;
const paths={
 heart:'M12 20.5 3.8 12A5.8 5.8 0 0 1 12 3.9 5.8 5.8 0 0 1 20.2 12Z',
 fire:'M12 2C13 8 5 8 5 14a7 7 0 1 0 14 0c0-4-2-6-3-7 0 3-1 4-2 4 1-6-2-9-2-9Z',
 watch:'M7 5 8 2h8l1 3M7 19l1 3h8l1-3M8 5h8a3 3 0 0 1 3 3v8a3 3 0 0 1-3 3H8a3 3 0 0 1-3-3V8a3 3 0 0 1 3-3ZM8 12h2l1-2 2 4 1-2h2',
 back:'M15.5 5 8.5 12 15.5 19', next:'M9 5l7 7-7 7', plus:'M5 12h14M12 5v14', close:'m5 5 14 14M5 19 19 5',
 ok:'m4 12 5 5L20 6',alert:'M12 8v5m0 3v.4M10 4a2.25 2.25 0 0 1 4 0l8 14q1 3-3 3H5q-4 0-3-3Z',
 eye:'M2 12s3.7-7 10-7 10 7 10 7-3.7 7-10 7S2 12 2 12ZM15 12a3 3 0 1 1-6 0 3 3 0 1 1 6 0',
 user:'M7.8 8a4.2 4.2 0 1 1 8.4 0 4.2 4.2 0 1 1-8.4 0ZM4 21a8 7 0 0 1 16 0',
 lock:'M8 10V7a4 4 0 1 1 8 0v3M7 10h10q2 0 2 2v7q0 2-2 2H7q-2 0-2-2v-7q0-2 2-2ZM12 14v3',
 mail:'M4 5h16q2 0 2 2v10q0 2-2 2H4q-2 0-2-2V7q0-2 2-2ZM3 7l9 7 9-7',
 bt:'M5 6l13 12-6 4V2l6 4L5 18',pulse:'M2 12h5l2-7 5 14 2-7h6',bar:'M4 20v-8m5 8V4m6 16V8m5 12v-6',
 distance:'M12 22s7.4-7.8 7.4-13A7.4 7.4 0 0 0 4.6 9C4.6 14.2 12 22 12 22ZM14.5 9a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0',
 sync:'M3 10a9 9 0 0 1 15-5l2 2M20 2v5h-5M21 14a9 9 0 0 1-15 5l-2-2M4 22v-5h5',
 clock:'M12 7v5l3 2M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0',
 right:'M4 12h15M14 6l6 6-6 6',steps:'M3 9C3 2 9 2 9 8v6H4ZM4 17h5v1c0 4-5 4-5 0ZM15 5c0-5 6-5 6 1l-1 5h-5ZM15 14h5v1c0 4-5 4-5 0Z',
 phone:'M8 2h8q2 0 2 2v16q0 2-2 2H8q-2 0-2-2V4q0-2 2-2ZM11 19h2'
};
function ico(name,size=20,color='currentColor',solid=false){
 return `<svg width="${size}" height="${size}" viewBox="0 0 24 24" aria-hidden="true" fill="${solid?color:'none'}" stroke="${color}" stroke-width="${solid?1:1.9}" stroke-linecap="round" stroke-linejoin="round"><path d="${paths[name]}"/></svg>`
}
const picture=(path,cl,alt='')=>`<img draggable="false" class="${cl}" src="${artFiles[path]}" alt="${alt}">`;
const cat=(key='master',cl='cat')=>picture('ip/ip_'+key+'.webp',cl,'煤球');
const device=(cl='bracelet')=>picture('band.png',cl,'运动手环示意');
const screenNames=['今日 · 访客','选择登录方式','小程序确认','账号密码登录','创建账号','找回密码','添加手环','选择读取项目','我的手环','今日 · 已连接','运动打卡','实时运动','手环断连','运动报告','七日趋势','我的','账号与安全','数据与隐私','睡前助眠','晨记回顾'];
const groupNames=['进入与登录','账号与设备','运动与数据','个人中心与夜间'];
const go=(id,cls,inside,attrs='')=>`<button type="button" class="${cls}" data-go="${id}" ${attrs}>${inside}</button>`;
const textBtn=(id,name)=>go(id,'textlink',name);
const cta=(id,name,c='')=>go(id,'cta '+c,name);
const toggle=(on,label='切换预览')=>`<button type="button" class="switch" aria-label="${label}" role="switch" aria-checked="${on}" data-toggle><i></i></button>`;
const next=()=>ico('next',16,'var(--weak)');
const row=(icon,name,value,to,detail='')=>go(to,'row',`${icon}<span class="grow">${name}${detail?`<small>${detail}</small>`:''}</span><span class="rowval">${value}</span>${next()}`);
const swrow=(icon,title,detail,on)=>`<div class="row">${icon}<span class="grow">${title}<small>${detail}</small></span>${toggle(on,title)}</div>`;
const bit=(i,cl,sz=20)=>`<span class="bit ${cl}">${ico(i,sz)}</span>`;
const apple=`<svg aria-hidden="true" viewBox="0 0 24 24" width="22" height="22" fill="currentColor"><path d="M17.1.8c.2 1.4-.6 3-1.4 3.9-.9 1-2.2 1.7-3.6 1.6-.2-1.5.5-2.9 1.4-3.8.9-1 2.3-1.7 3.6-1.7ZM20.7 8.6c-.2.1-2.9 1.6-2.8 4.8 0 3.5 3.1 4.6 3.2 4.7-.1.2-.5 1.7-1.6 3.1-.9 1.2-1.9 2.5-3.3 2.5-1.4 0-1.9-.9-3.7-.9-1.7 0-2.3.9-3.7.9-1.3 0-2.3-1.1-3.3-2.5C3.6 18.4 2 13.5 4 9.8c1-1.8 2.7-2.9 4.8-3 1.4 0 2.8 1 3.7 1 .9 0 2.5-1.2 4.3-1.1.8 0 2.6.3 3.9 1.9Z"/></svg>`;
let android=false;
function chromePage(n,body,night=false){
 const time=n===19?'22:30':n===20?'7:15':'9:41';
 return `<article class="phone ${android?'android':'ios'} ${night?'night':''} p${n}" data-page="${n}">
  <div class="status"><b>${time}</b><svg viewBox="0 0 72 14" width="72" height="14" fill="currentColor">
  ${android?'<path d="M3 13 17 1v12Z"/>':'<rect x="0" y="8" width="3.2" height="5" rx=".8"/><rect x="4.6" y="6" width="3.2" height="7" rx=".8"/><rect x="9.2" y="3" width="3.2" height="10" rx=".8"/><rect x="13.8" y="1" width="3.2" height="12" rx=".8"/>'}
  <path d="M23 4.2a13.3 13.3 0 0 1 18 0L39 6a10.5 10.5 0 0 0-14 0Zm3 3.1a8.9 8.9 0 0 1 12 0l-2.1 2a6 6 0 0 0-7.8 0Zm3.1 3.1a4.35 4.35 0 0 1 5.8 0L32 13.4Z"/>
  <rect x="47" y="2" width="21" height="10" rx="3" fill="none" stroke="currentColor" opacity=".6"/><rect x="48.7" y="3.6" width="17" height="6.8" rx="1.6"/><path d="M70 5v4q3-2 0-4" opacity=".75"/></svg></div>
  ${body}<i class="gesture"></i></article>`;
}
const header=(title,back=0,right='')=>`<header class="bar">${go(back,'back',android?ico('right',23):I.back(),'aria-label="返回"')}<strong>${title}</strong>${right}</header>`;
const topHeader=(title,right='',sub='')=>`<header class="top"><div><h1>${title}</h1>${sub?`<small>${sub}</small>`:''}</div>${right}</header>`;
const nav=(tab,guest=false)=>`<nav class="tabs">${[[guest?1:10,'home','今日'],[11,'step','运动'],[19,'moon','助眠'],[guest?2:16,'me','我的']].map(([to,icon,label],idx)=>go(to,idx===tab?'current':'',(idx===3?I.portrait('fine'):draw(icon,26))+`<span>${label}</span>`)).join('')}</nav>`;
const badge=(str,cl='ok')=>`<span class="badge ${cl}"><i></i>${str}</span>`;
const sparks=()=>`<span class="spark a">${draw('stars',21)}</span><span class="spark b">${draw('stars',15)}</span><span class="spark c">${draw('moon',22)}</span>`;
const micro=(icon,key,val,unit,shade='')=>`<div class="micro ${shade}"><span>${icon}${key}</span><b>${val}</b> <small>${unit}</small></div>`;
const titleRow=(txt,right='')=>`<div class="titlerow"><h3>${txt}</h3>${right}</div>`;
const btnWatch=(on=true)=>go(on?9:7,'pill '+(on?'linked':''),ico('watch',17)+(on?'手环已连接':'连接手环'));
const health=()=>android?'Health Connect':'Apple 健康';
const exampleAccount="meiqiu_27";
let graphId=0;
function plot(data,color='#f6546a',height=70,cl=''){
 const max=Math.max(...data),min=Math.min(...data),w=320;
 const pts=data.map((v,i)=>[w*i/(data.length-1),height-8-(height-16)*(v-min)/Math.max(1,max-min)]);
 let line='M'+pts[0].join(',');
 for(let i=1;i<pts.length;i++){const [x,y]=pts[i],prev=pts[i-1],a=(prev[0]+x)/2;line+='C'+a+','+prev[1]+' '+a+','+y+' '+x+','+y;}
 const id='grad'+ (++graphId);
 return `<svg class="chart ${cl}" viewBox="0 0 320 ${height}" height="${height}" preserveAspectRatio="none" aria-hidden="true">
 <defs><linearGradient id="${id}" x2="0" y2="1"><stop stop-color="${color}" stop-opacity=".26"/><stop offset="1" stop-color="${color}" stop-opacity="0"/></linearGradient></defs>
 ${[.2,.55,.9].map(k=>`<path d="M0 ${height*k}h320" stroke="var(--line)" stroke-dasharray="3 4"/>`).join('')}
 <path d="${line}V${height}H0Z" fill="url(#${id})"/><path d="${line}" stroke="${color}" fill="none" stroke-width="2.5" stroke-linecap="round" vector-effect="non-scaling-stroke"/>
 <circle cx="320" cy="${pts.at(-1)[1]}" r="3.5" fill="${color}" stroke="var(--card)" stroke-width="1.5"/></svg>`
}
const hr=[96,116,110,124,121,133,128,142,136,132,148,145,151,141,136,143,138,150,147,142,149,141,139,130,142,134,138,145,139,143,136,142];
const weekShort=['一','二','三','四','五','六','日'];
const weekBars=(vs,cls='',names=weekShort)=>`<div class="bars ${cls}">${vs.map((v,i)=>`<div><b>${v||''}</b><i style="height:${Math.round(v/Math.max(...vs)*100)}%"></i><span>${names[i]}</span></div>`).join('')}</div>`;
