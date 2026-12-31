// Team hub, read-only: shows data.json (made by build.py from GitHub) and never writes anywhere.
// Whatever should reach the others opens GitHub. Ticks and notes stay in this browser and the page says so.
(async()=>{
const REPO='GIGAJAN/kolektyw',GH=`https://github.com/${REPO}/`,TEAM=['GIGAJAN','Maciej1919','Noze-w-zupie'],$=q=>document.querySelector(q);
const BASE=['localhost','127.0.0.1'].includes(location.hostname)?'data/':`https://raw.githubusercontent.com/${REPO}/hub-data/`;
const G=window.G;let D;
try{const r=await fetch(BASE+'data.json');if(!r.ok)throw Error(r.status);D=await r.json()}
catch(e){console.warn('hub data:',e);$('#main').innerHTML=`<section class="sheet"><h2>Nie udało się wczytać danych</h2><p>Odśwież stronę za kilka minut. Wszystko jest też na <a href="${GH}issues">GitHubie</a>.</p></section>`;return}
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>`&#${c.charCodeAt()};`);
const AR={raid:'Rajdy',piwnica:'Piwnica',handel:'Handel',wspolne:'Wspólne'},LABEL={raid:'🔦 raider',piwnica:'🔥 cellar',handel:'💰 trader',wspolne:'🤝 together'};
const KEY='zlomiarz-hub-online';let S={me:'',test:{},game:{},sel:null};
try{S={...S,...JSON.parse(localStorage.getItem(KEY))}}catch{}
const save=()=>{try{localStorage.setItem(KEY,JSON.stringify(S))}catch{}};
let F={area:'',q:'',pics:true,most:30,todo:false};
const say=t=>{$('#say').textContent=t;clearTimeout(say.t);say.t=setTimeout(()=>$('#say').textContent='',4200)};
const noon=s=>new Date(s+'T12:00'),day=s=>noon(s).toLocaleDateString('pl-PL',{day:'numeric',month:'long'});
const age=s=>Math.round((new Date().setHours(12,0,0,0)-noon(s))/864e5);
const lies=s=>{const a=age(s);return a<1?'z dzisiaj':a===1?'od wczoraj':`leży ${a} dni`},ago=s=>{const a=age(s);return a<1?'dzisiaj':a===1?'wczoraj':`${a} dni temu`};
const tags=a=>a.map(x=>`<span class="tag ${x}">${AR[x]}</span>`).join(', ');
const url=x=>`${GH}${x.pr===true||x.pull?'pull':'issues'}/${x.n}`;
const out=(href,t,c='')=>`<a class="${c}" href="${esc(href)}" target="_blank" rel="noopener">${esc(t)}</a>`;
const link=(n,t,pr)=>out(`${GH}${pr?'pull':'issues'}/${n}`,t);
const btn=(act,v,t,c='',on)=>`<button class="b ${c}" data-a="${act}" data-v="${esc(v)}"${on==null?'':` aria-pressed="${!!on}"`}>${esc(t)}</button>`;
const taker=t=>t.who.join(', ')||t.prby||'';
const isMine=t=>!!S.me&&(t.who.length?t.who.includes(S.me):t.prby===S.me);
const tk=(t,s)=>t.n+':'+s;   // ticks are kept by the step's text, so an edited step has to be checked again
const left=t=>t.s.filter(s=>!S.test[tk(t,s)]).length;
const toTest=()=>D.tests.filter(t=>t.by!==S.me&&t.s.length&&left(t)).sort((a,b)=>a.draft-b.draft||(a.up<b.up?1:-1));
const chips=()=>`<div class="bar">${btn('area','','Wszystko','q',!F.area)}${Object.entries(AR).map(([k,v])=>btn('area',k,v,'q',F.area===k)).join('')}<input id="q" type="search" placeholder="Szukaj" aria-label="Szukaj" value="${esc(F.q)}"></div>`;
const fits=x=>(!F.area||x.a.includes(F.area))&&(!F.q||(x.t+' '+x.d+' #'+x.n+' '+x.by).toLowerCase().includes(F.q.toLowerCase()));
const plan=p=>{const k=p.items.filter(i=>i[2]).length;return `<div class="row"><div>${link(p.n,p.t)}<div class="prog"><i style="width:${100*k/p.items.length}%"></i></div><span class="m">zamknięte ${k} z ${p.items.length} powiązanych zgłoszeń${k===p.items.length?', plan można zamknąć?':''}</span></div></div>`};
const pic=(f,alt='',lazy='')=>`<img${lazy} src="${BASE}thumbs/${esc(f)}" alt="${esc(alt)}">`;
const areaPick=id=>`<select id="${id}">${Object.entries(AR).map(([k,v])=>`<option value="${k}">${v}</option>`).join('')}</select>`;
// "Dyskusja:" in the title is what build.py looks for, so the new issue comes back here as a card
const newIssue=(title,body,label)=>{const u=`${GH}issues/new?`+new URLSearchParams({title:'🧠 Dyskusja: '+title,body,...(label?{labels:LABEL[label]}:{})});
window.open(u,'_blank','noopener');say('Na GitHubie kliknij „Create”, żeby zapisać.')};

const V={
start(){const t=toTest(),mine=D.tasks.filter(isMine),mx=Math.max(1,...D.days.map(d=>d[1])),talks=[...D.talks].sort((a,b)=>a.up<b.up?1:-1);
return `<div class="two"><section class="sheet"><h2>${S.me?'Czeka na Ciebie, '+esc(S.me):'Czeka na sprawdzenie'}</h2>
${t.slice(0,5).map(x=>`<div class="row"><div><a href="#testy" data-a="sel" data-v="${x.n}">${esc(x.t)}</a><div class="m">${esc(x.by)}, ${lies(x.at)}, kroków do sprawdzenia: ${left(x)}${x.draft?', szkic':''}</div></div>${btn('sel',x.n,'Sprawdź')}</div>`).join('')}
${talks.slice(0,3).map(x=>`<div class="row"><div><a href="#pomysly">${esc(x.t)}</a><div class="m">pomysł, ${esc(x.by)}</div></div>${out(url(x),'Zagłosuj','b q')}</div>`).join('')}
<div class="row"><div class="m">Razem: do sprawdzenia ${t.length}, pomysłów ${talks.length}</div></div></section>
<section class="sheet"><h2>Twoje zadania</h2>${mine.length?mine.map(x=>`<div class="row"><div>${link(x.n,x.t)}<div class="m">#${x.n} ${tags(x.a)}${x.pr?`, ${link(x.pr,'PR #'+x.pr,1)}`:''}</div></div></div>`).join(''):`<div class="row"><p>${S.me?'Nie masz jeszcze żadnego zadania.':'Wybierz na górze strony, kto patrzy.'} Wolnych: ${D.tasks.filter(x=>!taker(x)).length}.</p></div><a class="b" href="#zadania">Wybierz zadanie</a>`}</section></div>
<section><h2>Ostatnio w grze</h2><p class="lead">Najnowsze zmiany ze zdjęciem. Reszta jest w archiwum.</p><div class="thumbs">${D.done.filter(d=>d.pic&&d.a.length).slice(0,6).map(d=>`<a href="${GH}pull/${d.n}" target="_blank" rel="noopener">${pic(d.pic)}${esc(d.t)}<br><span style="color:#bdb9a8">${day(d.at)}, ${esc(d.by)}</span></a>`).join('')}</div></section>
<div class="two" style="margin-top:48px"><section class="sheet"><h2>Tempo prac</h2><p>${D.n.merged} scalonych zmian od ${day(D.since)}. Najwięcej jednego dnia: ${mx}.</p><div class="days">${D.days.map(d=>`<div style="height:${100*d[1]/mx}%" title="${day(d[0])}: ${d[1]}"></div>`).join('')}</div><div class="ax m"><span>${day(D.days[0][0])}</span><span>${day(D.days.at(-1)[0])}</span></div></section>
<section class="sheet"><h2>Główne plany</h2>${D.plans.slice(0,4).map(plan).join('')}</section></div>`},

pomysly(){return `<h2>Pomysły</h2><p class="lead">Głosuje się na GitHubie: otwórz kartkę i daj 👍 albo 👎 pod pierwszym wpisem. Liczby pojawią się tutaj po odświeżeniu danych.</p>
<details class="pin"><summary class="b">Przypnij pomysł</summary><form class="sheet" id="idea">
<label for="i1">Co gracz zobaczy albo zrobi?<input id="i1" required maxlength="110" placeholder="np. Kot w piwnicy ostrzega przed milicją"></label>
<label for="i2">Po co to grze?<textarea id="i2" rows="2" required maxlength="900"></textarea></label>
<label for="i3">Najmniejsza wersja, którą da się sprawdzić<textarea id="i3" rows="2" maxlength="600"></textarea></label>
<label for="i4">Dział${areaPick('i4')}</label>
<div><button class="b">Dalej na GitHubie</button></div><small>Otworzy się wypełnione zgłoszenie. Zapisze się dopiero, gdy klikniesz tam „Create”.</small></form></details>
<div class="cork">${D.talks.map(t=>`<article class="note"><h3>${out(url(t),t.t)}</h3><p>${esc(t.d)}</p><div class="m">${tags(t.a)}<br>${esc(t.by)}, ${day(t.up)}, komentarzy: ${t.c}</div>
<div class="votes">${out(url(t),`Zagłosuj (👍 ${t.yes}, 👎 ${t.no})`,'b q')}</div></article>`).join('')}</div>`},

gry(){const all=G.x.flatMap(x=>x.g),st=g=>S.game[g.id],n=all.filter(st).length;
return `<h2>Gry do sprawdzenia</h2><p class="lead">Lista dla kogoś, kto chce zobaczyć, co się teraz robi w grach podobnych do naszej. Wystarczy pół godziny grania albo filmu i odpowiedź na jedno pytanie. Zacznij od pięciu oznaczonych. Zaznaczenia i notatki widzisz tylko Ty, w tej przeglądarce.</p>
<div class="bar">${btn('todo','','Tylko niesprawdzone','q',F.todo)}<span>Sprawdzone ${n} z ${all.length}</span></div>
<details class="pin"><summary class="b">Zaproponuj grę</summary><form class="sheet" id="addgame">
<label for="g1">Nazwa gry<input id="g1" required maxlength="80"></label>
<label for="g2">Link<input id="g2" type="url" required maxlength="300" placeholder="https://store.steampowered.com/app/..."></label>
<label for="g3">Na co patrzeć?<textarea id="g3" rows="2" required maxlength="300"></textarea></label>
<div><button class="b">Dalej na GitHubie</button></div></form></details>
${G.x.map(x=>{const L=x.g.filter(g=>!F.todo||!st(g));return L.length?`<section><h2>${esc(x.t)}</h2><p class="lead">${esc(x.why)}</p><div class="games">${L.map(g=>`<article class="game"><img loading="lazy" src="${esc(g.img)}" alt=""><div><h3>${out(`https://store.steampowered.com/app/${g.id}/`,g.t)}</h3><p class="m">${[g.first?'<span class="first">Zacznij tutaj</span>':'',g.demo?'<b>darmowe demo</b>':'',g.soon?'jeszcze przed premierą':esc((g.date.match(/\d{4}/)||[''])[0]),esc(g.price||''),g.coop?'ze znajomymi':'dla jednej osoby'].filter(Boolean).join(', ')}</p><p>${esc(g.look)}</p>
<textarea rows="2" maxlength="1500" data-note="${g.id}" aria-label="Co z tego wziąć do Złomiarza?" placeholder="Co z tego wziąć do Złomiarza?">${esc(S.game[g.id+':note'])}</textarea>
<div class="st">${btn('game',g.id+':gra','Zagrane','q yes',st(g)==='gra')}${btn('game',g.id+':film','Obejrzane','q yes',st(g)==='film')}${btn('share',g.id,'Zrób z tego pomysł','q')}</div></div></article>`).join('')}</div></section>`:''}).join('')||'<p>Wszystko sprawdzone.</p>'}
<p class="m" style="margin-top:24px">Ceny i daty ze sklepu Steam, ${day(G.at)}.</p>`},

zadania(){const f=D.tasks.filter(fits),free=f.filter(t=>!taker(t)),work=f.filter(taker);
return `<h2>Zadania</h2><p class="lead">Żeby wziąć zadanie, otwórz je i po prawej stronie kliknij „Assign yourself”. Zadanie z otwartym PR-em samo przechodzi do „W robocie”.</p>${chips()}
<div class="lanes"><section class="sheet"><h2>Wolne (${free.length})</h2>${free.map(t=>`<div class="row"><div>${link(t.n,t.t)}<div class="m">#${t.n} ${tags(t.a)}, zmiana ${ago(t.up)}${t.people?', <b>dla ludzi, nie dla Claude</b>':''}</div></div>${out(url({n:t.n}),'Weź','b q')}</div>`).join('')||'<p>Nic nie pasuje do filtra.</p>'}</section>
<section class="sheet"><h2>W robocie (${work.length})</h2>${work.map(t=>`<div class="row"><div>${link(t.n,t.t)}<div class="m"><b>${esc(taker(t))}</b>${t.pr?`, ${link(t.pr,'PR #'+t.pr,1)}`:''} ${tags(t.a)}</div></div></div>`).join('')||'<p>Nic nie pasuje do filtra.</p>'}</section></div>`},

testy(){const L=[...D.tests].sort((a,b)=>!a.s.length-!b.s.length||a.draft-b.draft||(a.up<b.up?1:-1)),x=L.find(t=>t.n===+S.sel)||L.find(t=>t.pics.length&&t.s.length)||L[0];
if(!x)return '<h2>Do sprawdzenia</h2><p class="lead">Nic nie czeka. Wszystkie PR-y są zamknięte.</p>';
return `<h2>Do sprawdzenia</h2><p class="lead">Kroki są wzięte z opisu PR-a. Zagraj, odhacz, skopiuj wynik i wklej go w komentarzu. Odhaczenia widzisz tylko Ty, dopóki nie wkleisz wyniku.</p><div class="pick"><section class="sheet list">${L.map(t=>`<button data-a="sel" data-v="${t.n}"${t===x?' aria-current="true"':''}><b>${esc(t.t)}</b><span class="m">#${t.n}, ${esc(t.by)}, ${lies(t.at)}${t.draft?', szkic':''}, ${t.s.length?`zostało ${left(t)} z ${t.s.length}`:'brak kroków w opisie'}</span></button>`).join('')}</section>
<section class="sheet" id="card"><h2>${esc(x.t)}</h2><p class="m">#${x.n}, ${esc(x.by)} ${tags(x.a)}</p><p style="margin-top:8px">${esc(x.d)}</p>${x.pics.length?`<div class="shots">${x.pics.map(p=>pic(p,`Zrzut z PR-a ${x.n}`)).join('')}</div>`:''}
${x.s.map((s,i)=>{const v=S.test[tk(x,s)];return `<div class="step"><div>${esc(s)}</div><div style="display:flex;gap:6px">${btn('mark',x.n+':'+i+':ok','Działa','q yes',v==='ok')}${btn('mark',x.n+':'+i+':zle','Nie działa','q no',v==='zle')}</div></div>`}).join('')||'<p style="margin:14px 0">Autor nie wpisał, jak to sprawdzić. Poproś o kroki w komentarzu.</p>'}
<label for="n1" style="display:grid;gap:4px;margin:14px 0"><b>Uwagi</b><textarea id="n1" data-n="${x.n}" rows="2" style="background:#fff">${esc(S.test[x.n+':note'])}</textarea></label>
<div class="acts2">${btn('copy',x.n,'Skopiuj wynik')}${out(url({n:x.n,pull:!x.issue}),'Otwórz na GitHubie','b q')}</div></section></div>`},

archiwum(){const f=D.done.filter(d=>fits(d)&&(!F.pics||d.pic));
return `<h2>Archiwum</h2><p class="lead">Wszystkie scalone zmiany: ${D.n.merged}. Pasuje do filtra: ${f.length}.</p>${chips()}<div class="bar">${btn('pics','','Tylko ze zdjęciem','q',F.pics)}</div>
<div class="arch">${f.slice(0,F.most).map(d=>`<article>${d.pic?pic(d.pic,'',' loading="lazy"'):''}<div><h3>${link(d.n,d.t,1)}</h3><p class="m">${day(d.at)}, ${esc(d.by)} ${tags(d.a)}</p><p>${esc(d.d)}</p></div></article>`).join('')}</div>${f.length>F.most?`<p style="margin-top:24px">${btn('more','','Pokaż więcej','w')}</p>`:''}`},

obieg(){return `<h2>Obieg pracy</h2><p class="lead">Gdzie teraz stoi robota. Czerwone pola to zatory.</p><div class="flow">
<div><span class="big">${D.talks.length}</span><h3>Pomysły</h3><p>Dyskusje bez decyzji. Głosujemy, potem powstaje zadanie.</p></div>
<div><span class="big">${D.tasks.filter(t=>!taker(t)).length}</span><h3>Wolne zadania</h3><p>Nikt ich nie wziął. Jedno zadanie, jeden PR.</p></div>
<div class="hot"><span class="big">${D.n.assigned}</span><h3>Przypisane do osoby</h3><p>Tyle z ${D.n.issues} zgłoszeń w całej historii. Nie widać, kto co robi.</p></div>
<div class="hot"><span class="big">${D.n.prs}</span><h3>Otwarte PR-y</h3><p>W tym szkice: ${D.n.drafts}. Czekają na sprawdzenie albo dokończenie.</p></div>
<div><span class="big">${D.n.merged}</span><h3>Scalone</h3><p>Od ${day(D.since)}, razem z dokumentami. Trafiają do archiwum.</p></div></div>
<div class="two" style="margin-top:36px"><section class="sheet"><h2>Plany</h2>${D.plans.map(plan).join('')}</section><section class="sheet"><h2>Zasady w skrócie</h2>
${['Jedno zadanie, jeden czat, jeden PR.','Zanim zaczniesz, powiedz, po czym poznasz, że działa.','Wygląd: najpierw jedna próbka, reszta po akceptacji.','Dwa razy odrzucone? Stop, inne podejście.','Nigdy prosto do main. Scalamy, gdy człowiek powie.'].map(r=>`<div class="row"><p>${r}</p></div>`).join('')}<div class="row">${out(GH+'blob/main/docs/WORKFLOW.md','Pełne zasady (WORKFLOW.md)')}</div></section></div>`}
};
const TABS=[['start','Start'],['pomysly','Pomysły',()=>D.talks.length],['gry','Gry'],['zadania','Zadania',()=>D.tasks.filter(t=>!taker(t)).length],['testy','Do sprawdzenia',()=>D.tests.length],['archiwum','Archiwum'],['obieg','Obieg pracy']];
const tab=()=>{const h=location.hash.slice(1);return Object.hasOwn(V,h)?h:'start'};
const draw=()=>{const k=tab();const at=$('#nav').scrollLeft;$('#nav').innerHTML=TABS.map(([id,t,c])=>`<a href="#${id}"${id===k?' aria-current="page"':''}>${t}${c?`<i>${c()}</i>`:''}</a>`).join('');$('#nav').scrollLeft=at;$('#main').innerHTML=V[k]();save()};
const showTab=()=>{const n=$('#nav'),a=n.querySelector('[aria-current]');n.scrollLeft=a.offsetLeft-(n.clientWidth-a.offsetWidth)/2};
const flip=(o,k,v)=>{o[k]===v?delete o[k]:o[k]=v};
const A={area(v){F.area=v;F.most=30},pics(){F.pics=!F.pics},more(){F.most+=30},todo(){F.todo=!F.todo},
sel(v){S.sel=v;if(tab()!=='testy')location.hash='testy'},
game(v){const [id,how]=v.split(':');flip(S.game,id,how)},
share(v){const g=G.x.flatMap(x=>x.g).find(g=>String(g.id)===v),t=(S.game[v+':note']||'').trim();if(!t)return say('Najpierw napisz, co warto z tej gry wziąć.');
newIssue(`pomysł z gry ${g.t}`,`${t}\n\nhttps://store.steampowered.com/app/${g.id}/`)},
mark(v){const [n,i,how]=v.split(':'),t=D.tests.find(x=>x.n===+n);flip(S.test,tk(t,t.s[i]),how)},
copy(v){const t=D.tests.find(x=>x.n===+v),r={ok:'✅ działa',zle:'❌ nie działa'},note=S.test[v+':note'];
const txt=`**Sprawdzone${S.me?': '+S.me:''}**\n`+t.s.map((s,i)=>`${i+1}. ${r[S.test[tk(t,s)]]||'▫️ nie sprawdzone'}: ${s}`).join('\n')+(note?`\n\nUwagi: ${note}`:'');
const ok=()=>say('Wynik skopiowany. Wklej go w komentarzu.'),no=()=>say('Przeglądarka nie pozwoliła skopiować.');navigator.clipboard?navigator.clipboard.writeText(txt).then(ok,no):no()}};
document.addEventListener('click',e=>{const b=e.target.closest('[data-a]');if(!b)return;const y=scrollY,a=b.dataset.a;A[a](b.dataset.v);if(a==='copy'||a==='share')return;draw();if(a==='sel'){if(innerWidth<900)$('#card')?.scrollIntoView();else scrollTo(0,0)}else scrollTo(0,y)});
document.addEventListener('input',e=>{const x=e.target;if(x.id==='q'){F.q=x.value;F.most=30;draw();const q=$('#q');q.focus();q.setSelectionRange(F.q.length,F.q.length)}
if(x.dataset.note){S.game[x.dataset.note+':note']=x.value;save()}
if(x.id==='n1'){S.test[x.dataset.n+':note']=x.value;save()}});
document.addEventListener('submit',e=>{e.preventDefault();const v=q=>$(q).value.trim();
if(e.target.id==='idea')newIssue(v('#i1'),`**Po co to grze?**\n${v('#i2')}${v('#i3')?`\n\n**Najmniejsza wersja, którą da się sprawdzić**\n${v('#i3')}`:''}`,v('#i4'));
if(e.target.id==='addgame')newIssue(`gra do sprawdzenia, ${v('#g1')}`,`${v('#g2')}\n\n**Na co patrzeć?**\n${v('#g3')}`)});
// a picture can vanish for a few minutes while GitHub's copy of the data catches up
document.addEventListener('error',e=>{if(e.target.matches?.('img'))e.target.remove()},true);
$('#me').innerHTML='<option value="">Wybierz</option>'+TEAM.map(t=>`<option${t===S.me?' selected':''}>${t}</option>`).join('');$('#me').onchange=e=>{S.me=e.target.value;draw()};
$('#reset').onclick=()=>{localStorage.removeItem(KEY);location.reload()};
const made=new Date(D.made),old=Date.now()-made>6*36e5;
$('#made').textContent=`${D.n.open} otwartych zgłoszeń, ${D.n.prs} PR-ów czeka, ${D.n.merged} scalonych zmian. Stan: ${made.toLocaleString('pl-PL',{day:'numeric',month:'long',hour:'2-digit',minute:'2-digit'})}${old?' (dane mogą być nieaktualne)':''}`;
addEventListener('hashchange',()=>{F.q='';F.area='';F.most=30;draw();showTab();scrollTo(0,Math.min(scrollY,$('#nav').offsetTop))});draw();showTab();
})();
