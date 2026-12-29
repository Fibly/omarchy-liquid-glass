import fs from "node:fs";
import path from "node:path";
import {fileURLToPath} from "node:url";
const source=path.dirname(fileURLToPath(import.meta.url));
if (!process.argv[2] || !process.argv[3]) throw new Error("Expected OUTPUT and PAPERCRAFT directories");
process.chdir(process.argv[2]);
const mkdir=p=>fs.mkdirSync(p,{recursive:true}), write=(p,s)=>fs.writeFileSync(p,s+'\n');
const theme="theme/FiblyGlass", set="set/liquid-glass", builtin=process.argv[3];
mkdir(set);
const groups={apps:"Applications",places:"Places",devices:"Devices",mimetypes:"MimeTypes",categories:"Categories"};
for(const name in groups) mkdir(theme+"/scalable/"+name);
write(theme+"/index.theme",`[Icon Theme]
Name=Fibly Glass
Comment=Rounded translucent surfaces with pearl highlights
Inherits=Adwaita,hicolor
Directories=${Object.keys(groups).map(n=>"scalable/"+n).join(',')}

`+Object.entries(groups).map(([n,c])=>`[scalable/${n}]
Size=64
Type=Scalable
MinSize=12
MaxSize=512
Context=${c}
`).join('\n'));
const inks={
  violet:['#c89aff','#6131be','#231542','#ff93de','#adf6ff'],
  indigo:['#b3caff','#4641ae','#191641','#b599ff','#72f3ff'],
  ice:['#81e9fc','#1465b2','#10234c','#82bdff','#bdfff0'],
  mint:['#92f4d1','#11817b','#0c283a','#5fdace','#c2fff5'],
  navy:['#888fca','#283057','#111026','#9a8aff','#83e5ff'],
  pink:['#ffacdf','#b4397b','#411d45','#ff9274','#ffd2fc'],
  coral:['#ffbfaa','#c13d53','#451630','#ff9954','#ffe5bf'],
  amber:['#ffe397','#c56633','#4c2130','#ff916e','#ffedba'],
  grape:['#dbacfd','#9734bd','#39144f','#ff87df','#edd6ff'],
};
const key='M64 4 C86 4 101 4 111.8 14.8 C123.5 26.5 124 40 124 64 C124 88 123.5 101 112.5 112.2 C101.6 123.4 87.5 124 64 124 C40.5 124 26.4 123.4 15.5 112.2 C4.5 101 4 88 4 64 C4 40 4.5 26.5 16.2 14.8 C27 4 42 4 64 4Z';
const line=(d,w=6,stroke='url(#lg-pearl)',extra='')=>`<path d="${d}" fill="none" stroke="${stroke}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" ${extra}/>`;
const fill=(d,f='url(#lg-pearl)',extra='')=>`<path d="${d}" fill="${f}" ${extra}/>`;
const circle=(x,y,r,f='url(#lg-pearl)')=>`<circle cx="${x}" cy="${y}" r="${r}" fill="${f}"/>`;
function defs(palette){
 const [light,main,base,flare,prism]=inks[palette];
 return `<defs>
<linearGradient id="lg-body" x1="0" y1="0" x2=".36" y2="1">
<stop stop-color="${light}"/><stop offset=".34" stop-color="${main}"/><stop offset=".85" stop-color="${base}"/><stop offset="1" stop-color="${main}"/>
</linearGradient>
<radialGradient id="lg-aurora" cx=".88" cy="1" r=".87"><stop stop-color="${flare}" stop-opacity=".97"/><stop offset=".48" stop-color="${flare}" stop-opacity=".28"/><stop offset="1" stop-color="${main}" stop-opacity="0"/></radialGradient>
<linearGradient id="lg-kiss" x1=".18" y1="0" x2=".36" y2=".93"><stop stop-color="#fff" stop-opacity=".58"/><stop offset=".5" stop-color="${prism}" stop-opacity=".2"/><stop offset="1" stop-color="#fff" stop-opacity=".035"/></linearGradient>
<linearGradient id="lg-rim" x1=".05" y1=".19" x2=".91" y2=".85">
<stop stop-color="#fff"/><stop offset=".21" stop-color="${prism}" stop-opacity=".64"/><stop offset=".42" stop-color="#c7d7ff" stop-opacity=".19"/><stop offset=".65" stop-color="${light}" stop-opacity=".38"/><stop offset=".87" stop-color="${flare}"/><stop offset="1" stop-color="#fff7fa"/></linearGradient>
<linearGradient id="lg-pearl" x1=".22" y1="0" x2=".54" y2="1"><stop stop-color="#fff"/><stop offset=".39" stop-color="#fbfaff"/><stop offset="1" stop-color="${prism}"/></linearGradient>
<linearGradient id="lg-water" x1="0" y1="0" x2="1" y2=".35"><stop stop-color="${prism}" stop-opacity=".25"/><stop offset=".42" stop-color="#fff" stop-opacity="0"/><stop offset=".7" stop-color="${flare}" stop-opacity=".03"/><stop offset="1" stop-color="#fff" stop-opacity=".57"/></linearGradient>
</defs>`;
}
const clean=s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;');
const svg=(name,pal,body)=>`<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink" viewBox="0 0 128 128" width="128" height="128">
<title>${clean(name)}</title>
${defs(pal)}
${body}
</svg>`;
function tile(name,pal,mark) {
 const [light,main,base,flare,prism]=inks[pal];
 return svg(name,pal,`<path d="${key}" fill="${base}" opacity=".6" transform="translate(0 2)"/>
<path d="${key}" fill="url(#lg-body)" fill-opacity=".93" stroke="${base}" stroke-width="2"/>
<path d="${key}" fill="url(#lg-aurora)" stroke="url(#lg-rim)" stroke-width="2.6"/>
<path d="${key}" fill="none" stroke="url(#lg-water)" stroke-width="3" transform="translate(4.1 4.1) scale(.936)"/>
<path d="M9 61Q7 30 21 17C32 7 46 8 65 8C94 8 109 10 116 30C94 58 49 74 9 61Z" fill="url(#lg-kiss)"/>
<path d="M12 87C25 122 90 120 118 77C116 113 100 119 64 119Q19 120 12 87Z" fill="url(#lg-water)"/>
${mark}
${line("M13 35 C20 11 36 9 55 9",2.4,"#ffffff",'opacity=".8"')}
${line("M78 120 Q108 119 115 97",1.7,prism,'opacity=".7"')}`);
}
function save(category,names,art) {
 for (const name of names.split(' ')){
    write(`${theme}/scalable/${category}/${name}.svg`,art);
    if(category==='apps') write(set+'/'+name+'.svg',art);
 }
}
const tileApp=(ids,pal,mark)=>save('apps',ids,tile(ids.split(' ')[0],pal,mark));
const spark=(x,y,s)=>fill(`M${x} ${y-s}q1 ${s-1} ${s} ${s}q-${s-1} 1 -${s} ${s}q-1 -${s-1} -${s} -${s}q${s-1} -1 ${s} -${s}Z`,'#fff')
tileApp('astral','violet',
 `<ellipse cx="64" cy="64" rx="49" ry="15.5" transform="rotate(-24 64 64)" fill="none" stroke="#e5caff" stroke-width="3.5" stroke-opacity=".94"/>`+
 circle(64,64,33,'#3b1e73')+fill('M64 24L95 92L68 74L64 51L60 74L33 92Z')+
 line('M21 86 Q28 100 92 64',2.8,'#ffe2fa')+spark(99,40,10));
tileApp('media moonmochi','indigo',fill('M71 24C50 34 48 62 64 76Q82 91 104 77C98 97 76 110 54 104C31 98 19 78 24 56C28 36 47 21 71 24Z')+fill('M72 42Q72 36 78 39L102 54Q107 57 102 60L78 74Q72 77 72 71Z','#ffe1fb')+spark(47,26,6));
tileApp('kami','ice',fill('M22 69L35 29Q37 22 44 24L103 43L93 72Z','#afdcff')+
 fill('M22 52Q22 44 30 44H98Q106 44 106 52V91Q106 99 98 99H30Q22 99 22 91Z','#2851a6')+
 line('M22 52Q22 44 30 44H98Q106 44 106 52V91Q106 99 98 99H30Q22 99 22 91Z',4.2)+
 fill('M27 87L45 65Q49 61 53 65L65 79L75 71Q78 68 81 71L101 91Q100 94 96 94H32Q27 94 27 91Z')+circle(82,56,11,'#ffaddb')+spark(101,33,8));
tileApp('sidecast','mint',line('M23 58V43Q23 34 33 34H95Q105 34 105 44V85Q105 94 96 94H61',6.5)+line('M24 70Q48 70 48 94 M24 82Q36 82 36 94',5.6,'#c4fffb')+circle(24,94,4,'#fff')+fill('M59 48Q59 44 64 47L84 60Q88 62 84 65L64 78Q59 80 59 75Z'));
tileApp('foot omarchy-terminal utilities-terminal org.gnome.Console','navy',line('M34 40L57 63L34 86',8.5)+line('M66 87H94',8,'#adffff')+circle(96,34,5,'#ffbbc5'));
tileApp('omarchy-browser web-browser','ice',line('M101 64A37 37 0 1 1 27 64A37 37 0 1 1 101 64ZM27 64H101 M64 27C43 41 43 87 64 101 C85 87 85 41 64 27Z',5.7)+spark(94,31,11));
tileApp('text-editor accessories-text-editor org.gnome.TextEditor','violet',line('M66 31H40Q30 31 30 41V88Q30 98 40 98H88Q98 98 98 88V67',6)+fill('M48 81L53 65L89 29Q95 23 101 29Q107 35 101 41L65 77Z')+line('M82 38L92 48',3,'#542493'));
tileApp('preferences-system org.gnome.Settings systemsettings','navy',line('M28 40H100 M28 64H100 M28 88H100',6)+[circle(79,40,10),circle(49,64,10),circle(72,88,10)].join(''));
tileApp('application-x-executable application-default-icon view-app-grid','indigo',[38,69].flatMap(x=>[38,69].map(y=>`<rect x="${x-6}" y="${y-6}" width="29" height="29" rx="9" fill="url(#lg-pearl)"/>`)).join(''));
tileApp('accessories-calculator org.gnome.Calculator omacalc','coral',line('M34 46H56 M45 35V57 M73 46H95 M36 74L54 92M36 92L54 74 M72 77H96 M72 89H96',6.5));
tileApp('org.gnome.Calendar office-calendar','pink',line('M25 49Q25 37 37 37H91Q103 37 103 49V88Q103 100 91 100H37Q25 100 25 88Z M26 58H102 M45 28V45 M83 28V45',6)+circle(45,76,5.4)+circle(64,76,5.4)+circle(83,76,5.4));
const folderFace='M9 53Q8 43 19 43H109Q120 43 119 54L114 98Q112 111 99 111H29Q16 111 14 98Z';
function folder(pal,emblem='') {
 return svg("Folder",pal,`
 <path fill="url(#lg-body)" stroke="url(#lg-rim)" stroke-width="2" d="M10 91V33Q10 19 24 19H46Q52 19 56 24L62 30H104Q118 30 118 44V91Z"/>
 <path fill="url(#lg-pearl)" opacity=".86" d="M19 46Q19 36 27 36H101Q109 36 109 46V68H19Z"/>
 <path d="${folderFace}" fill="url(#lg-body)" stroke-width="3" stroke="url(#lg-rim)"/>
 <path d="${folderFace}" fill="url(#lg-aurora)" stroke-width="2.5" stroke="url(#lg-rim)"/>
 <path fill="url(#lg-kiss)" d="M13 55Q12 47 22 47H106Q113 47 115 53Q62 78 15 72Z"/>
 ${line("M18 51Q20 48 27 48H90",1.6,'#fff','opacity=".7"')}
 ${line("M28 106H96Q107 106 109 98",1.7,'url(#lg-water)')}
 ${emblem ? line(emblem,4.9,"#f5f6ff") : ''}`)
}
save('places','folder folder-open folder-visiting inode-directory',folder('indigo'));
const folders={
 'user-home folder-home':['violet','M44 75L64 57L84 75V94H70V81H58V94H44Z'],
 'folder-download':['mint','M64 58V83 M52 72L64 84L76 72 M44 86V94H84V86'],
 'folder-pictures folder-images':['pink','M43 61H85V94H43Z M43 88L56 74L67 84L75 77L85 88 M74 69V69.4'],
 'folder-documents':['ice','M51 57H69L79 68V96H51Z M69 57V69H79 M58 78H71 M58 87H68'],
 'folder-desktop user-desktop':['ice','M42 59H86V87H42Z M64 87V95M52 95H76'],
 'folder-videos':['coral','M44 63H71V90H44Z M71 75L85 66V89L71 80'],
 'folder-music':['grape','M59 86V65L81 59V82 M59 86A7 6 0 1 1 45 86 A7 6 0 1 1 59 86 M81 82 A6 5 0 1 1 69 82 A6 5 0 1 1 81 82'],
 'folder-publicshare folder-remote folder-network':['mint','M61 75L50 75A9 9 0 0 0 50 93H61 M67 60H78A9 9 0 0 1 78 78H67 M56 84L71 69'],
 'folder-templates':['amber','M46 62H82V94H46Z M46 73H82 M60 73V94'],
 'folder-development folder-code':['violet','M53 66L41 77L53 88 M75 66L87 77L75 88 M68 61L60 93']
};
for(const [ids,v] of Object.entries(folders)) save('places',ids,folder(...v));
save('apps','folio org.gnome.Nautilus system-file-manager',folder('ice',folders['folder-documents'][1]));
save('places','user-trash user-trash-full',tile('Trash','navy',line('M40 42L46 99H82L88 42 M32 41H96 M52 41V29H76V41 M56 58V83 M72 58V83',5.8)));
save('devices','drive-harddisk drive-harddisk-solidstate drive-removable-media drive-harddisk-usb',tile('Disk','navy',line('M28 73L38 36H90L100 73 M39 69H89Q100 69 100 81Q100 94 89 94H39Q28 94 28 81Q28 69 39 69Z')+circle(84,81,4)));
save('devices','computer video-display',tile('Display','ice',line('M27 33H101V84H27Z M64 84V98 M44 98H84',6)));
save('devices','phone phone-apple-iphone',tile('Mobile','mint',line('M45 24H83Q90 24 90 31V97Q90 104 83 104H45Q38 104 38 97V31Q38 24 45 24Z M59 93H69',6)));
const file=(pal,art)=>svg('File',pal,`<path d="M20 107V22Q20 8 34 8H75L108 41V107Q108 120 95 120H34Q20 120 20 107Z" fill="url(#lg-body)" stroke="url(#lg-rim)" stroke-width="3"/>
<path d="M75 8V30Q75 41 86 41H108" fill="url(#lg-pearl)" stroke="#fff" stroke-opacity=".55" stroke-width="2"/>
<path d="M23 24 Q24 11 38 11 H70 V37 Q70 44 84 48 Q55 67 23 58Z" fill="url(#lg-kiss)"/>
${art}`);
const files={
 'text-x-generic text-plain text-x-markdown application-x-generic':['indigo',line('M41 56H83 M41 72H86 M41 88H69',5.8)],
 'application-pdf x-office-document':['coral',line('M40 56H88 M40 72H70 M40 89H80',6)],
 'application-zip application-x-archive application-x-compressed-tar package-x-generic':['amber',line('M58 16V52 M52 22H63 M52 32H63 M52 42H63 M50 62H66V81H50Z',4.5)],
 'text-x-script application-json text-html text-x-source text-x-python text-x-csrc':['violet',line('M49 60L37 73L49 86 M79 60L91 73L79 86 M70 53L58 93',6)],
 'image-x-generic image-png image-jpeg image-webp image-svg+xml':['pink',line('M34 89L53 65L67 83L76 74L94 91H34Z',4.8)+circle(79,56,6)],
 'video-x-generic video-mp4':['grape',fill('M49 52Q49 47 54 50L85 69Q91 72 85 75L54 94Q49 97 49 91Z')],
 'audio-x-generic audio-mpeg':['mint',line('M38 68V77 M51 55V92 M64 48V98 M77 58V87 M90 66V78',6)]};
for(const [ids,[pal,art]] of Object.entries(files))save('mimetypes',ids,file(pal,art));
save('categories','applications-system preferences-other',fs.readFileSync(theme+'/scalable/apps/preferences-system.svg','utf8'));
save('categories','applications-internet',fs.readFileSync(theme+'/scalable/apps/omarchy-browser.svg','utf8'));
save('categories','applications-utilities applications-other',fs.readFileSync(theme+'/scalable/apps/application-x-executable.svg','utf8'));
// Keep the local Omarchy set's original logomarks and color tokens. The clear
// outer face is shared. Preserve sticker-only assets for small status overlays.
const colors={chatgpt:'mint','claude-desktop':'amber','omarchy-agent-claude':'amber','omarchy-agent-codex':'indigo','omarchy-agent-pi':'navy',btop:'mint','omarchy':'navy','firefox':'grape','omacut':'pink','aether':'ice','chromium':'indigo'};
for (const name of fs.readdirSync(builtin).filter(n=>n.endsWith('.svg.tpl'))) {
 const id=name.slice(0,-8);
 if (fs.existsSync(set+'/'+id+'.svg')) continue;
 const logo=path.join(builtin,id+'-logo.svg.tpl');
 const standalone=fs.existsSync(logo)&&id.startsWith('omarchy-');
 const data=fs.readFileSync(standalone?logo:path.join(builtin,name),'utf8');
 if(id.endsWith('-logo')) {write(set+'/'+name,data);continue;}
 const [x,y,w,h]=data.match(/viewBox="([^"]+)"/)[1].split(/[ ,]+/).map(Number);
 const factor=(standalone?88:93)/Math.max(w,h);
 const inner=data.slice(data.indexOf('>')+1,data.lastIndexOf('</svg>')).replace(/<(desc|title)>.*?<\/\1>/gs,'').replace(/\bhref="/g,'xlink:href="').replace(/(fill|stroke)="\{\{ icon_shadow \}\}"(?![^>]*\b\1-opacity=)/g,'$1="{{ icon_shadow }}" $1-opacity=".34"');
 const shine=inner.replaceAll('<stop stop-color="{{ icon_main }}"/>','<stop stop-color="#fcfaff"/><stop offset=".62" stop-color="{{ icon_main_end }}"/>');
 const body=`<g transform="translate(64 64) scale(${factor.toPrecision(9)}) translate(${-x-w/2} ${-y-h/2})">${shine}</g>`;
 write(set+'/'+name,tile(id,colors[id]||'navy',body));
}

for (const file of fs.readdirSync(path.join(source, "marks")).filter(n=>n.endsWith(".svg"))) {
  const artwork=fs.readFileSync(path.join(source, "marks", file));
  fs.writeFileSync(path.join(theme, "scalable/apps", file), artwork);
  fs.writeFileSync(path.join(set, file), artwork);
}
