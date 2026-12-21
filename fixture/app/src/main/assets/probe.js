(function(){
'use strict';
var c=window.cfg;
function report(x){x.request=c.request;x.vc=c.vc;LabReport.report(JSON.stringify(x));}
function fail(e){report({error:String(e)});}
window.onerror=function(m){fail(m);};
var r=indexedDB.open('labdb',c.vc===2?1:2);
r.onerror=function(){fail(r.error);};r.onblocked=function(){fail('blocked');};
r.onupgradeneeded=function(e){var d=r.result;if(e.oldVersion===0)d.createObjectStore('kv',{keyPath:'id'});if(c.vc===4)d.createObjectStore('audit',{keyPath:'id'});};
r.onsuccess=function(){var d=r.result;
 function read(){var names=Array.from(d.objectStoreNames).sort(), t=d.transaction(names,'readonly'), rows={};
 names.forEach(function(n){var s=t.objectStore(n),g=s.getAll();g.onsuccess=function(){rows[n]=g.result;};});
 t.onerror=function(){fail(t.error);};t.oncomplete=function(){report({schema:d.version,rows:rows,local:localStorage.getItem('marker'),origin:location.origin});d.close();};}
 if(c.mode==='read'){read();return;}
 if(c.mode==='seed'&&c.vc!==2 || c.mode==='add'&&c.vc!==4){fail('wrong version');return;}
 var t=d.transaction(Array.from(d.objectStoreNames),'readwrite'),s=t.objectStore('kv');
 if(c.mode==='seed'){s.add({id:'bill',value:c.token,qty:3});s.add({id:'draft',value:c.token+'-draft',qty:1});localStorage.setItem('marker',c.token);}
 if(c.mode==='add')t.objectStore('audit').add({id:'return',value:c.token+'-new',returnVersion:2});
 if(c.mode==='damage')s.delete('bill');
 t.onerror=function(){fail(t.error);};t.onabort=function(){fail('aborted');};t.oncomplete=read;
};})();
