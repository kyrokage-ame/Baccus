const BACCUS_RUNTIME_ACTIONS = new Set(["readerMode","translatePage","restoreOriginal","tts01","tts07","pictureInPicture","sharePage","copyLink","urlQRCode","offlineSave","externalAppMenu","pwa07","img17","sea07","lang02","lang13","aix01","aix03","aix04","aix07","aix11","aix17","audio12","gestureTest","macro01","geo02","pageInfo","viewSource","consoleLog","dev05","data201","data202","off10","notify12","media218","pay04","share213","sharex11"]);
const BACCUS_PANEL_ACTIONS = new Set(["findInPage","voiceSearch","gestureDraw","cam01Panel","shot05Toggle","containerTab","tabGroup","workspace","win07","pwa02","openPdf","ftpOpen","sitePermissions","exportImportBookmarks","pw06","pw10","file04","sync03","sync19","fileSync","data210","data218","notify06","notify16","wid19","sea19","sidebarAddPanel","sidebarKeyboardShortcut","sidebarBackupLayout","net17","shot15","print15","wsx05","wsx07"]);
const BACCUS_SEARCH_ENGINES = {"DuckDuckGo":"https://duckduckgo.com/?q=%s","Google":"https://www.google.com/search?q=%s","Bing":"https://www.bing.com/search?q=%s","Yahoo! JAPAN":"https://search.yahoo.co.jp/search?p=%s","Brave":"https://search.brave.com/search?q=%s","Startpage":"https://www.startpage.com/sp/search?query=%s","Ecosia":"https://www.ecosia.org/search?q=%s","Mojeek":"https://www.mojeek.com/search?q=%s","Yandex":"https://yandex.com/search/?text=%s","Baidu":"https://www.baidu.com/s?wd=%s","Naver":"https://search.naver.com/search.naver?query=%s","Qwant":"https://www.qwant.com/?q=%s","Swisscows":"https://swisscows.com/en/web?query=%s","MetaGer":"https://metager.org/meta/meta.ger3?eingabe=%s","SearXNG":"https://searx.be/search?q=%s","Wikipedia":"https://ja.wikipedia.org/wiki/Special:Search?search=%s","YouTube":"https://www.youtube.com/results?search_query=%s","GitHub":"https://github.com/search?q=%s"};
async function baccusStore(defaults){return browser.storage.local.get(defaults);}
async function baccusActiveTab(tab){if(tab&&tab.id!=null)return tab;const tabs=await browser.tabs.query({active:true,currentWindow:true});return tabs[0]||null;}
async function baccusRuntimeRun(key,tab,arg){const target=await baccusActiveTab(tab);if(!target)return false;try{await browser.tabs.sendMessage(target.id,{type:"baccus-run",key,arg});return true;}catch(e){try{await browser.tabs.executeScript(target.id,{file:"features-runtime.js"});await browser.tabs.sendMessage(target.id,{type:"baccus-run",key,arg});return true;}catch(e2){await notifyExt("Baccus","このページでは実行できません");return false;}}}
async function baccusOpenPanel(key,tab){const target=await baccusActiveTab(tab);const url=browser.runtime.getURL("panel.html?key="+encodeURIComponent(key)+(target?"&tab="+target.id:""));await browser.tabs.create({url});}
async function baccusOpenSettings(hash){await browser.tabs.create({url:browser.runtime.getURL("settings.html"+(hash?"#"+hash:""))});}
async function baccusOpenSidebar(item){if(item)await browser.storage.local.set({sidebarCurrent:item});try{await fetch("https://baccus.invalid/state?d="+encodeURIComponent(JSON.stringify({type:"open-sidebar",section:item||"tabs"})),{mode:"no-cors",cache:"no-store"});}catch(e){}}
async function baccusSearchUrl(text){const s=await baccusStore({searchEngine:"DuckDuckGo",customSearchTemplate:""});let template=s.searchEngine==="カスタム"&&s.customSearchTemplate?s.customSearchTemplate:BACCUS_SEARCH_ENGINES[s.searchEngine]||BACCUS_SEARCH_ENGINES.DuckDuckGo;return template.replace("%s",encodeURIComponent(text));}
async function baccusDownloadText(filename,text,type){const url=URL.createObjectURL(new Blob([text],{type:type||"text/plain"}));try{await browser.downloads.download({url,filename,saveAs:true});}finally{setTimeout(()=>URL.revokeObjectURL(url),60000);}}
async function baccusRecordNotification(title,message,url){const s=await baccusStore({notificationHistory:[],features:{}});const history=[{title,message,url:url||"",time:Date.now()},...(s.notificationHistory||[])].slice(0,200);await browser.storage.local.set({notificationHistory:history});const f=s.features||{};if(f.notify18==="なし")return;const options={type:"basic",iconUrl:"icons/white-512.png",title,message};if(f.notify08==="音"||f.notify08==="音とバイブ")options.silent=false;else if(f.notify08==="バイブ"||f.notify08==="オフ")options.silent=true;try{const id=await browser.notifications.create(options);const minutes=Number(f.notify10);if(minutes>0)setTimeout(()=>browser.notifications.clear(id),minutes*60000);}catch(e){}}
function baccusBytesToBase64(bytes){let text="";for(let i=0;i<bytes.length;i+=8192)text+=String.fromCharCode(...bytes.subarray(i,i+8192));return btoa(text);}
function baccusBase64ToBytes(text){const raw=atob(text);const bytes=new Uint8Array(raw.length);for(let i=0;i<raw.length;i++)bytes[i]=raw.charCodeAt(i);return bytes;}
async function baccusVaultKey(){const s=await baccusStore({vaultKey:""});if(s.vaultKey)return crypto.subtle.importKey("raw",baccusBase64ToBytes(s.vaultKey),{name:"AES-GCM"},false,["encrypt","decrypt"]);const raw=crypto.getRandomValues(new Uint8Array(32));await browser.storage.local.set({vaultKey:baccusBytesToBase64(raw)});return crypto.subtle.importKey("raw",raw,{name:"AES-GCM"},false,["encrypt","decrypt"]);}
async function baccusEncrypt(value){const iv=crypto.getRandomValues(new Uint8Array(12));const data=new TextEncoder().encode(JSON.stringify(value));const cipher=await crypto.subtle.encrypt({name:"AES-GCM",iv},await baccusVaultKey(),data);return {iv:baccusBytesToBase64(iv),data:baccusBytesToBase64(new Uint8Array(cipher))};}
async function baccusDecrypt(value){if(!value||!value.iv||!value.data)return null;try{const plain=await crypto.subtle.decrypt({name:"AES-GCM",iv:baccusBase64ToBytes(value.iv)},await baccusVaultKey(),baccusBase64ToBytes(value.data));return JSON.parse(new TextDecoder().decode(plain));}catch(e){return null;}}
async function baccusVaultList(name){const s=await baccusStore({[name]:[]});const out=[];for(const item of s[name]||[]){const plain=await baccusDecrypt(item.secret);out.push({...item,...(plain||{}),secret:undefined});}return out;}
async function baccusVaultSave(name,item){const s=await baccusStore({[name]:[]});const list=s[name]||[];const secret=await baccusEncrypt({username:item.username||"",password:item.password||"",card:item.card||"",expiry:item.expiry||"",cvc:item.cvc||"",name:item.name||"",address:item.address||"",phone:item.phone||"",email:item.email||"",totp:item.totp||""});const record={id:item.id||Date.now()+"-"+Math.random().toString(16).slice(2),host:item.host||"",url:item.url||"",title:item.title||"",time:Date.now(),secret};const index=list.findIndex(x=>x.id===record.id||(record.host&&x.host===record.host&&(item.username||"")===x.usernameHint));if(index>=0)list[index]=record;else list.unshift(record);record.usernameHint=item.username||"";await browser.storage.local.set({[name]:list.slice(0,500)});return record;}
async function baccusClearData(kind){const types={cache:true};if(kind==="cookies")Object.assign(types,{cookies:true,localStorage:true,indexedDB:true});else if(kind==="site")Object.assign(types,{cache:true,cookies:true,localStorage:true,indexedDB:true,serviceWorkers:true,pluginData:true});else if(kind==="all")Object.assign(types,{cache:true,cookies:true,downloads:true,formData:true,history:true,indexedDB:true,localStorage:true,passwords:true,serviceWorkers:true});try{await browser.browsingData.remove({since:0},types);}catch(e){}if(kind==="history"||kind==="all")try{await browser.history.deleteAll();}catch(e){}if(kind==="bookmarks"||kind==="all"){try{const tree=await browser.bookmarks.getTree();const remove=async nodes=>{for(const node of nodes||[]){if(node.children)await remove(node.children);else if(node.id)await browser.bookmarks.remove(node.id);}};await remove(tree[0]&&tree[0].children);}catch(e){}}await notifyExt("Baccus","削除しました");}
async function baccusScreenshot(tab,delay){if(delay)await new Promise(r=>setTimeout(r,delay));const target=await baccusActiveTab(tab);const dataUrl=await browser.tabs.captureVisibleTab(target?target.windowId:null,{format:"png"});await browser.storage.local.set({lastScreenshot:dataUrl,lastScreenshotTime:Date.now()});await browser.downloads.download({url:dataUrl,filename:"baccus-"+new Date().toISOString().replace(/[:.]/g,"-")+".png",saveAs:true});}
async function baccusSplit(tab,url){const s=await baccusStore({splitWindowId:null});if(s.splitWindowId){try{await browser.windows.remove(s.splitWindowId);await browser.storage.local.set({splitWindowId:null});return;}catch(e){}}const target=await baccusActiveTab(tab);const win=await browser.windows.getCurrent();const width=Math.max(480,Math.floor((win.width||1200)/2));const created=await browser.windows.create({url:url||(target&&target.url)||browser.runtime.getURL("home.html"),type:"normal",left:(win.left||0)+width,top:win.top||0,width,height:win.height||800});await browser.storage.local.set({splitWindowId:created.id});}
async function baccusPwaInfo(tab){const target=await baccusActiveTab(tab);if(!target)return null;try{return await browser.tabs.sendMessage(target.id,{type:"baccus-pwa"});}catch(e){try{await browser.tabs.executeScript(target.id,{file:"features-runtime.js"});return await browser.tabs.sendMessage(target.id,{type:"baccus-pwa"});}catch(e2){return null;}}}
function baccusPwaRecord(info,tab){const manifest=info&&info.manifest||{};const start=manifest.start_url?new URL(manifest.start_url,info.manifestUrl||tab.url).href:tab.url;const scope=manifest.scope?new URL(manifest.scope,info.manifestUrl||tab.url).href:new URL("/",start).href;let icon="";const icons=Array.isArray(manifest.icons)?manifest.icons:[];const sorted=[...icons].sort((a,b)=>{const size=x=>Math.max(...String(x.sizes||"0").split(/\s+/).map(v=>parseInt(v)||0));return size(b)-size(a);});if(sorted[0])icon=new URL(sorted[0].src,info.manifestUrl||tab.url).href;return {id:new URL(start).origin+new URL(start).pathname,name:manifest.name||manifest.short_name||tab.title||new URL(start).hostname,shortName:manifest.short_name||"",startUrl:start,scope,display:manifest.display||"browser",themeColor:manifest.theme_color||"",backgroundColor:manifest.background_color||"",orientation:manifest.orientation||"",icon,manifestUrl:info&&info.manifestUrl||"",shortcuts:Array.isArray(manifest.shortcuts)?manifest.shortcuts:[],hasServiceWorker:!!(info&&info.hasServiceWorker),serviceWorkerState:info&&info.serviceWorkerState||"",badge:info&&info.badge||0,installedAt:Date.now(),lastOpened:0};}
async function baccusInstallPwa(tab,homeOnly){const target=await baccusActiveTab(tab);if(!target||!target.url)return;const info=await baccusPwaInfo(target);const record=baccusPwaRecord(info||{},target);const s=await baccusStore({pwaInstalled:[],pwaHistory:[],features:{}});const list=(s.pwaInstalled||[]).filter(x=>x.id!==record.id);list.unshift(record);await browser.storage.local.set({pwaInstalled:list});try{const found=await browser.bookmarks.search({url:record.startUrl});if(!found.length)await browser.bookmarks.create({title:record.name,url:record.startUrl});}catch(e){}const platform=(navigator.userAgentData&&navigator.userAgentData.platform||navigator.platform||"").toLowerCase();if(platform.includes("win"))await baccusDownloadText(record.name.replace(/[\\/:*?"<>|]/g,"_")+".url","[InternetShortcut]\r\nURL="+record.startUrl+"\r\nIconFile="+record.icon+"\r\n","text/plain");else if(platform.includes("mac"))await baccusDownloadText(record.name.replace(/[/:]/g,"_")+".webloc",'<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>URL</key><string>'+record.startUrl.replace(/&/g,"&amp;")+"</string></dict></plist>","application/xml");else await baccusDownloadText(record.name.replace(/[/]/g,"_")+".desktop","[Desktop Entry]\nType=Link\nName="+record.name+"\nURL="+record.startUrl+"\nIcon="+record.icon+"\n","text/plain");await baccusRecordNotification(homeOnly?"ホーム画面に追加しました":"PWAをインストールしました",record.name+(record.hasServiceWorker?" / Service Workerあり":""),record.startUrl);}
async function baccusOpenPwa(record){const s=await baccusStore({pwaInstalled:[],pwaHistory:[],features:{}});const list=(s.pwaInstalled||[]).map(x=>x.id===record.id?{...x,lastOpened:Date.now()}:x);const history=[{id:record.id,name:record.name,url:record.startUrl,time:Date.now()},...(s.pwaHistory||[])].slice(0,100);await browser.storage.local.set({pwaInstalled:list,pwaHistory:history});const mode=s.features&&s.features.pwa15;if(mode==="タブ"||record.display==="browser"){await browser.tabs.create({url:record.startUrl});return;}const win=await browser.windows.create({url:record.startUrl,type:record.display==="minimal-ui"?"panel":"popup",width:1100,height:800});if(record.themeColor){try{await browser.theme.update(win.id,{colors:{frame:record.themeColor,toolbar:record.themeColor,toolbar_text:"#ffffff",tab_selected:record.backgroundColor||record.themeColor,tab_text:"#ffffff",icons:"#ffffff"}});}catch(e){}}if(record.display==="fullscreen"){try{await browser.windows.update(win.id,{state:"fullscreen"});}catch(e){}}}
async function baccusAutoconfig(payload){try{await fetch("https://baccus.invalid/state?d="+encodeURIComponent(JSON.stringify(payload)),{mode:"no-cors",cache:"no-store"});}catch(e){}}
async function baccusRunAction(key,tab,arg){
  const target=await baccusActiveTab(tab);
  if(BACCUS_RUNTIME_ACTIONS.has(key))return baccusRuntimeRun(key,target,arg);
  if(BACCUS_PANEL_ACTIONS.has(key))return baccusOpenPanel(key,target);
  switch(key){
    case "reload": if(target)await browser.tabs.reload(target.id); return;
    case "back": if(target)try{await browser.tabs.goBack(target.id);}catch(e){} return;
    case "forward": if(target)try{await browser.tabs.goForward(target.id);}catch(e){} return;
    case "homePage": if(target)await browser.tabs.update(target.id,{url:browser.runtime.getURL("home.html")});else await browser.tabs.create({url:browser.runtime.getURL("home.html")}); return;
    case "desktopSiteToggle": {const s=await baccusStore({features:{}});const features={...(s.features||{}),desktopSite:!(s.features&&s.features.desktopSite)};await browser.storage.local.set({features});if(target)await browser.tabs.reload(target.id,{bypassCache:true});await notifyExt("デスクトップ表示",features.desktopSite?"オン":"オフ");return;}
    case "fullscreen": {const win=await browser.windows.getCurrent();await browser.windows.update(win.id,{state:win.state==="fullscreen"?"normal":"fullscreen"});return;}
    case "bookmark": {if(!target||!target.url)return;const found=await browser.bookmarks.search({url:target.url});if(found.length){for(const item of found)await browser.bookmarks.remove(item.id);await notifyExt("ブックマーク","削除しました");}else{await browser.bookmarks.create({title:target.title||target.url,url:target.url});await notifyExt("ブックマーク","追加しました");}return;}
    case "readingListAdd": {if(!target)return;const s=await baccusStore({readingList:[]});const list=[{title:target.title||target.url,url:target.url,time:Date.now()},...(s.readingList||[]).filter(x=>x.url!==target.url)];await browser.storage.local.set({readingList:list.slice(0,200)});await notifyExt("リーディングリスト","追加しました");return;}
    case "savePDF": case "print17": if(target)await browser.tabs.saveAsPDF({}); return;
    case "print01": if(target)await browser.tabs.print(); return;
    case "shot01": await baccusScreenshot(target,0); return;
    case "shot11": await baccusScreenshot(target,3000); return;
    case "newTab": await browser.tabs.create({url:browser.runtime.getURL("home.html")}); return;
    case "duplicateTab": if(target)await browser.tabs.duplicate(target.id); return;
    case "closeTab": if(target)await browser.tabs.remove(target.id); return;
    case "undoCloseTab": case "recentClosed": {const sessions=await browser.sessions.getRecentlyClosed({maxResults:10});const found=sessions.find(x=>x.tab)||sessions[0];if(found&&found.tab)await browser.sessions.restore(found.tab.sessionId);else if(found&&found.window)await browser.sessions.restore(found.window.sessionId);else await notifyExt("最近閉じたタブ","ありません");return;}
    case "pinTab": if(target)await browser.tabs.update(target.id,{pinned:!target.pinned}); return;
    case "privateTab": await browser.windows.create({url:target&&target.url||browser.runtime.getURL("home.html"),incognito:true}); return;
    case "splitToggle": case "split05": await baccusSplit(target); return;
    case "win06": if(target)await browser.windows.create({tabId:target.id}); return;
    case "tabSearch": await baccusOpenSidebar("tabs"); return;
    case "installPwa": await baccusInstallPwa(target,false); return;
    case "addHome": await baccusInstallPwa(target,true); return;
    case "openDownloads": case "downloadsList": await baccusOpenSidebar("downloads"); return;
    case "downloadResume": {const items=await browser.downloads.search({orderBy:["-startTime"],limit:50});let count=0;for(const item of items){if(item.canResume){try{await browser.downloads.resume(item.id);count++;}catch(e){}}}await notifyExt("ダウンロード再開",count?count+"件再開しました":"再開できるものがありません");return;}
    case "historyList": await baccusOpenSidebar("history"); return;
    case "bookmarkList": await baccusOpenSidebar("bookmarks"); return;
    case "clearCache": await baccusClearData("cache"); return;
    case "openStore": await browser.tabs.create({url:"https://addons.mozilla.org/firefox/"}); return;
    case "extensions": await baccusOpenSettings("extensions"); return;
    case "userscripts": await baccusOpenSettings("scripts"); return;
    case "panel16": await baccusOpenSettings("my"); return;
    case "openSettings": await baccusOpenSettings(""); return;
    case "sidebarKeyboardShortcut": await baccusOpenPanel(key,target); return;
    default:
      if(target&&await baccusRuntimeRun(key,target,arg))return;
      await baccusOpenPanel(key,target);
  }
}
async function baccusBridge(kind,data,sender){
  const tab=sender&&sender.tab?sender.tab:await baccusActiveTab(null);
  switch(kind){
    case "featureAction": await baccusRunAction(data.key,tab,data); return null;
    case "pwaInfo": {if(!tab)return null;const record=baccusPwaRecord(data,tab);const s=await baccusStore({pwaSeen:{},pwaInstalled:[],features:{}});const seen={...(s.pwaSeen||{}),[record.id]:record};const installed=(s.pwaInstalled||[]).map(x=>x.id===record.id?{...x,...record,installedAt:x.installedAt,lastOpened:x.lastOpened}:x);await browser.storage.local.set({pwaSeen:seen,pwaInstalled:installed});try{await browser.browserAction.setBadgeText({tabId:tab.id,text:s.features&&s.features.pwa06&&record.badge?String(record.badge):""});}catch(e){}if(s.features&&s.features.pwa05&&record.hasServiceWorker&&data.notification)await baccusRecordNotification(record.name,String(data.notification),record.startUrl);return record;}
    case "openTab": await browser.tabs.create({url:data.url}); return null;
    case "openBackgroundTab": await browser.tabs.create({url:data.url,active:false}); return null;
    case "openPrivate": await browser.windows.create({url:data.url||browser.runtime.getURL("home.html"),incognito:true}); return null;
    case "openExternal": await browser.tabs.create({url:data.url}); return null;
    case "openSplit": await baccusSplit(tab,data.url); return null;
    case "searchText": await browser.tabs.create({url:await baccusSearchUrl(data.text||"")}); return null;
    case "share": await browser.storage.local.set({pendingShare:data});await baccusOpenPanel("sharePage",tab);return null;
    case "bookmarkAdd": await browser.bookmarks.create({title:data.title||data.url,url:data.url});return null;
    case "readingListAdd": {const s=await baccusStore({readingList:[]});await browser.storage.local.set({readingList:[{title:data.title||data.url,url:data.url,time:Date.now()},...(s.readingList||[]).filter(x=>x.url!==data.url)].slice(0,200)});return null;}
    case "passwordSave": {const s=await baccusStore({features:{}});if(s.features&&s.features.pw01===false)return null;await baccusVaultSave("passwords",{host:data.host,url:tab&&tab.url,title:tab&&tab.title,username:data.username,password:data.password});return null;}
    case "passwordAutofill": {const list=await baccusVaultList("passwords");return list.find(x=>x.host===data.host)||null;}
    case "formAutofill": {const list=await baccusVaultList("forms");return list[0]||null;}
    case "payAutofill": {const list=await baccusVaultList("payments");return list[0]||null;}
    case "offlineSave": {const s=await baccusStore({offlinePages:[]});const page={name:data.name||data.title||data.url,url:data.url,title:data.title||"",html:String(data.html||"").slice(0,2000000),time:Date.now()};await browser.storage.local.set({offlinePages:[page,...(s.offlinePages||[]).filter(x=>x.url!==page.url)].slice(0,100)});return {saved:true,name:page.name};}
    case "offlineDelete": {const s=await baccusStore({offlinePages:[]});await browser.storage.local.set({offlinePages:(s.offlinePages||[]).filter(x=>x.name!==data.name&&x.url!==data.url)});return null;}
    case "clearSiteData": await baccusClearData("site");return null;
    case "clearHistory": await baccusClearData("history");return null;
    case "clearBookmarks": await baccusClearData("bookmarks");return null;
    case "clearCache": await baccusClearData("cache");return null;
    case "clearCookies": await baccusClearData("cookies");return null;
    case "clearAllData": await baccusClearData("all");return null;
    case "notify": await baccusRecordNotification(data.title||"Baccus",data.message||"",data.url||tab&&tab.url||"");return null;
    case "macroSave": await browser.storage.local.set({macros:data.macros||[]});return null;
    case "switchTab": {const tabs=await browser.tabs.query({currentWindow:true});const index=tabs.findIndex(x=>x.active);const next=tabs[(index+(data.delta||1)+tabs.length)%tabs.length];if(next)await browser.tabs.update(next.id,{active:true});return null;}
    case "switchTabIndex": {const tabs=await browser.tabs.query({currentWindow:true});const next=tabs[data.index];if(next)await browser.tabs.update(next.id,{active:true});return null;}
    case "focusAddress": await baccusAutoconfig({type:"focus-address"});return null;
    case "toggleSidebar": try{await fetch("https://baccus.invalid/state?d="+encodeURIComponent(JSON.stringify({type:"toggle-sidebar"})),{mode:"no-cors",cache:"no-store"});}catch(e){}return null;
    case "toggleSplit": await baccusSplit(tab);return null;
    case "switchWorkspace": {const s=await baccusStore({workspaces:[],currentWorkspace:""});const list=s.workspaces||[];const index=typeof data.index==="number"?data.index:list.findIndex(x=>x.name===s.currentWorkspace)+1;const ws=list[index%Math.max(1,list.length)];if(ws)await baccusSwitchWorkspace(ws.name);return null;}
    case "findInPage": await baccusOpenPanel("findInPage",tab);return null;
    case "voiceSearch": await baccusOpenPanel("voiceSearch",tab);return null;
    case "pictureInPicture": await baccusRuntimeRun("pictureInPicture",tab);return null;
    case "gameMode": case "externalDisplay": case "displayLink": case "rotationLock": await notifyExt("Baccus",data.enabled===false?"オフ":"オン");return null;
    case "showSidebar": await baccusOpenSidebar("tabs");return null;
    case "startAutoAdd": {try{const found=await browser.bookmarks.search({url:data.url});if(!found.length)await browser.bookmarks.create({title:data.title||data.url,url:data.url});}catch(e){}return null;}
    case "duplicateCheck": {const tabs=await browser.tabs.query({});const seen=new Map();let closed=0;for(const item of tabs){if(!item.url||item.pinned)continue;if(seen.has(item.url)){await browser.tabs.remove(item.id);closed++;}else seen.set(item.url,item.id);}if(closed)await notifyExt("重複タブ",closed+"件閉じました");return null;}
    case "autoGroupTabs": case "aiOrganize": {const tabs=await browser.tabs.query({currentWindow:true});const s=await baccusStore({tabMeta:{}});const meta={...(s.tabMeta||{})};for(const item of tabs){let host="";try{host=new URL(item.url).hostname;}catch(e){}meta[item.id]={...(meta[item.id]||{}),group:host||"その他"};}await browser.storage.local.set({tabMeta:meta});await baccusOpenSidebar("tabs");return null;}
    case "workspaceAutoSwitch": {const s=await baccusStore({workspaces:[]});const ws=(s.workspaces||[]).find(x=>(x.hosts||[]).includes(data.host));if(ws)await baccusSwitchWorkspace(ws.name);return null;}
    case "sidebarPerSite": await baccusOpenSidebar("tabs");return null;
    case "syncScroll": {const tabs=await browser.tabs.query({currentWindow:true});for(const item of tabs){if(tab&&item.id===tab.id)continue;try{await browser.tabs.executeScript(item.id,{code:"window.scrollTo(0,document.documentElement.scrollHeight*"+Number(data.ratio||0)+")"});}catch(e){}}return null;}
    case "mediaState": if(tab)try{await browser.browserAction.setBadgeText({tabId:tab.id,text:data.playing?"▶":""});}catch(e){}return null;
    case "privateStart": await browser.windows.create({url:browser.runtime.getURL("home.html"),incognito:true});return null;
    case "closeTab": if(tab)await browser.tabs.remove(tab.id);return null;
    default: return null;
  }
}
async function baccusSwitchWorkspace(name){
  const s=await baccusStore({workspaces:[],currentWorkspace:""});
  const list=s.workspaces||[];
  const currentTabs=await browser.tabs.query({currentWindow:true});
  const currentName=s.currentWorkspace||"メイン";
  let next=list.map(x=>x.name===currentName?{...x,urls:currentTabs.map(t=>t.url).filter(Boolean)}:x);
  if(!next.some(x=>x.name===currentName))next.push({name:currentName,urls:currentTabs.map(t=>t.url).filter(Boolean),hosts:[]});
  const target=next.find(x=>x.name===name)||{name,urls:[browser.runtime.getURL("home.html")],hosts:[]};
  await browser.storage.local.set({workspaces:next,currentWorkspace:name});
  const created=[];
  for(const url of target.urls&&target.urls.length?target.urls:[browser.runtime.getURL("home.html")])created.push(await browser.tabs.create({url,active:false}));
  if(created[0])await browser.tabs.update(created[0].id,{active:true});
  for(const item of currentTabs){if(!item.pinned)try{await browser.tabs.remove(item.id);}catch(e){}}
}
browser.runtime.onMessage.addListener((message,sender)=>{
  if(!message)return undefined;
  if(message.type==="baccus-action"){return baccusRunAction(message.key,sender&&sender.tab,message.arg).then(()=>({ok:true})).catch(async e=>{await notifyExt("Baccus",String(e&&e.message||e));return {ok:false,error:String(e&&e.message||e)};});}
  if(message.type==="baccus-feature"){
    let data={};try{data=JSON.parse(message.json||"{}");}catch(e){}
    return baccusBridge(message.kind,data,sender).catch(async e=>{await notifyExt("Baccus",String(e&&e.message||e));return null;});
  }
  if(message.type==="baccus-panel"){
    return baccusPanelMessage(message,sender).catch(e=>({ok:false,error:String(e&&e.message||e)}));
  }
  return undefined;
});
async function baccusPanelMessage(message,sender){
  const tab=message.tabId?await browser.tabs.get(message.tabId).catch(()=>null):sender&&sender.tab;
  if(message.op==="find"){
    const result=await browser.find.find(message.query||"",{tabId:tab&&tab.id,caseSensitive:!!message.caseSensitive});
    if(browser.find.highlightResults)await browser.find.highlightResults({tabId:tab&&tab.id});
    return {ok:true,count:result.count||0};
  }
  if(message.op==="open-pwa"){await baccusOpenPwa(message.record);return {ok:true};}
  if(message.op==="install-pwa"){await baccusInstallPwa(tab,false);return {ok:true};}
  if(message.op==="switch-workspace"){await baccusSwitchWorkspace(message.name);return {ok:true};}
  if(message.op==="clear-data"){await baccusClearData(message.kind||"cache");return {ok:true};}
  if(message.op==="timer"){
    const id="baccus-timer-"+Date.now();
    await browser.alarms.create(id,{when:Date.now()+Math.max(1,Number(message.minutes)||1)*60000});
    const s=await baccusStore({timers:[]});
    await browser.storage.local.set({timers:[{id,title:message.title||"タイマー",when:Date.now()+Math.max(1,Number(message.minutes)||1)*60000},...(s.timers||[])]});
    return {ok:true};
  }
  return {ok:false};
}
if(browser.commands&&browser.commands.onCommand){
  browser.commands.onCommand.addListener(async command=>{
    if(command==="open-settings")await baccusOpenSettings("");
    else if(command==="toggle-sidebar")await baccusBridge("toggleSidebar",{},null);
    else if(command==="split-view")await baccusSplit(null);
  });
}
if(browser.alarms&&browser.alarms.onAlarm){
  browser.alarms.onAlarm.addListener(async alarm=>{
    const s=await baccusStore({timers:[]});
    const timer=(s.timers||[]).find(x=>x.id===alarm.name);
    if(timer){await baccusRecordNotification(timer.title,"時間です","");await browser.storage.local.set({timers:(s.timers||[]).filter(x=>x.id!==alarm.name)});}
  });
}
if(browser.tabs&&browser.tabs.onRemoved){
  browser.tabs.onRemoved.addListener(async tabId=>{
    const s=await baccusStore({tabMeta:{}});
    if(s.tabMeta&&s.tabMeta[tabId]){const meta={...s.tabMeta};delete meta[tabId];await browser.storage.local.set({tabMeta:meta});}
  });
}
