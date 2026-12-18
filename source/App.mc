using Toybox.Lang;
using Toybox.Application as App;
using Toybox.WatchUi as Ui;
using Toybox.System;
using Toybox.Notifications;
using Toybox.Background;
using Toybox.Time;
using Toybox.Time.Gregorian as Cal;
using Toybox.Position;
using Toybox.Communications as Net;
using Toybox.Math;
using Toybox.Timer;

(:background)
class HalteApp extends App.AppBase {
 function initialize(){AppBase.initialize();}
 function getInitialView(){
  var front=new $.Front();
  return [front,new $.Controls(front)];
 }
 function getServiceDelegate(){return [new $.AlarmService()];}
}
(:background)
class AlarmService extends System.ServiceDelegate {
 function initialize(){ServiceDelegate.initialize();}
 function onTemporalEvent(){
  var a=App.Storage.getValue("alarm") as Lang.Array or Null;
  if(a!=null && a.size()>=5 && a[0]<=Time.now().value()+60){
   if(a[1]>Time.now().value()){try{Notifications.showNotification(a[2],a[3],{:body=>a[4]});}catch(e){}}
   App.Storage.deleteValue("alarm");
  }
  Background.exit(null);
 }
}
function clock(epoch){
 var t=Cal.info(new Time.Moment(epoch),Time.FORMAT_SHORT);
 return t.hour.format("%02d")+":"+t.min.format("%02d");
}
function utc(s){
 return Cal.moment({:year=>s.substring(0,4).toNumber(),:month=>s.substring(5,7).toNumber(),:day=>s.substring(8,10).toNumber(),:hour=>s.substring(11,13).toNumber(),:minute=>s.substring(14,16).toNumber(),:second=>s.substring(17,19).toNumber()}).value();
}
function storedArray(key) as Lang.Array or Null {
 var raw=App.Storage.getValue(key);
 if(raw instanceof Lang.Array){return raw as Lang.Array;}
 return null;
}
function favorites(){
 var a=storedArray("fav");
 if(a==null){return [];}
 var changed=false;
 for(var i=0;i<a.size();i++){
  if(a[i].size()<4){
   var r=lookup(a[i][1],a[i][0]);
   if(r!=null){a[i]=[a[i][0],a[i][1],r[0],r[1]];changed=true;}
  }
 }
 if(changed){App.Storage.setValue("fav",a);}
 return a;
}
function stopIndex(a,s){if(s==null){return -1;}for(var i=0;i<a.size();i++){if(a[i][1].equals(s[1])){return i;}}return -1;}
function isFavorite(s){return stopIndex(favorites(),s)>=0;}
function addFavorite(s){var f=favorites();if(stopIndex(f,s)>=0){return true;}if(f.size()>=20){return false;}f.add(s);App.Storage.setValue("fav",f);return true;}
function removeFavorite(s){var f=favorites();var i=stopIndex(f,s);if(i>=0){f.remove(f[i]);App.Storage.setValue("fav",f);}App.Storage.deleteValue("route"+s[1]);App.Storage.deleteValue("routes"+s[1]);App.Storage.deleteValue("alias"+s[1]);App.Storage.deleteValue("walk"+s[1]);App.Storage.deleteValue("board"+s[1]);}
function preferences(s){var a=storedArray("routes"+s[1]);if(a!=null){return a;}var old=storedArray("route"+s[1]);if(old!=null && old.size()>=2){return [old];}return [];}
function preference(s){var p=preferences(s);return p.size()>0?p[0]:null;}
function routeIndex(a,line,dest,mode){for(var i=0;i<a.size();i++){if(matches(a[i],line,dest,mode)){return i;}}return -1;}
function matchesAny(a,line,dest,mode){return a==null || a.size()==0 || routeIndex(a,line,dest,mode)>=0;}
function samePrefs(a,b){if(a==null || b==null || a.size()!=b.size()){return false;}for(var i=0;i<a.size();i++){var ma=a[i].size()>2?a[i][2]:null;var mb=b[i].size()>2?b[i][2]:null;if(!matches(a[i],b[i][0],b[i][1],mb) || (ma==null)!=(mb==null) || (ma!=null && !ma.equals(mb))){return false;}}return true;}
function savePreferences(s,a){App.Storage.setValue("routes"+s[1],a);if(a.size()>0){App.Storage.setValue("route"+s[1],a[0]);}else{App.Storage.deleteValue("route"+s[1]);}}
function setting(key,defaultValue){var value=App.Storage.getValue(key);return value==null?defaultValue:value;}
function walkTime(s){return App.Storage.getValue("walk"+s[1]);}
function stopDisplayName(s){var a=App.Storage.getValue("alias"+s[1]);return a==null?s[0]:a;}
function shortStop(s){var a=stopDisplayName(s);if(a.equals(s[0])){var comma=a.find(", ");if(comma!=null && comma+2<a.length()){var tail=a.substring(comma+2,a.length());if(tail.equals("Busstation") || tail.equals("Station")){return a.substring(0,comma);}return tail;}}return a;}
function routeSummary(s){var a=preferences(s);if(a.size()==0){return "Alle lijnen";}return a[0][0]+" > "+a[0][1]+(a.size()>1?" +"+(a.size()-1):"");}
function distanceTo(s,lat,lon){if(s==null || s.size()<4 || lat==null || lon==null){return null;}var y=(s[2]/100000.0-lat)*111200;var x=(s[3]/100000.0-lon)*111200*Math.cos(lat*0.017453293);return Math.sqrt(x*x+y*y).toNumber();}
function nearestFavorite(a,lat,lon){var best=null;var low=0;for(var i=0;i<a.size();i++){var d=distanceTo(a[i],lat,lon);if(d!=null && (best==null || d<low)){best=a[i];low=d;}}return best;}
function requestStop(s){App.Storage.setValue("lastStop",s[1]);App.Storage.setValue("showStop",s);}
// All menus use Menu2. Close these pages without removing the app's base view.
function returnHome(){for(var i=0;i<8;i++){var current=Ui.getCurrentView()[0];if(!(current instanceof Ui.Menu2)){break;}Ui.popView(Ui.SLIDE_IMMEDIATE);}}
function showStop(s){requestStop(s);returnHome();}
function transport(mode){
 if(mode==null){return "OV";}
 if("BUS".equals(mode) || "COACH".equals(mode)){return "Bus";}
 if("TRAM".equals(mode)){return "Tram";}
 if("SUBWAY".equals(mode) || "METRO".equals(mode)){return "Metro";}
 if("FERRY".equals(mode) || "SHIP".equals(mode)){return "Veer";}
 if("RAIL".equals(mode) || "REGIONAL_RAIL".equals(mode) || "REGIONAL_FAST_RAIL".equals(mode) || "LONG_DISTANCE".equals(mode) || "HIGH_SPEED_RAIL".equals(mode) || "NIGHT_RAIL".equals(mode) || "INTERCITY".equals(mode) || "SUBURBAN".equals(mode)){return "Trein";}
 return "OV";
}
function routeLabel(r){
 var mode=r["mode"];var line=r["routeShortName"];
 // A train number can change each departure. Use a stable train category instead.
 if(transport(mode).equals("Trein")){
  if("LONG_DISTANCE".equals(mode) || "INTERCITY".equals(mode)){return "IC";}
  if("HIGH_SPEED_RAIL".equals(mode)){return "HSL";}
  if("REGIONAL_RAIL".equals(mode) || "SUBURBAN".equals(mode)){return "Trein";}
  return "Trein";
 }
 if(line==null || line.equals("")){line=r["displayName"];}
 if(line==null || line.equals("")){line=transport(mode);}
 return line;
}
function routeDestination(r){var d=r["headsign"];if((d==null || d.equals("")) && r["tripTo"]!=null){d=r["tripTo"]["name"];}return d;}
function matches(pref,line,dest,mode){return pref==null || (pref.size()>=2 && pref[0].equals(line) && pref[1].equals(dest) && (pref.size()<3 || pref[2]==null || pref[2].equals(mode)));}
function isCancelled(r,p){return r["cancelled"]==true || r["tripCancelled"]==true || p["cancelled"]==true;}
function noPickup(r,p){return "NOT_ALLOWED".equals(p["pickupType"]) || "NOT_ALLOWED".equals(r["pickupDropoffType"]);}
// Keep only the fields needed on the watch, and skip malformed individual rows.
// row = [departure,line,destination,mode,track,delay,realtime,tripId,cancelled,scheduled]
function compactRow(r){
 try{
  if(!(r instanceof Lang.Dictionary)){return null;}
  var obj=r as Lang.Dictionary;var place=obj["place"];if(!(place instanceof Lang.Dictionary)){return null;}var p=place as Lang.Dictionary;
  var cancelled=isCancelled(obj,p);if(p["departure"]==null || (!cancelled && noPickup(obj,p))){return null;}
  var dep=utc(p["departure"]);if(dep<=Time.now().value()){return null;}
  var line=routeLabel(obj);var dest=routeDestination(obj);var m=obj["mode"];
  if(dest==null || dest.equals("")){return null;}
  var tr=p["track"];if(tr==null){tr=p["scheduledTrack"];}if(tr!=null){tr=tr.toString();}
  var planned=p["scheduledDeparture"]==null?dep:utc(p["scheduledDeparture"]);
  return [dep,line,dest,m,tr,(dep-planned)/60,obj["realTime"]==true,obj["tripId"],cancelled,planned];
 }catch(e){return null;}
}
function compactRows(rows){var result=[];if(!(rows instanceof Lang.Array)){return result;}var source=rows as Lang.Array;for(var i=0;i<source.size();i++){var r=compactRow(source[i]);if(r!=null){result.add(r);}}return result;}
function firstRide(rows,prefs){var first=null;for(var i=0;i<rows.size();i++){var r=rows[i];if(!r[8] && r[0]>Time.now().value() && matchesAny(prefs,r[1],r[2],r[3]) && (first==null || r[0]<first[0])){first=r;}}return first;}
function nextRide(rows,first){if(first==null){return null;}var next=null;for(var i=0;i<rows.size();i++){var r=rows[i];if(!r[8] && r[0]>first[0] && matches([first[1],first[2],first[3]],r[1],r[2],r[3]) && (next==null || r[0]<next)){next=r[0];}}return next;}
function rideId(s,r){var kind=transport(r[3]);var label=(kind.equals(r[1]) || kind.equals("Trein")?r[1]:kind+" "+r[1])+" "+r[2];var sub=clock(r[0]);if(r[4]!=null && !r[4].equals("")){sub+=" • "+r[4];}return [:ride,r[0],label,sub,s[0],s,r[1],r[2],r[3],r[7],r[9]];}
function favoriteMenu(s){
 var f=favorites();var m=menuPage("★ Favorieten ("+f.size()+")",s);
 for(var i=0;i<f.size();i++){var current=s!=null && s[1].equals(f[i][1]);item(m,(current?"✓ ":"★ ")+stopDisplayName(f[i]),routeSummary(f[i]),[:show,f[i]]);}
 item(m,"+ Halte toevoegen","Zoek in de buurt",:gps);
 if(s!=null){item(m,"Deze halte beheren",shortStop(s),:manage);}
 item(m,"Automatisch kiezen","Dichtstbijzijnde favoriet",:auto);
 item(m,"Instellingen","Letters, thema en meldingen",:settings);
}
function manageMenu(s){
 if(s==null){return;}var m=menuPage(shortStop(s),s);
 item(m,isFavorite(s)?"★ Favoriet bewaard":"★ Halte bewaren",isFavorite(s)?"Tik om te verwijderen":"Voeg toe aan favorieten",:fav);
 item(m,"Vaste lijnen",routeSummary(s),:routes);
 item(m,"Naam geven","Thuis, Werk, School...",:aliasmenu);
 var walk=walkTime(s);item(m,"Looptijd",walk==null?"Niet ingesteld":walk+" minuten",:walkmenu);
 item(m,"Alle vertrektijden",null,[:board,s]);
}
function routesMenu(s){var a=preferences(s);var m=menuPage("Vaste lijnen",s);for(var i=0;i<a.size();i++){item(m,"★ "+a[i][0]+" "+a[i][1],"Tik om te verwijderen",[:dropRoute,a[i]]);}item(m,"+ Lijn toevoegen","Kies uit vertrektijden",[:board,s]);}
function designMenu(s){
 var m=menuPage("Instellingen",s);
 if(s!=null){var walk=walkTime(s);item(m,"Looptijd",walk==null?"Niet ingesteld":walk+" minuten",:walkmenu);}
 item(m,"Extra buffer",setting("buffer",2)+" min",:buffermenu);
 item(m,"Lettergrootte",["Normaal","Groot","Extra groot"][setting("size",1)],:sizemenu);
 item(m,"Thema",["Focus","Noir","Transit"][setting("theme",0)],:thememenu);
 item(m,"Vertrektrilling",setting("vibe",false)?"Aan (bij open app)":"Uit",:vibetoggle);
 item(m,"Herinnering","Bekijken of wissen",:status);
 item(m,"Bronnen","Testversie 3.1.1",:info);
}
function chooseRide(id,fromHome){
 var m=menuPage(fromHome?"Herinnering":id[2],id);var s=id[5];var prefs=preferences(s);
 var current=routeIndex(prefs,id[6],id[7],id.size()>8?id[8]:null)>=0;
 if(!fromHome){item(m,current?"★ Vaste lijn verwijderen":"★ Vaste lijn toevoegen",current?"Andere favorieten blijven":"Bewaar halte, lijn en richting",current ? :unset : :pin);item(m,"Toon deze halte",shortStop(s),[:show,s]);}
 var walk=walkTime(s);var now=Time.now().value();
 var activeAlarm=storedArray("alarm");if(activeAlarm!=null && activeAlarm.size()>=5 && activeAlarm[0]>now){item(m,"Melding "+clock(activeAlarm[0]),"Bekijken of wissen",:status);}
 if(walk!=null && walk>0){var go=id[1]-(walk+setting("buffer",2))*60;if(go>now+5){item(m,"Meld wanneer ik weg moet",clock(go)+" • schatting",[:set,go]);}}
 var n=0;
 for(var j=0;j<5;j++){var lead=[1,3,5,10,15][j];var at=id[1]-lead*60;if(at>now+5){item(m,"Meld "+lead+" min vooraf",clock(at)+" • vervangt vorige",[:set,at]);n++;}}
 if(n==0){item(m,"Vertrekt zo","Te laat voor melding",:back);}
 item(m,"Ik ben bij de halte","Toon tijd tot de rit",[:walkMode,2,s]);
 if(walk!=null && walk>0){item(m,"Ik vertrek vanaf vaste plek",walk+" min lopen",[:walkMode,1,s]);}
 item(m,"Looptijd instellen","Voor deze halte",[:walkstop,s]);
 if(fromHome){item(m,current?"★ Vaste lijn verwijderen":"★ Vaste lijn toevoegen",current?"Andere favorieten blijven":"Bewaar halte, lijn en richting",current ? :unset : :pin);}
}
function menuPage(title,context){
 var m=new Ui.Menu2({:title=>title});
 Ui.pushView(m,new Actions(context),Ui.SLIDE_UP);
 return m;
}
function item(m,label,sub,id){m.addItem(new Ui.MenuItem(label,sub,id,{}));}
function message(title,body){var m=menuPage(title,null);item(m,body,"Terug",:back);}
class Actions extends Ui.Menu2InputDelegate {
 var ctx;var panel;var stop;var tries=0;var cursor=null;var busy=false;var closed=false;var gpsSearch=false;var gpsTimer;
 function initialize(c){Menu2InputDelegate.initialize();ctx=c;}
 function onBack() as Void {closeSearch();closed=true;Ui.popView(Ui.SLIDE_DOWN);}
 function closeSearch(){if(gpsSearch){gpsSearch=false;try{Position.enableLocationEvents(Position.LOCATION_DISABLE,method(:located));}catch(e){}if(gpsTimer!=null){gpsTimer.stop();}}}
 function gpsTimeout() as Void {if(gpsSearch){closeSearch();fail("Geen GPS-fix");}}
 function onSelect(it){
  var id=it.getId();
  if(id==:back){onBack();}
  else if(id==:home){depart(["Oosterhout, Busstation","NL:S:73258000",5164493,486579]);}
  else if(id==:info){var m=menuPage("Bronnen",null);item(m,"Transitous","transitous.org/sources/",:back);item(m,"OVapi en NDOV","Haltes 18-12-2026",:back);item(m,"Testversie 3.1.1","Niet voor verkoop",:back);item(m,"© OpenStreetMap","bijdragers",:back);}
  else if(id==:gps){
   // Give the search its own delegate, so Back cancels the GPS request.
   var a=new Actions(null);a.startNearby();
  }
  else if(id==:favs){favoriteMenu(ctx);}
  else if(id==:manage){manageMenu(ctx);}
  else if(id==:routes){routesMenu(ctx);}
  else if(id==:auto){App.Storage.setValue("autoStop",true);returnHome();}
  else if(id==:settings){designMenu(ctx);}
  else if(id==:walkmenu){walkMenu(ctx);}
  else if(id==:aliasmenu){var nm=menuPage("Naam favoriet",ctx);var names=["Thuis","Werk","School","Station","Overig"];for(var q=0;q<names.size();q++){item(nm,names[q],null,[:renameStop,names[q]]);}item(nm,"Originele naam",ctx[0],[:renameStop,null]);}
  else if(id==:buffermenu){var bm=menuPage("Extra buffer",null);for(var b=0;b<=5;b++){item(bm,b+" min",null,[:buffer,b]);}}
  else if(id==:sizemenu){var sz=menuPage("Lettergrootte",null);var sizes=["Normaal","Groot","Extra groot"];for(var z=0;z<sizes.size();z++){item(sz,sizes[z],null,[:size,z]);}}
  else if(id==:thememenu){var tm=menuPage("Thema",null);var themes=["Focus","Noir","Transit"];for(var t=0;t<themes.size();t++){item(tm,themes[t],null,[:theme,t]);}}
  else if(id==:vibetoggle){var enabled=!setting("vibe",false);App.Storage.setValue("vibe",enabled);it.setSubLabel(enabled?"Aan (bij open app)":"Uit");Ui.requestUpdate();}
  else if(id instanceof Lang.Array && id[0]==:walkstop){walkMenu(id[1]);}
  else if(id instanceof Lang.Array && id[0]==:walk){if(id[1]<0){App.Storage.deleteValue("walk"+ctx[1]);}else{App.Storage.setValue("walk"+ctx[1],id[1]);}showStop(ctx);}
  else if(id instanceof Lang.Array && id[0]==:renameStop){if(id[1]==null){App.Storage.deleteValue("alias"+ctx[1]);}else{App.Storage.setValue("alias"+ctx[1],id[1]);}showStop(ctx);}
  else if(id instanceof Lang.Array && id[0]==:walkMode){var st=id.size()>2?id[2]:ctx;requestStop(st);App.Storage.setValue("walkMode",[st[1],id[1]]);returnHome();}
  else if(id instanceof Lang.Array && (id[0]==:buffer || id[0]==:size || id[0]==:theme)){var key=id[0]==:buffer?"buffer":(id[0]==:size?"size":"theme");App.Storage.setValue(key,id[1]);returnHome();}
  else if(id==:status){
   var a=storedArray("alarm");
   if(a==null || a.size()<5 || a[1]<=Time.now().value()){message("Herinnering","Geen actieve rit");}
   else{var m=menuPage("Melding "+clock(a[0]),null);item(m,a[2],a[3],:back);item(m,"Melding wissen",a[4],:clear);}
  }
  else if(id==:clear){try{Background.deleteTemporalEvent();}catch(e){}App.Storage.deleteValue("alarm");returnHome();}
  else if(id==:fav){
   if(isFavorite(ctx)){var fm=menuPage("Halte verwijderen?",ctx);item(fm,"Verwijder favoriet",stopDisplayName(ctx),:removeFav);item(fm,"Behouden",null,:back);}
   else if(addFavorite(ctx)){showStop(ctx);}else{message("Favorieten vol","Maximaal 20 haltes");}
  }
  else if(id==:removeFav){removeFavorite(ctx);App.Storage.setValue("autoStop",true);returnHome();}
  else if(id==:refresh){if(!busy){cursor=null;tries=0;request();}}
  else if(id==:more){if(!busy && cursor!=null){request();}}
  else if(id instanceof Lang.Array && id[0]==:show){showStop(id[1]);}
  else if(id instanceof Lang.Array && (id[0]==:stop || id[0]==:board)){var a=new Actions(null);a.depart(id[1]);}
  else if(id instanceof Lang.Array && id[0]==:dropRoute){var a=preferences(ctx);var r=id[1];var idx=routeIndex(a,r[0],r[1],r.size()>2?r[2]:null);if(idx>=0){a.remove(a[idx]);savePreferences(ctx,a);}showStop(ctx);}
  else if(id==:pin || id==:unset){
   var s=ctx[5];var a=preferences(s);var m=ctx.size()>8?ctx[8]:null;var idx=routeIndex(a,ctx[6],ctx[7],m);
   if(id==:unset){if(idx>=0){a.remove(a[idx]);}}
   else{if(idx<0 && a.size()>=8){message("Lijnen vol","Maximaal 8 per halte");return;}if(!addFavorite(s)){message("Favorieten vol","Maximaal 20 haltes");return;}if(idx<0){a.add([ctx[6],ctx[7],m]);}}
   savePreferences(s,a);showStop(s);
  }
  else if(id instanceof Lang.Array && id[0]==:ride){chooseRide(id,false);}
  else if(id instanceof Lang.Array && id[0]==:set){
   if(id[1]<=Time.now().value()){message("Te laat","Kies een latere tijd");return;}
   try{
    Background.registerForTemporalEvent(new Time.Moment(id[1]));
    App.Storage.setValue("alarm",[id[1],ctx[1],ctx[2],ctx[3],ctx[4],ctx[5][1],ctx.size()>9?ctx[9]:null,ctx[1]-id[1]]);
    showStop(ctx[5]);
   }catch(e){message("Niet ingesteld","Garmin: kies later");}
  }
 }
 function walkMenu(s){if(s==null){return;}var m=menuPage("Looptijd",s);var times=[0,1,2,3,4,5,6,7,8,9,10,12,15,20,25,30];for(var j=0;j<times.size();j++){item(m,times[j]+" min",times[j]==0?"Geen loopadvies":null,[:walk,times[j]]);}item(m,"Uitschakelen","Geen vertrekadvies",[:walk,-1]);}
 function startNearby(){
  panel=new Ui.Menu2({:title=>"Haltes dichtbij"});item(panel,"GPS zoeken…","Ga naar buiten",:back);Ui.pushView(panel,self,Ui.SLIDE_UP);
  gpsTimer=new Timer.Timer();gpsSearch=true;
  try{Position.enableLocationEvents(Position.LOCATION_ONE_SHOT,method(:located));if(gpsSearch){gpsTimer.start(method(:gpsTimeout),30000,false);}}catch(e){closeSearch();fail("GPS niet beschikbaar");}
 }
 function fail(msg){if(closed || panel==null){return;}panel.deleteItem(0);item(panel,msg,"Terug",:back);Ui.requestUpdate();}
 function located(info as Position.Info) as Void {
  if(closed || !gpsSearch){return;}closeSearch();
  if(info.position==null || info.accuracy==Position.QUALITY_NOT_AVAILABLE){fail("Geen GPS-fix");return;}
  var p=info.position.toDegrees();var y=(p[0]*100000).toNumber();var x=(p[1]*100000).toNumber();
  var best=[];var k=(y/10000)*100+x/10000;
  for(var v=-1;v<=1;v++){for(var h=-1;h<=1;h++){
   var rows=tile(k+100*v+h);
   for(var i=0;i<rows.size();i++){
    var r=rows[i];var dy=(r[0]-y)*1.112;var dx=(r[1]-x)*1.112*Math.cos(p[0]*0.017453293);
    var d=Math.sqrt(dx*dx+dy*dy).toNumber();var j=0;
    var duplicate=-1;for(var q=0;q<best.size();q++){if(best[q][2].equals(r[3])){duplicate=q;break;}}
    if(duplicate>=0){if(best[duplicate][0]<=d){continue;}best.remove(best[duplicate]);}
    while(j<best.size() && best[j][0]<=d){j++;}
    if(j>=8 || d>6000){continue;}
    if(best.size()<8){best.add(null);}
    for(var b=best.size()-1;b>j;b--){best[b]=best[b-1];}
    best[j]=[d,r[2],r[3],r[0],r[1]];
   }
  }}
  if(best.size()==0){fail("Geen halte binnen 6 km");return;}
  panel.deleteItem(0);
  for(var a=0;a<best.size();a++){var t=best[a];var st=[t[1],t[2],t[3],t[4]];item(panel,(isFavorite(st)?"★ ":"")+t[1],t[0]+" m",[:stop,st]);}
  Ui.requestUpdate();
 }
 function depart(s){
  stop=s;ctx=s;panel=new Ui.Menu2({:title=>shortStop(s)});Ui.pushView(panel,self,Ui.SLIDE_UP);tries=0;cursor=null;request();
 }
 function clearPanel(){while(panel.getItem(0)!=null){panel.deleteItem(0);}}
 function request(){
  if(closed || panel==null || busy){return;}busy=true;clearPanel();item(panel,"Ritten laden…","Via Garmin Connect",:back);
  var query={"stopId"=>"nl-OpenOV_"+stop[1],"withAlerts"=>"false","n"=>(tries==0?10:4)};if(cursor!=null){query["pageCursor"]=cursor;}
  try{Net.makeWebRequest("https://api.transitous.org/api/v5/stoptimes",query,
   {:method=>Net.HTTP_REQUEST_METHOD_GET,:responseType=>Net.HTTP_RESPONSE_CONTENT_TYPE_JSON,:headers=>{"User-Agent"=>"Halteblik-Garmin/0.3.1.1 (https://github.com/barmando/halteblik-garmin)"}},method(:received));}catch(e){busy=false;clearPanel();item(panel,"Opnieuw laden","Geen verbinding",:refresh);item(panel,"Toon deze halte",null,[:show,stop]);}
 }
 function received(code as Lang.Number,raw as Null or Lang.ByteArray or Lang.Dictionary or Lang.String or Toybox.PersistedContent.Iterator) as Void {
  if(closed){return;}busy=false;
  if(code!=200 || !(raw instanceof Lang.Dictionary)){
   if(code==-402 && tries==0){tries=1;cursor=null;request();return;}
   clearPanel();item(panel,"Opnieuw laden","Verbinding "+code,:refresh);item(panel,"Toon deze halte",null,[:show,stop]);Ui.requestUpdate();return;
  }
  var data=raw as Lang.Dictionary;var rr=data["stopTimes"];if(!(rr instanceof Lang.Array)){clearPanel();item(panel,"Opnieuw laden","Geen ritgegevens",:refresh);return;}
  var rows=compactRows(rr);var previous=cursor;cursor=data["nextPageCursor"];if(cursor!=null && (cursor.equals("") || cursor.equals(previous))){cursor=null;}
  clearPanel();var prefs=preferences(stop);
  if(rows.size()==0){item(panel,"Geen ritten in beeld","Probeer later",:back);}
  for(var i=0;i<rows.size();i++){
   var r=rows[i];var id=rideId(stop,r);var sub=id[3];
   if(r[8]){sub+=" vervallen";}else if(r[6]){sub+=" live";if(r[5]>0){sub+=" +"+r[5];}}else{sub+=" gepland";}
   var pinned=routeIndex(prefs,r[1],r[2],r[3])>=0;
   item(panel,(pinned?"★ ":"")+id[2],sub,r[8] ? :back : id);
  }
  if(cursor!=null){item(panel,"Latere ritten","Volgende pagina",:more);}
  item(panel,"Vernieuwen","Actuele vertrektijden",:refresh);
  item(panel,"Toon op startscherm",routeSummary(stop),[:show,stop]);
  item(panel,isFavorite(stop)?"★ Halte bewaard":"★ Halte bewaren",isFavorite(stop)?"Beheren":"Voeg toe aan favorieten",isFavorite(stop)? :manage : :fav);
  Ui.requestUpdate();
 }
}

function options(s){
 var m=menuPage("Menu",s);
 item(m,"★ Favorieten","Haltes en vaste lijnen",:favs);
 item(m,"Haltes dichtbij","Zoek met GPS",:gps);
 if(s!=null){item(m,"Deze halte beheren",shortStop(s),:manage);item(m,"Alle vertrektijden",null,[:board,s]);}
 item(m,"Herinnering","Bekijken of wissen",:status);
 item(m,"Instellingen","Looptijd, letters en thema",:settings);
 item(m,"Bronnen","OV-gegevens",:info);
}
