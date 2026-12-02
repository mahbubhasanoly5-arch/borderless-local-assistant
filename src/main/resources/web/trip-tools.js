/* Website-only trip tools. Saved destinations stay in this browser, without an account. */
(() => {
  const key = 'borderless-web-saved-guides-v1';
  let active;
  const read = () => { try { const rows=JSON.parse(localStorage.getItem(key)||'[]'); return Array.isArray(rows)?rows.filter(r=>r&&typeof r.country==='string'&&typeof r.city==='string').slice(0,30):[]; } catch { return []; } };
  const bn = () => document.getElementById('language')?.value==='bn';
  const label = (en,bengali) => bn()?bengali:en;
  const urlFor = row => { const url=new URL('./',location.href); url.searchParams.set('country',row.country);url.searchParams.set('city',row.city);return url.href; };
  function savedList() {
    const host=document.getElementById('saved-destinations');if(!host)return;
    host.replaceChildren();
    const rows=read();
    document.getElementById('saved-heading').textContent=label('Your saved destinations','তোমার সংরক্ষিত গন্তব্য');
    document.getElementById('saved-note').textContent=label('Saved on this browser. Guide links are kept; photos and online content still need internet.','এই browser-এ গন্তব্যের লিংক রাখা হয়। ছবি ও online তথ্যের জন্য internet লাগবে।');
    if(!rows.length){ const p=document.createElement('p');p.className='saved-empty';p.textContent=label('Find a city, then save its guide here for your next visit.','শহর বেছে তার গাইড এখানে সংরক্ষণ করো।');host.append(p); }
    for(const row of rows){
      const card=document.createElement('div');card.className='saved-destination';
      const a=document.createElement('a');a.href=urlFor(row);a.textContent=`${row.city} · ${row.country}`;
      const remove=document.createElement('button');remove.type='button';remove.className='remove-saved';remove.textContent='×';remove.setAttribute('aria-label',label(`Remove ${row.city}`,`${row.city} সরাও`));
      remove.addEventListener('click',()=>{try{localStorage.setItem(key,JSON.stringify(read().filter(r=>r.city!==row.city||r.country!==row.country)));savedList();updateButton();}catch{announce(label('This browser could not save the change.','এই browser-এ পরিবর্তন রাখা যায়নি।'));}});
      card.append(a,remove);host.append(card);
    }
  }
  function announce(message){document.getElementById('trip-save-status').textContent=message;}
  function updateButton(){const button=document.getElementById('save-guide');if(!button||!active)return;const saved=read().some(r=>r.city===active.city&&r.country===active.country);button.textContent=saved?label('✓ Guide saved','✓ গাইড সংরক্ষিত'):label('+ Save this guide','+ গাইড সংরক্ষণ');button.disabled=saved;}
  window.renderWebTripTools=(country,city)=>{
    active={country:country.country,city:city.name};updateButton();savedList();announce('');
    document.querySelectorAll('.guide-jump a').forEach(a=>{a.textContent=label(a.dataset.en,a.dataset.bn);});
    const sources=document.getElementById('transport-sources');sources.replaceChildren();
    for(const source of city.sources||[]){if(!/Metro|Airport|transport/i.test(source.label))continue;const a=document.createElement('a');a.href=source.url;a.target='_blank';a.rel='noopener';a.textContent=`${source.label} ↗`;sources.append(a);}
  };
  document.addEventListener('DOMContentLoaded',()=>{
    savedList();
    document.getElementById('save-guide').addEventListener('click',()=>{
      if(!active)return;
      try{const rows=read().filter(r=>r.city!==active.city||r.country!==active.country);localStorage.setItem(key,JSON.stringify([active,...rows].slice(0,30)));savedList();updateButton();announce(label('Guide saved in this browser.','এই browser-এ গাইড সংরক্ষিত হয়েছে।'));}
      catch{announce(label('Saving is unavailable in this browser. You can bookmark this page instead.','এই browser-এ save করা যাচ্ছে না। পেজটি bookmark করতে পারো।'));}
    });
    document.getElementById('language').addEventListener('change',()=>{savedList();updateButton();});
  });
})();
