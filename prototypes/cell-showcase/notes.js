export function bindReview({$,toast,openPose,poseLink,pause,context}) {
    const key="suborned.cell-movement.notes.v1";
    let entries=[];
    try {
        const saved=JSON.parse(localStorage.getItem(key)||"[]");
        if(Array.isArray(saved))entries=saved.filter(n=>typeof n?.text==="string"&&typeof n?.link==="string"&&Number.isFinite(n.time));
    } catch { /* Storage can be disabled in private browsing. */ }
    const where=n=>n.role+" · "+n.move+" · "+n.time.toFixed(2)+" s"+(n.compare?" · Cell":"");
    function store(){
        try{localStorage.setItem(key,JSON.stringify(entries));}
        catch{toast("Browser storage unavailable. Download your notes to keep them.");}
        render();
    }
    function render(){
        $("note-count").textContent=entries.length;$("export-notes").disabled=!entries.length;$("saved-notes").replaceChildren();
        for(const n of entries){
            const row=document.createElement("article"),name=document.createElement("strong"),body=document.createElement("p");
            const replay=document.createElement("button"),remove=document.createElement("button");
            name.textContent=where(n);body.textContent=n.text;replay.textContent="Open pose";remove.textContent="Remove";
            replay.onclick=()=>{$("notes").close();openPose(n.link);};
            remove.onclick=()=>{entries=entries.filter(entry=>entry!==n);store();};
            row.append(name,body,replay,remove);$("saved-notes").append(row);
        }
    }
    let captured;
    function openNotes(focus){
        pause();captured={...context(),link:poseLink()};$("note-context").textContent=where(captured);
        $("note-text").value="";$("notes").showModal();if(focus)$("note-text").focus();
    }
    $("open-notes").onclick=()=>openNotes(false);$("new-note").onclick=()=>openNotes(true);
    $("note-form").onsubmit=e=>{
        e.preventDefault();
        const body=$("note-text").value.trim();if(!body){$("note-text").focus();return;}
        entries.unshift({...captured,text:body});$("note-text").value="";store();
    };
    $("export-notes").onclick=()=>{
        const data=entries.map(n=>({...n,link:new URL(n.link,location.href).href}));
        const url=URL.createObjectURL(new Blob([JSON.stringify(data,null,2)],{type:"application/json"}));
        const a=document.createElement("a");a.href=url;a.download="suborned-movement-notes.json";a.click();
        setTimeout(()=>URL.revokeObjectURL(url),2000);
    };
    document.querySelectorAll("[data-close]").forEach(b=>b.onclick=()=>$(b.dataset.close).close());
    $("studies").onclick=()=>{pause();$("study-dialog").showModal();};
    let localUrl;
    function releaseStudy(){
        $("study-player").replaceChildren();
        if(localUrl){URL.revokeObjectURL(localUrl);localUrl=null;}
    }
    $("study-dialog").addEventListener("close",()=>{releaseStudy();$("study-file").value="";$("study-status").textContent="";});
    $("study-file").onchange=async e=>{
        const file=e.target.files?.[0];if(!file)return;
        releaseStudy();$("study-status").textContent="";
        if(file.size>32*1024*1024||!file.name.toLowerCase().endsWith(".html")){
            $("study-status").textContent="Choose the standalone Scout movement lab HTML file.";return;
        }
        const source=await file.text();
        if(!$("study-dialog").open || $("study-file").files[0]!==file)return;
        if(!source.includes('id="assets"')||!source.includes("scout-vaults")&&!source.includes("Keep running")){
            $("study-status").textContent="This file does not contain the Scout traversal player.";return;
        }
        // This file never leaves the device. An opaque sandbox isolates its scripts
        // from the public review page, its saved notes and its clipboard controls.
        localUrl=URL.createObjectURL(new Blob([source],{type:"text/html"}));
        const frame=document.createElement("iframe");frame.title="Private Scout traversal player";
        frame.setAttribute("sandbox","allow-scripts");frame.src=localUrl;$("study-player").append(frame);
    };
    render();
}
