// Measured in units of the outer rim radius. A row names the exposed stock down to
// the following row. Radial face UVs continue through the centre of the pressed lens.
const ceiling = [
    [1.00, .02, "bronze"], [.99, -.13, "bronze"], [.91, -.18, "seal"],
    [.91, -.23, "nickel"], [.94, -.27, "nickel"], [.92, -.36, "reed"],
    [.88, -.49, "reed"], [.72, -.65, "face"], [.32, -.72, "face"], [0, -.76],
];
const stage = [[1,.02,"bronze"],[.97,-.15,"seal"],[.89,-.20,"nickel"],
    [.93,-.32,"reed"],[.85,-.52,"reed"],[.70,-.64,"face"],[0,-.76]];
const apron = [[.91, .02, "bronze"], [1, -.14, "nickel"], [.94, -.28, "reed"],
    [.82, -.57, "face"], [0, -.74]];
const street = [
    [0, 1.78, "nickel"], [.18, 1.75, "bronze"], [.20, 1.64, "bronze"],
    [.59, 1.54, "nickel"], [.93, 1.31, "nickel"], [1, 1.19, "bronze"],
    [.99, 1.13, "seal"], [.72, 1.16, "reed"], [.58, .71, "reed"],
    [.40, .17, "nickel"], [.44, .12, "bronze"], [.42, .01, "bronze"], [.24, -.15, "seal"], [0, -.15],
];
const wall = [[0, 2.30, "bronze"], [1, 2.30, "bronze"], [1.04, 2.13, "bronze"],
    [1.04, 1.66, "nickel"], [.88, 1.61, "reed"], [.88, -1.60, "nickel"],
    [1.03, -1.66, "bronze"], [1.03, -2.13, "bronze"], [.97, -2.26, "bronze"], [0, -2.26]];
const across = {face:0, reed:1, nickel:0, bronze:1, seal:1};
const editions = {
    ceiling:[ceiling,18], stage:[stage,20], apron:[apron,10], dot:[[[.97,0,"nickel"],[.90,-.29,"face"],[0,-.72]],3],
    street:[street,20], wall:[wall,7], wallFar:[[[0,2.2,"bronze"],[1,2.2,"bronze"],[.89,1.65,"reed"],
        [.89,-1.65,"bronze"],[1,-2.20,"bronze"],[0,-2.20]],3],
};

export function fittingFaces(name) {
    const [rows, steps] = editions[name];
    const isWall = name === "wall" || name === "wallFar";
    const isStreet = name === "street";
    const faces = [];
    const rim = Math.max(...rows.filter(row => row[2] === "face").map(row => row[0]), .01);
    for (let band=0; band<rows.length-1; band++) {
        const [r0,y0,stock]=rows[band], [r1,y1]=rows[band+1];
        for (let i=0; i<steps; i++) {
            function vertex(step, next) {
                const [r,y]=rows[band+next];
                const angle=(isWall ? Math.PI : 2*Math.PI)*step/steps;
                const x=Math.cos(angle), z=Math.sin(angle);
                const h=y0-y1, dr=r1-r0;
                let radial=h, vertical=dr;
                if (stock==="face") { radial=.28*r/rim; vertical=-1; }
                if (stock==="reed" && !isWall && !isStreet) { radial=.94; vertical=-.17-.52*next; }
                if(isStreet && stock==="nickel" && y>1.20) { radial=.12+.66*r; vertical=1.-.32*r; }
                const len=Math.hypot(radial,vertical);
                let s=step/steps,t=next;
                if(stock==="face") { s=.5+.47*r*x/rim; t=.5+.47*r*z/rim; }
                if(stock==="reed") {
                    if(!isWall && steps%2===0) {
                        const half=steps/2;
                        s=(i%half+step-i)/half;
                    }
                    t=isWall ? (1.61-y)/3.21 : isStreet ? (1.16-y)/.99 : (-.25-y)/.40;
                    t=Math.min(1,Math.max(0,t));
                }
                if(stock==="bronze") t=.08+.60*t;
                if(stock==="seal") t=.87+.10*t;
                const metal=stock==="bronze" || stock==="nickel" || stock==="seal";
                const uv=[(across[stock]+.018+.964*s)/2, ((metal?1:0)+.018+.964*t)/2];
                return [r*x,y,r*z,radial*x/len,vertical/len,radial*z/len,...uv];
            }
            const quad=[vertex(i,0),vertex(i+1,0),vertex(i+1,1),vertex(i,1)];
            if(r0===0) quad.shift();
            if(r1===0) quad.pop();
            faces.push({stock, vertices:quad});
        }
    }
    return faces;
}

// The Godot theatre and café bake precisely the same profiles into their existing batches.
if (import.meta.main) {
    console.log(JSON.stringify(Object.fromEntries(Object.keys(editions).map(k=>[k,fittingFaces(k)]))));
}
