import * as T from "three";

function satin(color, metalness=.15) {
    return new T.MeshStandardMaterial({color, metalness, roughness:.44});
}

function box(group, size, center, finish) {
    const object = new T.Mesh(new T.BoxGeometry(...size), finish);
    object.position.set(...center);
    object.castShadow = object.receiveShadow = true;
    group.add(object);
}

// Keep the two obstacle edges square so the visible surface agrees with the contact test.
export function bonnet(stage, {height, width, depth}) {
    const group = new T.Group();
    const enamel = satin(0xbc4d39,.3), trim = satin(0xd8b981,.61), plinth = satin(0x293c46);
    box(group,[width-.12,.12,depth-.08],[0,.06,0],plinth);
    box(group,[width,height-.12,depth],[0,(height+.12)/2,0],enamel);
    for(const side of [-1,1]) {
        box(group,[width,.018,.008],[0,height-.06,side*(depth/2+.004)],trim);
        for(let i=-2;i<=2;i++) box(group,[.004,.035,.075],
            [side*(width/2+.002),height-.16,i*.12],plinth);
    }
    stage.add(group);
    return group;
}

export function parapet(stage, {height, width, depth}) {
    const group = new T.Group();
    const stone = satin(0xaf9680,.02), coping = satin(0xd2bc97,.08), brass = satin(0xcab179,.6);
    box(group,[width,height-.15,depth],[0,(height-.15)/2,depth/2],stone);
    box(group,[width,.15,depth],[0,height-.075,depth/2],coping);
    // Flush courses and a fine brass datum make hand travel legible in the side view.
    for (let y=.47;y<height-.2;y+=.47)
        box(group,[width,.009,.003],[0,y,-.0015],satin(0x817369,.03));
    for (let x=-1.5;x<=1.5;x+=.25)
        box(group,[.013,Number.isInteger(x*2)?.072:.04,.004],[x,height-.08,-.002],brass);
    stage.add(group);
    return group;
}
