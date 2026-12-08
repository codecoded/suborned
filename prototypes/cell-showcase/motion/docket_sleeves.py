"""Keep the crowd meshes' jacket panels attached to the body during close-up reaches."""
import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components
from scipy.sparse.linalg import spsolve


def ramp(a, b, value):
    t = np.clip((value-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def coat_weights(points, faces):
    # UV islands split the same seam into several vertices. Fit to the welded
    # surface so the two sides of a texture seam always deform together.
    v, original = np.unique(points.round(5), axis=0, return_inverse=True)
    f = original[faces]
    edges = np.unique(np.sort(np.concatenate([f[:,[0,1]], f[:,[1,2]], f[:,[2,0]]]), axis=1), axis=0)
    a,b=edges[edges[:,0]!=edges[:,1]].T
    distance=np.linalg.norm(v[a]-v[b], axis=1)
    graph=coo_matrix((1./distance,(a,b)),shape=(len(v),len(v))).tocsr()
    graph=graph+graph.T
    x,y,_=v.T
    # Below the armpit the hands and trunk are separate connected components.
    # This is the distinction the original nearest-bone transfer lost at the waist.
    for height in np.arange(1.30,1.08,-.005):
        low=y<height
        count,labels=connected_components(graph[low][:,low],directed=False)
        if count==3 and min(np.bincount(labels))>=20: break
    assert count==3, "Expected two sleeves and one jacket below the armholes"
    targets=np.zeros(len(v))
    for component in range(count):
        rows=np.flatnonzero(low)[labels==component]
        targets[rows]=float(abs(x[rows].mean())>.25)
    outer=(abs(x)>.26-.35*(y-1.13))&(~low)&(y<1.43)
    targets[outer]=1.
    fixed=low|outer|(abs(x)<.135)|(y>1.43)
    # Interpolate weights across the sewn shoulder along the fabric, not across
    # the empty air between the sleeve and the jacket.
    laplace=diags(np.asarray(graph.sum(1)).ravel())-graph
    targets[~fixed]=spsolve(laplace[~fixed][:,~fixed], -(laplace[~fixed][:,fixed]@targets[fixed]))
    return np.clip(targets[original],0.,1.)


def fit_sleeves(asset, attributes, faces, skin):
    pos=asset.array(attributes["POSITION"])
    y=pos[:,1]
    arm=coat_weights(pos,faces)
    bones=[asset.nodes[j]["name"] for j in skin["joints"]]
    slots=asset.array_view(attributes["JOINTS_0"])
    weights=asset.array_view(attributes["WEIGHTS_0"])
    prior=np.zeros((len(pos),len(bones)))
    np.add.at(prior,(np.arange(len(pos))[:,None],slots),weights)
    sleeve_ids=[i for i,n in enumerate(bones) if n.endswith(("ForeArm","Arm","Hand"))]
    sleeve=np.zeros_like(prior)
    sleeve[:,sleeve_ids]=prior[:,sleeve_ids]
    body=prior-sleeve
    # Stray arm-only weights on the jacket need the spine or belt beneath them.
    spine=[bones.index(n) for n in ("Hips","Spine","Spine1","Spine2")]
    for i in np.flatnonzero(body.sum(1)<.001):
        body[i,spine]=np.maximum(0.,1.-abs(y[i]-np.array([.951,1.094,1.237,1.380]))/.143)
    for side,sign in (("Right",-1),("Left",1)):
        same_side=sign*pos[:,0]>0
        sleeve[same_side]=0.
        glove=1.-ramp(.893,.962,y[same_side])
        lower=1.-ramp(1.076,1.207,y[same_side])
        sleeve[same_side,bones.index(side+"Hand")]=glove
        sleeve[same_side,bones.index(side+"ForeArm")]=(1.-glove)*lower
        sleeve[same_side,bones.index(side+"Arm")]=(1.-glove)*(1.-lower)
    body/=np.maximum(body.sum(1,keepdims=True),1e-10)
    sleeve/=np.maximum(sleeve.sum(1,keepdims=True),1e-10)
    result=sleeve*arm[:,None]+body*(1.-arm[:,None])
    # Preserve the face, clavicles, collar and legs; the changes are specific to
    # the portion of this coat that can be pulled into a moving hand.
    fit=ramp(.70,.78,y)*(1.-ramp(1.35,1.43,y))
    result=prior+(result-prior)*fit[:,None]
    selected=np.argsort(-result,axis=1,kind="stable")[:,:4]
    top=np.take_along_axis(result,selected,axis=1)
    slots[:]=selected
    weights[:]=top/top.sum(1,keepdims=True)


def centre_arm_joints(asset, skin, pos, faces, pads):
    """Place joint pivots in this coat's shoulder, elbow and cuff instead of its donor's."""
    inverse=asset.array_view(skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
    rest=np.linalg.inv(inverse)
    corrected=rest.copy()
    slots={node:s for s,node in enumerate(skin["joints"])}
    edges=np.unique(np.sort(np.concatenate([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]]),axis=1),axis=0)
    for side,sgn in (("Right",-1.),("Left",1.)):
        for name,minimum,inset in (("Arm",.165,.021),("ForeArm",.235,0.),("Hand",.295,0.)):
            joint=slots[asset.names[side+name]]
            centre=corrected[joint,:3,3]
            a,b=pos[edges[:,0]],pos[edges[:,1]]
            cut=(a[:,1]>centre[1])!=(b[:,1]>centre[1])
            a,b=a[cut],b[cut]
            section=a+(b-a)*((centre[1]-a[:,1])/(b[:,1]-a[:,1]))[:,None]
            sleeve=section[sgn*section[:,0]>minimum]
            lo,hi=np.quantile(sleeve,[.08,.92],axis=0)
            centre[0]=(lo[0]+hi[0])*.5-sgn*inset
            centre[2]=(lo[2]+hi[2])*.5
    new_inverse=np.linalg.inv(corrected)
    for side in ("Left","Right"):
        joint=slots[asset.names[side+"Hand"]]
        origin=new_inverse[joint,:3,3]-inverse[joint,:3,3]
        for name,points in pads[side].items():
            pads[side][name]=np.round(np.asarray(points)+origin,6).tolist()
    inverse[:]=new_inverse
    for j,node in enumerate(skin["joints"]):
        shift=corrected[j,:3,3]-rest[j,:3,3]
        parent=asset.parent.get(node)
        if parent not in slots: continue
        p=slots[parent]
        shift-=corrected[p,:3,3]-rest[p,:3,3]
        if np.linalg.norm(shift)<1e-7: continue
        local=np.linalg.solve(rest[p,:3,:3],shift)
        asset.nodes[node]["translation"]=(np.array(asset.nodes[node]["translation"])+local).tolist()
        for clip in asset.doc["animations"]:
            for channel in clip["channels"]:
                if channel["target"]!={"node":node,"path":"translation"}: continue
                sampler=clip["samplers"][channel["sampler"]]
                sampler["output"]=asset.put(asset.array(sampler["output"])+local,"VEC3")
