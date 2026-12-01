"""UV rectangles in pixels, viewed from the top left of the ticket-office sheet."""
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[4]
GAME = PROJECT / "prototypes/airmail/game"
SIZE = (1024, 1024)
# Metal content is constant for each manufactured finish. Store it on the mesh
# so the normal/roughness map can stay opaque through filtering and compression.
METAL = {"ivory":.015,"enamel":.10,"claret":.12,"vermilion":.10,"nickel":.86,"brass":.82,"escutcheon":.74,"glass":.29,"seal":.015,
         "opal":.01,"paper":0.,**dict.fromkeys(("name","badge","tickets","routes","quay","reserve"),.12)}
# Leave a gutter between images and copy the edge colour into it for mip filtering.
RECT = {
    **{name:(64*i,0,64*(i+1),96) for i,name in enumerate((
        "ivory","stone","enamel","nickel","brass","soffit","seal","shadow","opal","paper","oxblood","linen"))},
    "labels":(768,0,1024,40),"glass":(768,40,864,96),"claret":(864,40,914,96),
    "vermilion":(914,40,964,96),"fluting":(964,40,1024,96),"name":(0,96,1024,176),
    "tickets":(0,176,256,228),"reserve":(256,176,512,228),"routes":(512,176,768,228),"quay":(768,176,1024,228),
    "walnut":(0,228,512,494),"mast_lens":(512,228,570,484),"quay_stone":(570,228,768,484),"clock":(768,228,1024,484),
    "map":(0,494,384,840),"board":(384,494,608,840),"poster1":(608,494,808,840),"poster2":(808,494,1024,840),
    "ticketslip":(0,840,284,1024),"vent":(284,840,474,904),"escutcheon":(284,904,474,1024),
    "fare":(474,840,768,1024),"dial":(768,840,1024,1024),
}

def uv(name, s, t):
    x,y,r,b = RECT[name]
    # The last texel centre is inside the image; border texels repeat on the outside.
    return ((x+5.5+(r-x-11)*s)/SIZE[0], (y+5.5+(b-y-11)*t)/SIZE[1])
