using Toybox.Graphics as G;
using Toybox.Application as App;
using Toybox.Lang;
using Toybox.Time;
using Toybox.Timer;
using Toybox.WatchUi as Ui;
using Toybox.Math;
using Toybox.Position;
using Toybox.Attention;
using Toybox.Communications as Net;
using Toybox.Background;

// Request only the fields needed for the start screen. Search later pages only
// if the user's favourite is not in the first page. Bound work and memory.
class BoardFetch {
 var target;var station;var serial;var prefs;var small=false;var page=0;var cursor=null;var collected=[];
 function initialize(v,s,n,p){target=v;station=s;serial=n;prefs=p;}
 function send(){
  var query={"stopId"=>"nl-OpenOV_"+station[1],"withAlerts"=>"false","n"=>(small?4:10)};
  if(cursor!=null){query["pageCursor"]=cursor;}
  try{
   Net.makeWebRequest("https://api.transitous.org/api/v5/stoptimes",query,
    {:method=>Net.HTTP_REQUEST_METHOD_GET,:responseType=>Net.HTTP_RESPONSE_CONTENT_TYPE_JSON,
    :headers=>{"User-Agent"=>"Halteblik-Garmin/0.3.1.1 (https://github.com/barmando/halteblik-garmin)"}},method(:got));
  }catch(e){finishError();}
 }
 function finishError(){if(collected.size()>0){target.accept(serial,collected,true);}else{target.accept(serial,null,true);}}
 function got(code as Lang.Number,raw as Null or Lang.ByteArray or Lang.Dictionary or Lang.String or Toybox.PersistedContent.Iterator) as Void{
  if(target.serial!=serial){return;}
  if(code==-402 && !small && page==0){small=true;send();return;}
  if(code!=200 || !(raw instanceof Lang.Dictionary)){finishError();return;}
  var data=raw as Lang.Dictionary;var rawList=data["stopTimes"];
  if(!(rawList instanceof Lang.Array)){finishError();return;}var list=rawList as Lang.Array;
  var batch=compactRows(list);for(var i=0;i<batch.size();i++){collected.add(batch[i]);}
  var more=data["nextPageCursor"];
  var canContinue=more!=null && !more.equals("") && !more.equals(cursor) && list.size()>0;
  if(prefs.size()>0 && firstRide(collected,prefs)==null && page<2 && canContinue){cursor=more;page++;send();return;}
  target.accept(serial,collected,canContinue);
 }
}

// Update a reminder only if a fresh row identifies the exact same journey.
// A different departure on the same line must never move an existing reminder.
function updateReminder(s,rows){
 var a=storedArray("alarm");var now=Time.now().value();
 if(a==null || a.size()<8 || a[6]==null || !a[5].equals(s[1]) || a[0]<=now){return null;}
 for(var i=0;i<rows.size();i++){
  var r=rows[i];if(r[7]==null || !a[6].equals(r[7])){continue;}
  if(r[8]){try{Background.deleteTemporalEvent();}catch(e){}App.Storage.deleteValue("alarm");return "Melding: rit vervallen";}
  if(!r[6] || r[0]==a[1]){return null;}
  var at=r[0]-a[7];if(at<=now+5){at=now+5;}
  if(r[0]<=at){return "Melding: rit vertrekt zo";}
  try{Background.registerForTemporalEvent(new Time.Moment(at));a[0]=at;a[1]=r[0];a[3]=clock(r[0])+(r[4]==null?"":" • "+r[4]);App.Storage.setValue("alarm",a);return "Melding aangepast";}
  catch(e){return "Melding blijft vast";}
 }
 return null;
}

// A clear distinction between time until the user's departure and time until
// the vehicle leaves. Colours always accompany explicit words.
function departureAdvice(left,walk,buffer,allowed,old,locating,kind,mint,grey){
 var vehicle=kind.toLower();var label="min tot "+vehicle;var color=mint;var advice="";var seconds=left;
 if(old){return [left,"min (oude data)","Oude gegevens",grey];}
 if(locating){return [left,label,"GPS zoekt...",grey];}
 if(walk!=null && walk>0 && allowed){
  var spare=left-(walk+buffer)*60;
  if(left<walk*60){return [left,label,"MOGELIJK TE LAAT",0xFF6868];}
  if(spare<=0){return [0,"vertrekken","TIJD OM TE GAAN",0xFFAA50];}
  seconds=spare;label="min tot je weg moet";
  if(spare<=180){color=0xF8DB60;advice="MAAK JE KLAAR";}
  else{advice="Nog even tijd";}
 }else if(left<=180){color=0xFFAA50;advice="VERTREKT BIJNA";}
 else if(walk!=null && walk>0 && !allowed){advice="Check looptijd";}
 return [seconds,label,advice,color];
}

class Front extends Ui.View{
 var station=null;var ride=null;var pref=[];var serial=0;
 var active=false;var gps=false;var locating=false;var state="";var fresh=0;var next=0;
 var ticker;var waited=0;var width=390;var big;var bigCompact;var nowFont;var medium;var regular;var tiny;
 var following=null;var track=null;var real=false;var delay=0;
 var stale=false;var formatSize=1;var mode=null;var hapticKey="";
 var walk=null;var buffer=2;var theme=0;var vibrate=false;var actionFont;var headingFont;var badgeFont;
 var firstOpen=true;var lat=null;var lon=null;var positionAt=0;var walkingMode=0;
 var loading=false;var requestedAt=0;var tripId=null;var planned=null;var notice=null;var noticeAt=0;
 function initialize(){View.initialize();ticker=new Timer.Timer();}
 function font(px,fallback){
  if(G has :getVectorFont){
   try{var f=G.getVectorFont({:face=>["RobotoCondensedBold","RobotoBold","RobotoCondensed","Roboto"],:size=>px});if(f!=null){return f;}}catch(e){}
   try{var h=G.getFontHeight(fallback);if(h>0){var sf=G.getVectorFont({:font=>fallback,:scale=>px.toFloat()/h});if(sf!=null){return sf;}}}catch(e2){}
  }
  return fallback;
 }
 function setFonts(){
  formatSize=setting("size",1);var w=width;
  big=font(w*(formatSize==0?25:(formatSize==2?32:30))/100,G.FONT_NUMBER_HOT);
  bigCompact=font(w*(formatSize==0?22:(formatSize==2?26:24))/100,G.FONT_NUMBER_HOT);
  nowFont=font(w*23/100,G.FONT_LARGE);
  headingFont=font(w*(formatSize==0?10:(formatSize==2?13:12))/100,G.FONT_LARGE);
  badgeFont=font(w*(formatSize==0?9:(formatSize==2?11:10))/100,G.FONT_MEDIUM);
  medium=font(w*(formatSize==0?8:(formatSize==2?10:9))/100,G.FONT_MEDIUM);
  regular=font(w*(formatSize==0?8:(formatSize==2?9:8))/100,G.FONT_SMALL);
  actionFont=font(w*(formatSize==0?7:(formatSize==2?9:8))/100,G.FONT_SMALL);
  tiny=font(w*7/100,G.FONT_TINY);
 }
 function onLayout(dc){width=dc.getWidth();setFonts();}
 function onShow(){
  active=true;setFonts();theme=setting("theme",0);buffer=setting("buffer",2);vibrate=setting("vibe",false);
  var a=favorites();var s=storedArray("showStop");var auto=firstOpen || setting("autoStop",false);
  App.Storage.deleteValue("showStop");App.Storage.deleteValue("autoStop");
  if(s!=null){auto=false;}
  else if(auto){
   var last=App.Storage.getValue("lastStop");
   for(var i=0;i<a.size();i++){if(a[i][1].equals(last)){s=a[i];break;}}
   if(s==null && a.size()>0){s=a[0];}
  }else{s=station;}
  firstOpen=false;locating=false;gps=false;
  if(s==null){station=null;ride=null;following=null;serial++;loading=false;state="Kies een halte";}
  else{switchTo(s);}
  var wm=storedArray("walkMode");App.Storage.deleteValue("walkMode");
  if(wm!=null && wm.size()>=2 && station!=null && wm[0].equals(station[1])){walkingMode=wm[1];}
  if(s!=null && ((auto && a.size()>1) || (walk!=null && walk>0 && walkingMode==0 && !positionFresh()))){startGps(auto && a.size()>1);}
  ticker.start(method(:tick),2000,true);Ui.requestUpdate();
 }
 function startGps(selectNearest){
  locating=selectNearest;gps=true;waited=Time.now().value();
  try{Position.enableLocationEvents(Position.LOCATION_ONE_SHOT,method(:fix));}
  catch(e){gps=false;locating=false;}
 }
 function stopGps(){
  var was=gps;gps=false;locating=false;
  if(was){try{Position.enableLocationEvents(Position.LOCATION_DISABLE,method(:fix));}catch(e){}}
 }
 function onHide(){active=false;ticker.stop();stopGps();}
 function fix(info as Position.Info) as Void{
  if(!active || !gps){return;}var choose=locating;stopGps();
  if(info.position==null || info.accuracy==Position.QUALITY_NOT_AVAILABLE){Ui.requestUpdate();return;}
  var p=info.position.toDegrees();lat=p[0];lon=p[1];positionAt=Time.now().value();
  if(choose){var best=nearestFavorite(favorites(),lat,lon);if(best!=null){App.Storage.setValue("lastStop",best[1]);switchTo(best);}}
  Ui.requestUpdate();
 }
 function positionFresh(){return lat!=null && lon!=null && Time.now().value()-positionAt<=300;}
 function walkAllowed(){
  if(walk==null || walk<=0 || walkingMode==2){return false;}
  if(walkingMode==1){return true;}
  if(locating || !positionFresh()){return false;}
  var d=distanceTo(station,lat,lon);
  // Straight-line distance is a plausibility check, NOT a walking route.
  return d!=null && d<=walk*100+100 && d>70;
 }
 function switchTo(s){
  var old=pref;pref=preferences(s);walk=walkTime(s);
  var changed=station==null || !station[1].equals(s[1]);
  if(changed){walkingMode=0;hapticKey="";notice=null;}
  if(changed || !samePrefs(old,pref)){
   station=s;ride=null;following=null;fresh=0;stale=false;loading=false;tripId=null;planned=null;loadCache();reload();
  }else{station=s;if(Time.now().value()>=next || stale || (ride!=null && ride[1]<=Time.now().value())){reload();}}
 }
 function reload(){
  if(station==null){return;}var now=Time.now().value();
  if(loading && now-requestedAt<30){return;}
  serial++;loading=true;requestedAt=now;next=now+60;
  if(ride==null){state="Ritten laden";}
  var req=new BoardFetch(self,station,serial,pref);req.send();Ui.requestUpdate();
 }
 function tick() as Void{
  var now=Time.now().value();
  if(gps && now-waited>30){stopGps();}
  if(loading && now-requestedAt>=30){serial++;loading=false;stale=true;state="Geen verbinding";}
  if(ride!=null && now>=ride[1]){ride=null;following=null;reload();}
  else if(station!=null && now>=next){reload();}
  if(ride!=null && now-fresh>600){ride=null;following=null;state="Geen verbinding";}
  if(ride!=null && !stale && !locating && walkAllowed() && vibrate && now-fresh<120){
   var left=ride[1]-now;var threshold=(walk+buffer)*60;
   var key=station[1]+":"+(tripId==null?ride[1].toString():tripId);
   if(left>0 && left<=threshold && left>=walk*60 && !key.equals(hapticKey)){
    hapticKey=key;
    try{if(Attention has :vibrate){Attention.vibrate([new Attention.VibeProfile(80,300),new Attention.VibeProfile(0,200),new Attention.VibeProfile(80,400)]);}}catch(e){}
   }
  }
  Ui.requestUpdate();
 }
 function makeRide(dep,line,dest,m){return rideId(station,[dep,line,dest,m,track,delay,real,tripId,false,planned]);}
 function loadCache(){
  var c=storedArray("board"+station[1]);if(c==null){c=storedArray("lastBoard");}
  var now=Time.now().value();
  if(c==null || c.size()<10 || !c[0].equals(station[1]) || c[1]<=now || c[2]>now || now-c[2]>600 || !matchesAny(pref,c[3],c[4],c[5])){return;}
  fresh=c[2];mode=c[5];track=c[6];delay=c[7];real=c[8];following=c[9];tripId=c.size()>10?c[10]:null;planned=c.size()>11?c[11]:null;
  ride=makeRide(c[1],c[3],c[4],mode);stale=true;
 }
 function accept(n,rows,limited){
  if(serial!=n){return;}loading=false;
  var now=Time.now().value();
  if(rows==null){stale=true;state="Geen verbinding";if(ride!=null && (now-fresh>600 || ride[1]<=now)){ride=null;following=null;}Ui.requestUpdate();return;}
  var update=updateReminder(station,rows);if(update!=null){notice=update;noticeAt=now;}
  ride=null;following=null;delay=0;state="Geen rit in beeld";fresh=now;stale=false;
  var first=firstRide(rows,pref);
  if(first!=null){
   following=nextRide(rows,first);mode=first[3];track=first[4];delay=first[5];real=first[6];tripId=first[7];planned=first[9];ride=makeRide(first[0],first[1],first[2],mode);
  }else if(pref.size()>0){state=limited?"Vaste rit niet in beeld":"Geen vaste rit gevonden";for(var i=0;i<rows.size();i++){var r=rows[i];if(r[8] && matchesAny(pref,r[1],r[2],r[3])){state="Rit vervallen";break;}}}
  try{
   var key="board"+station[1];
   if(ride!=null){var c=[station[1],ride[1],fresh,ride[6],ride[7],mode,track,delay,real,following,tripId,planned];if(isFavorite(station)){App.Storage.setValue(key,c);}App.Storage.setValue("lastBoard",c);}
   else{App.Storage.deleteValue(key);var old=storedArray("lastBoard");if(old!=null && old.size()>0 && old[0].equals(station[1])){App.Storage.deleteValue("lastBoard");}}
  }catch(e){}
  Ui.requestUpdate();
 }
 function write(dc,y,face,str,col,limit){
  if(str==null){return;}var maxWidth=width*limit/100;var text=str;
  if(dc.getTextWidthInPixels(str,face)>maxWidth){
   // Keep the text readable: reduce one step only, then use an ellipsis.
   if(face==headingFont && dc.getTextWidthInPixels(str,medium)<=maxWidth){face=medium;}
   else if(face==badgeFont && dc.getTextWidthInPixels(str,medium)<=maxWidth){face=medium;}
   else if(face==big && dc.getTextWidthInPixels(str,bigCompact)<=maxWidth){face=bigCompact;}
   else if((face==regular || face==actionFont) && dc.getTextWidthInPixels(str,tiny)<=maxWidth){face=tiny;}
   else{
    while(text.length()>1 && dc.getTextWidthInPixels(text+"...",face)>maxWidth){text=text.substring(0,text.length()-1);}
    if(text.length()<str.length()){text+="...";}
   }
  }
  dc.setColor(col,G.COLOR_TRANSPARENT);dc.drawText(width/2,width*y/1000,face,text,G.TEXT_JUSTIFY_CENTER|G.TEXT_JUSTIFY_VCENTER);
 }
 function destination(dc,text,white){
  if(dc.getTextWidthInPixels(text,headingFont)<=width*82/100){write(dc,324,headingFont,text,white,82);return false;}
  // Prefer a two-line wrap at a word boundary. Never scale the destination to tiny text.
  var best=-1;
  for(var i=1;i<text.length()-1;i++){if(text.substring(i,i+1).equals(" ") && dc.getTextWidthInPixels(text.substring(0,i),medium)<=width*78/100){best=i;}}
  if(best>0){write(dc,302,medium,text.substring(0,best),white,78);write(dc,380,medium,text.substring(best+1,text.length()),white,84);return true;}
  else{write(dc,324,medium,text,white,82);return false;}
 }
 function routeHeader(dc,line,dest,kind,color,white){
  var w=width;var x=w/2;
  var label=kind.equals(line)?kind:kind+" "+line;
  if(kind.equals("Trein") && !line.equals("Trein")){label=line;}
  var bw=dc.getTextWidthInPixels(label,badgeFont)+w/14;
  var dw=dc.getTextWidthInPixels(dest,headingFont);var gap=w/28;
  // Use a short line badge when the full transport label does not fit.
  if(bw+dw+gap>w*85/100 && !line.equals(label)){label=line;bw=dc.getTextWidthInPixels(label,badgeFont)+w/14;}
  if(bw+dw+gap<=w*85/100){
   var bx=(w-bw-dw-gap)/2;var cy=w*254/1000;var h=w*108/1000;
   dc.setColor(color,G.COLOR_TRANSPARENT);dc.fillRoundedRectangle(bx,cy-h/2,bw,h,w*30/1000);
   dc.setColor(0x000000,G.COLOR_TRANSPARENT);dc.drawText(bx+bw/2,cy,badgeFont,label,G.TEXT_JUSTIFY_CENTER|G.TEXT_JUSTIFY_VCENTER);
   dc.setColor(white,G.COLOR_TRANSPARENT);dc.drawText(bx+bw+gap+dw/2,cy,headingFont,dest,G.TEXT_JUSTIFY_CENTER|G.TEXT_JUSTIFY_VCENTER);
   return 0;
  }
  if(bw>w*72/100){bw=w*72/100;}
  dc.setColor(color,G.COLOR_TRANSPARENT);dc.fillRoundedRectangle(x-bw/2,w*165/1000,bw,w*103/1000,w*30/1000);
  write(dc,216,badgeFont,label,0x000000,65);
  return destination(dc,dest,white)?2:1;
 }
 function bottom(dc,white){
  var w=width;
  for(var j=0;j<2;j++){
   var bx=(j==0?35:65)*w/100;
   dc.setColor(0x24303B,G.COLOR_TRANSPARENT);dc.fillRoundedRectangle(bx-w*13/100,w*860/1000,w*26/100,w*77/1000,w*37/1000);
   dc.setColor(white,G.COLOR_TRANSPARENT);var label=j==0?"Haltes":"Ritten";var face=regular;if(dc.getTextWidthInPixels(label,face)>w*24/100){face=tiny;}dc.drawText(bx,w*898/1000,face,label,G.TEXT_JUSTIFY_CENTER|G.TEXT_JUSTIFY_VCENTER);
  }
 }
 function onUpdate(dc){
  var w=width;var x=w/2;var mint=theme==1?0xF5D49C:(theme==2?0x58C9FF:0x50E5BF);var grey=0xCED9E1;var white=0xFFFFFF;
  dc.setColor(white,0x000000);dc.clear();
  dc.setPenWidth(w/32);dc.setColor(0x26303B,G.COLOR_TRANSPARENT);dc.drawCircle(x,x,x-w/48);dc.setPenWidth(1);
  if(station==null){
   write(dc,150,medium,"Halteblik",mint,64);write(dc,385,headingFont,"Jouw OV",white,82);write(dc,515,medium,"Kies een halte",white,85);write(dc,650,regular,"Tik op Haltes",grey,80);bottom(dc,white);return;
  }
  var now=Time.now().value();var left=ride==null?0:ride[1]-now;
  var old=stale || (fresh>0 && now-fresh>120);var color=grey;
  var title=(isFavorite(station)?"★ ":"")+shortStop(station)+" ▾";
  write(dc,112,regular,title,white,61);
  if(ride==null || left<=0){
   if(pref.size()>0){write(dc,214,badgeFont,pref[0][0]+(pref.size()>1?" +"+(pref.size()-1):""),mint,72);destination(dc,pref[0][1],white);}
   if(state.equals("Vaste rit niet in beeld") || state.equals("Geen vaste rit gevonden")){write(dc,465,medium,"Vaste rit",white,86);write(dc,550,medium,"niet in beeld",white,86);}
   else{write(dc,480,medium,state,white,86);}
   write(dc,660,regular,loading?"Even geduld":"Bekijk Ritten",grey,82);
   if(locating){write(dc,748,regular,"GPS zoekt...",grey,72);}
  }else{
   var kind=transport(mode);var allowed=walkAllowed();var adviceWalk=walkingMode==2?null:walk;
   // At the stop (or confirmed nearby) the countdown is always to the vehicle.
   if(positionFresh() && distanceTo(station,lat,lon)!=null && distanceTo(station,lat,lon)<=70 && walkingMode!=1){adviceWalk=null;}
   var a=departureAdvice(left,adviceWalk,buffer,allowed,old,locating,kind,mint,grey);color=a[3];
   var secs=a[0];var label=a[1];var advice=a[2];
   if(secs<0){secs=0;}
   // Ring tracks the same countdown as the number, over its last 15 minutes.
   var angle=secs>=900?359:secs*359/900;dc.setPenWidth(w/32);dc.setColor(color,G.COLOR_TRANSPARENT);
   if(angle>0){dc.drawArc(x,x,x-w/48,G.ARC_CLOCKWISE,90,(450-angle)%360);}dc.setPenWidth(1);
   var header=routeHeader(dc,ride[6],ride[7],kind,color,white);
   var countFont=header>0?bigCompact:big;
   if(secs==0){countFont=nowFont;}
   write(dc,header==2?510:(header==1?478:445),countFont,secs==0?"NU":((secs+59)/60).toNumber().toString(),color,86);
   write(dc,608,regular,label,white,88);
   if(old){advice="OUD "+clock(fresh);}
   else if(advice.equals("")){advice=delay>0?"+"+delay+" min vertraging":(real?"Actuele tijd":"Geplande tijd");}
   // NU + vertrekken is the instruction itself, so do not repeat it below.
   if(secs!=0){write(dc,684,actionFont,advice,color,82);}
   var sub=(real?"":"~ ")+clock(ride[1]);
   if(track!=null && !track.equals("")){sub+=" • "+(kind.equals("Trein")?"Spoor ":"Perron ")+track;}
   write(dc,secs==0?720:758,regular,sub,white,79);
   var alarm=storedArray("alarm");var lower="";
   if(notice!=null && now-noticeAt<60){lower=notice;}
   else if(alarm!=null && alarm.size()>=5 && alarm[0]>now && alarm[1]>now){lower="Melding "+clock(alarm[0]);if(alarm.size()>5 && !alarm[5].equals(station[1])){lower="Melding elders";}}
   else if(following!=null && following>now){lower="Ook "+clock(following);}
   else if(delay>0){lower="+"+delay+" min";}
   if(!real && !old){if(lower.equals("")){lower="Gepland";}else if(alarm==null || alarm[0]<=now){lower="Gepland • "+lower;}}
   write(dc,818,tiny,lower,grey,69);
  }
  bottom(dc,white);
 }
 function details(){
  if(station==null){favoriteMenu(null);return;}
  var m=menuPage("Details",station);item(m,stopDisplayName(station),station[0],:back);
  if(walk!=null && walk>0){item(m,"Ik vertrek vanaf vaste plek",walk+" min lopen",[:walkMode,1]);}
  item(m,"Ik ben bij de halte","Toon tijd tot de rit",[:walkMode,2]);
  item(m,"Automatisch loopadvies","Gebruik GPS-controle",[:walkMode,0]);
  if(ride!=null){
   var label=(stale || Time.now().value()-fresh>120)?"Oud • "+clock(fresh):(real?"Actueel":"Gepland");item(m,clock(ride[1]),label,:back);
   if(track!=null && !track.equals("")){item(m,transport(mode).equals("Trein")?"Spoor "+track:"Perron "+track,null,:back);}
   if(delay!=0){item(m,(delay>0?"+":"")+delay+" min","T.o.v. dienstregeling",:back);}
   if(following!=null && following>Time.now().value()){item(m,"Ook "+clock(following),"Zelfde lijn en richting",:back);}
  }
  item(m,"Herinnering","Bekijken of wissen",:status);item(m,"Instellingen","Looptijd en weergave",:settings);
 }
}

class Controls extends Ui.BehaviorDelegate{
 var v;
 function initialize(view){BehaviorDelegate.initialize();v=view;}
 function allRides(){if(v.station!=null){var a=new Actions(null);a.depart(v.station);}else{favoriteMenu(null);}}
 function rideMenu(){if(v.ride!=null && !v.stale && Time.now().value()-v.fresh<=120 && v.ride[1]>Time.now().value()){chooseRide(v.ride,true);}else{v.details();}}
 function onTap(e as Ui.ClickEvent) as Lang.Boolean{
  var coords=e.getCoordinates();var y=coords[1];
  if(v.station==null || y<v.width*17/100){favoriteMenu(v.station);}
  else if(y>=v.width*85/100){if(coords[0]<v.width/2){favoriteMenu(v.station);}else{allRides();}}
  else if(y<v.width*37/100){allRides();}
  else if(y>=v.width*68/100){v.details();}
  else{rideMenu();}
  return true;
 }
 function onSelect() as Lang.Boolean{rideMenu();return true;}
 function onMenu() as Lang.Boolean{options(v.station);return true;}
 function onSwipe(e as Ui.SwipeEvent) as Lang.Boolean{
  if(e.getDirection()==Ui.SWIPE_UP){options(v.station);return true;}
  if(e.getDirection()==Ui.SWIPE_DOWN){v.reload();return true;}
  if(e.getDirection()==Ui.SWIPE_LEFT){allRides();return true;}
  if(e.getDirection()==Ui.SWIPE_RIGHT){favoriteMenu(v.station);return true;}
  return false;
 }
}
