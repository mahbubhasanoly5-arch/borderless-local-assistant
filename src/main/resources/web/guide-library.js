// The native app and website share guide_library.json; these filters run locally.
(() => {
 let pending, generation=0;
 const topics={local:'local-guide-list',rules:'local-rules-list',students:'student-guide-list'};
 const photos={local:['cappadocia.jpg','Cappadocia, Türkiye','Arian Zwegers','CC BY 2.0','https://commons.wikimedia.org/wiki/File:Cappadocia_balloon_trip,_Ortahisar_Castle_(11893715185).jpg'],rules:['canyon.jpg','Grand Canyon, United States','Lennart Sikkema','CC BY 3.0','https://commons.wikimedia.org/wiki/File:Canyon_River_Tree_(165872763).jpeg'],students:['petra.jpg','Petra, Jordan','Azurfrog','CC BY-SA 3.0','https://commons.wikimedia.org/wiki/File:Al_Deir_Petra.JPG']};
 const node=(tag,text,css)=>{const e=document.createElement(tag);if(text!==undefined)e.textContent=text;if(css)e.className=css;return e};
 const link=(text,url)=>{const a=node('a',text,'entry-link');a.href=url;a.target='_blank';a.rel='noopener noreferrer';return a};
 function load(){
  if(!pending)pending=Promise.all(['guide_library.json','public_rules.json'].map(async path=>{const r=await fetch(path);if(!r.ok)throw new Error('Guide unavailable');return r.json()})).catch(e=>{pending=null;throw e});
  return pending;
 }
 window.renderEnhancedGuides=async(destination,city)=>{
  const request=++generation,bn=document.getElementById('language').value==='bn',t=(en,bangla)=>bn?bangla:en;
  const local=v=>typeof v==='object'?(v[bn?'bn':'en']||v.en||''):String(v||'');
  try{
   const [catalog,legacy]=await load();if(request!==generation)return;
   for(const [topic,id] of Object.entries(topics)){
    const target=document.getElementById(id);if(!target)continue;
    const entries=catalog.items.filter(e=>e.topic===topic&&(!e.country||e.country===destination.country));
    if(topic!=='local')for(const [i,row] of (legacy[destination.country]?.[topic==='students'?'students':'rules']||[]).entries()){
     if(entries.some(e=>e.country===destination.country&&e.source===row.url))continue;
     entries.push({id:`legacy-${i}`,country:destination.country,category:topic==='students'?'Work':'Culture',title:{en:`${destination.country} · country notes`,bn:`${destination.country} · দেশের তথ্য`},body:{en:row.en,bn:row.bn},source:row.url,publisher:'Official guidance',checked:row.checked});
    }
    entries.sort((a,b)=>Number(!a.country)-Number(!b.country));target.replaceChildren();
    const photo=photos[topic],figure=node('figure',undefined,'guide-photo'),image=node('img');
    image.src=`travel/${photo[0]}`;image.alt=photo[1];image.loading='lazy';
    figure.append(image,node('figcaption',`${t('Travel inspiration','ভ্রমণের অনুপ্রেরণা')} · ${photo[1]}`),link(`${photo[2]} · ${photo[3]}`,photo[4]));target.append(figure);
    const controls=node('div',undefined,'guide-controls'),search=node('input'),category=node('select');
    search.type='search';search.placeholder=t('Search this guide…','এই গাইডে খোঁজো…');search.setAttribute('aria-label',search.placeholder);category.setAttribute('aria-label',t('Guide category','গাইড category'));
    for(const value of ['All',...new Set(entries.map(e=>e.category))]){const o=node('option',value==='All'?t('All categories','সব category'):value);o.value=value;category.append(o)}
    controls.append(search,category);target.append(controls);
    const count=node('p',undefined,'guide-count'),list=node('div');target.append(count,list);
    function render(){
     const query=search.value.trim().toLowerCase(),matches=entries.filter(e=>(category.value==='All'||category.value===e.category)&&`${local(e.title)} ${local(e.body)} ${e.category} ${e.country}`.toLowerCase().includes(query));
     count.textContent=`${matches.length} ${t('guide cards · open to read','গাইড card · খুলে পড়ো')}`;list.replaceChildren();
     for(const e of matches){
      const details=node('details',undefined,`guide-detail${e.country?' country-note':''}`),summary=node('summary');
      summary.append(node('span',local(e.title)),node('small',`${e.category} · ${e.country||t('General preparation','সাধারণ প্রস্তুতি')}`));details.append(summary,node('p',local(e.body)));
      if(e.source)details.append(node('p',`${e.publisher} · ${t('Source checked','সূত্র দেখা হয়েছে')} ${e.checked}`,'guide-source'),link(t('Read official source ↗','সরকারি সূত্র পড়ো ↗'),e.source));list.append(details);
     }
     if(!matches.length)list.append(node('p',t('No match. Try another word or category.','মিল নেই। অন্য শব্দ বা category চেষ্টা করো।')));
    }
    search.addEventListener('input',render);category.addEventListener('change',render);render();
    if(!entries.some(e=>e.country))target.append(node('p',t('No country-specific notes for this topic yet. Use these as preparation checks.','এই topic-এর দেশভিত্তিক তথ্য এখনো নেই। এগুলো প্রস্তুতির checklist হিসেবে ব্যবহার করো।'),'guide-source'));
    target.append(node('p',t('General cards are preparation checks, not local law. Read current authority guidance for your situation.','সাধারণ card প্রস্তুতির checklist, স্থানীয় আইন নয়। নিজের অবস্থার জন্য বর্তমান সরকারি নির্দেশনা পড়ো।'),'guide-source'));
   }
  }catch{/* Existing starter advice remains visible if guide assets cannot load. */}
 };
})();
