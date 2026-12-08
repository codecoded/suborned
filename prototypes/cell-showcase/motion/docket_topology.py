"""Add bending loops to the long triangles of the two close-up crowd jackets."""
import numpy as np


def replace_accessor(asset, index, values):
    acc=asset.doc["accessors"][index]
    stride={5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}[acc["componentType"]]
    values=np.ascontiguousarray(values,dtype=stride)
    raw=values.tobytes()
    asset.bin.extend(b"\0"*(-len(asset.bin)%4))
    view={"buffer":0,"byteOffset":len(asset.bin),"byteLength":len(raw)}
    asset.bin.extend(raw)
    acc.update(bufferView=len(asset.doc["bufferViews"]), count=len(values))
    acc.pop("byteOffset",None)
    asset.doc["bufferViews"].append(view)
    if "min" in acc:
        acc.update(min=values.min(0).reshape(-1).tolist(),max=values.max(0).reshape(-1).tolist())


def sleeve_loops(asset, prim, skin):
    attr=prim["attributes"]
    xyz=asset.array(attr["POSITION"])
    faces=asset.array(prim["indices"]).reshape(-1,3).tolist()
    n0=len(xyz)
    palette=np.zeros((n0,len(skin["joints"])))
    np.add.at(palette,(np.arange(n0)[:,None],asset.array(attr["JOINTS_0"])),asset.array(attr["WEIGHTS_0"]))
    rows=list(np.column_stack((xyz,asset.array(attr["NORMAL"]),asset.array(attr["TEXCOORD_0"]),palette)))
    polygons=faces
    for level in (.963,1.027,1.087,1.143,1.20,1.26,1.317):
        cut={}
        result=[]
        for polygon in polygons:
            above=[rows[j][1]>level for j in polygon]
            if all(above) or not any(above):
                result.append(polygon)
                continue
            halves=[[],[]]
            for n,i in enumerate(polygon):
                j=polygon[n-1]
                if above[n] != above[n-1]:
                    edge=tuple(sorted((j,i)))
                    if edge not in cut:
                        a,b=rows[j],rows[i]
                        point=a+(b-a)*((level-a[1])/(b[1]-a[1]))
                        cut[edge]=len(rows)
                        rows.append(point)
                    for half in halves: half.append(cut[edge])
                halves[int(above[n])].append(i)
            result.extend(halves)
        polygons=result
    rows=np.asarray(rows)
    v=rows[:,:3]
    # The two source meshes join the underside of the coat to the inside sleeve
    # close to elbow height. Raise only the underarm gusset into the armhole.
    x,y,z=v.T.copy()
    gusset=np.exp(-((abs(x)-.195)/.069)**4-((y-1.156)/.146)**2-((z+.012)/.116)**4)
    v[:,1]+=.119*gusset
    faces=np.array([[poly[0],poly[n],poly[n+1]] for poly in polygons for n in range(1,len(poly)-1)])
    # Carry the existing smooth normals through the deformation's local Jacobian.
    dy=.119*gusset
    gradient=np.column_stack((-4.*(abs(x)-.195)**3*np.sign(x)/.069**4,-2.*(y-1.156)/.146**2,-4.*(z+.012)**3/.116**4))*dy[:,None]
    normals=rows[:,3:6].copy()
    ny=normals[:,1]/(1.+gradient[:,1])
    normals-=ny[:,None]*gradient
    normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1.e-9)
    slots=np.argsort(-rows[:,8:],axis=1,kind="stable")[:,:4]
    weights=np.take_along_axis(rows[:,8:],slots,axis=1)
    for key,values in (("POSITION",v),("NORMAL",normals),("TEXCOORD_0",rows[:,6:8]),("JOINTS_0",slots),("WEIGHTS_0",weights/weights.sum(1,keepdims=True))):
        replace_accessor(asset,attr[key],values)
    replace_accessor(asset,prim["indices"],faces.reshape(-1,1))
