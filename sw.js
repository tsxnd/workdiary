/* Work Diary をブラウザに控えておき、起動用ファイルなしでも開けるようにする。
   控えるのは work-diary.html だけ。通信先はこのパソコンの中(localhost)だけ。 */
var CACHE='work-diary', PAGE='/work-diary.html';

function refresh(){
  return fetch(PAGE,{cache:'reload'}).then(function(res){
    if(!res.ok) throw new Error('HTTP '+res.status);
    return caches.open(CACHE).then(function(c){ return c.put(PAGE,res.clone()); }).then(function(){ return res; });
  });
}
self.addEventListener('install',function(e){
  self.skipWaiting();
  e.waitUntil(refresh());
});
self.addEventListener('activate',function(e){ e.waitUntil(self.clients.claim()); });
self.addEventListener('fetch',function(e){
  var u=new URL(e.request.url);
  if(e.request.mode!=='navigate' || u.pathname!==PAGE) return;
  /* ふだんは控えから開く。起動用ファイルから開いたとき(?update)だけ、新しい版を取り込む */
  e.respondWith(caches.match(PAGE).then(function(hit){
    if(hit && u.search.indexOf('update')<0) return hit;
    return refresh().catch(function(err){ if(hit) return hit; throw err; });
  }));
});
