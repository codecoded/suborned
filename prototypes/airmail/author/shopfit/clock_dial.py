"""Opaline chapter ring, applied index batons and the two-tone station dial."""
import math
import numpy as np
from PIL import Image, ImageDraw

def dial_face(w,h,font):
    scale=3
    W,H=w*scale,h*scale
    y,x=np.mgrid[:H,:W]
    u=(x+.5)/W-.5; v=(y+.5)/H-.5
    r=np.hypot(u,v)
    field=np.clip(1-(r/.51)**2,0,1)
    ripple=np.cos(r*W*1.6)*.75
    rgb=np.array([217.,194.,143.])+field[:,:,None]*np.array([30.,39.,48.])
    rgb+=ripple[:,:,None]
    image=Image.fromarray(np.uint8(np.clip(rgb,0,255)));d=ImageDraw.Draw(image)
    mid=(W/2,H/2)
    def dot(radius,angle):
        return (mid[0]+math.sin(angle)*radius*W,mid[1]-math.cos(angle)*radius*H)
    def circle(radius,colour,weight):
        d.ellipse(((.5-radius)*W,(.5-radius)*H,(.5+radius)*W,(.5+radius)*H),outline=colour,width=max(1,round(W*weight)))
    def line(a,b,colour,width):
        d.line((a,b),fill=colour,width=max(1,round(W*width)))
    circle(.492,(57,45,30),.017)
    circle(.475,(174,132,73),.008)
    circle(.461,(250,230,180),.005)
    circle(.437,(101,83,56),.0025)
    circle(.340,(177,151,105),.002)
    for i in range(60):
        a=i*math.tau/60
        if i%5:
            line(dot(.432,a),dot(.413,a),(70,66,54),.0048)
            continue
        p=dot(.356,a); q=dot(.425,a)
        shift=(math.cos(a)*W*.009,math.sin(a)*H*.009)
        left=(p[0]-shift[0],p[1]-shift[1]);right=(p[0]+shift[0],p[1]+shift[1])
        top_left=(q[0]-shift[0],q[1]-shift[1]);top_right=(q[0]+shift[0],q[1]+shift[1])
        corners=[left,top_left,top_right,right]
        d.polygon([(xx+W*.005,yy+H*.008) for xx,yy in corners],fill=(143,118,81))
        d.polygon(corners,fill=(58,48,36))
        line(left,top_left,(242,210,144),.005)
    for digits,dx,dy in [('12',0,-.285),('3',.289,0),('6',0,.285),('9',-.289,0)]:
        d.text((W*(.5+dx),H*(.5+dy)),digits,font=font(H*.116,True),fill=(51,43,37),anchor='mm')
    d.text((W*.50,H*.392),"MERIDIAN",font=font(H*.049,True),fill=(74,55,41),anchor="mm")
    d.text((W*.50,H*.627),"HARBOUR TIME",font=font(H*.028),fill=(96,77,51),anchor="mm")
    return image.resize((w,h),Image.Resampling.LANCZOS)
