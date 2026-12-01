// Coordinates in metres on the cut material, independent of its paint and placement.
export function parasolGore(mesh) {
    const {radius, radiusTop = 0, radiusBottom = radius, height, thetaStart, thetaLength} = mesh.parameters;
    const slope = (radiusBottom-radiusTop)/Math.hypot(radiusBottom-radiusTop,height);
    const bearing = thetaStart + thetaLength/2;
    const {position,uv} = mesh.attributes;
    for (let i=0; i<position.count; i++) {
        const x=position.getX(i), z=position.getZ(i);
        const angle=Math.atan2(x,z)-bearing;
        const flatAngle=Math.atan2(Math.sin(angle),Math.cos(angle))*slope;
        const radiusOnPattern=Math.hypot(x,z)/slope;
        uv.setXY(i,radiusOnPattern*Math.sin(flatAngle),radiusOnPattern*Math.cos(flatAngle));
    }
    return mesh;
}

export function timberBoard(mesh, dimensions, x, z) {
    const [along,across,thickness] = [0,1,2].sort((a,b) => dimensions[b]-dimensions[a]);
    const {position,normal,uv} = mesh.attributes;
    const offset=x*.37+z*.23, cut=offset-Math.floor(offset);
    // A board end is a single cut from the tree. Fit it inside the 96 by 64
    // texel cross-section, with the same scale in both directions.
    const endScale=Math.min(150,94/dimensions[across],62/dimensions[thickness]);
    for(let i=0; i<position.count; i++) {
        const end=Math.abs(normal.getComponent(i,along))>.92;
        const broad=Math.abs(normal.getComponent(i,thickness))>.70;
        const a=end ? across : along;
        const b=broad && !end ? across : thickness;
        let u=position.getComponent(i,a)+dimensions[a]/2, v=position.getComponent(i,b)+dimensions[b]/2;
        if (end) {
            u=(u*endScale+1+cut*(94-dimensions[across]*endScale))/150;
            v=(v*endScale+1+cut*(62-dimensions[thickness]*endScale))/150;
        } else {
            u+=cut*.91; v+=cut*.39;
        }
        // Keep the crosscut in the same draw as the lengthwise and edge grain.
        uv.setXY(i,end ? -1-u : u,v);
    }
    return mesh;
}
