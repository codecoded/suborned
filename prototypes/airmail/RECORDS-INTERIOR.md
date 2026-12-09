# Inside Civic Records

The Godot Handover build opens three occupied levels at 18 Records Square. The playable rooms fit inside the lower 17 × 21 m of the existing 118 m landmark. The city skywalk sets the upper landing height. All levels below are metres above the square pavement. The drawings supplied the scale for the playable rooms and openings. [Concept board on the Studio](../../paid/426-district-office-interior/civic-records-interior.html) · [Harbour dimensions](game/records/harbour_plan.json)

## From the square to the reading room

Six shallow steps rise 0.75 m to the terrace. From the current interaction point there is another 3.76 m of covered porch before the brass door leaves. Reception starts at those leaves. In Godot coordinates the interaction point is at z = −2.75 and the door leaves are centred at z = −6.51. The first concept placed the doors at the interaction point. [Existing doorway](../camera-court/massing/records-flagship.js) · [Godot room bounds](game/records/office_rooms.gd)

Behind the doors, the entry narrows to a 2.64 m clear passage. A recessed oxblood bench sits on the left. On the right the enquiry counter faces the visitor through reeded glass. A hinged wicket 3.20 m inside controls entry to the 6.80 × 5.00 m reading room. The walnut reading table leaves the west aisle clear. Opal lamps light the optical reader and pneumatic docket return. [Ground plan](../../paid/426-district-office-interior/design/records-ground-floor.svg)

A fluted stone portal frames the enquiries clerk and the dark walnut cases beyond. The optical reader has two film reels and a hooded screen. The public file drawers have department slips under brass pulls. An enamel of the Harbour hangs over the docket return. The reverse view through the brass entrance shows the square. These two links open the playable hall at eye level. [Enquiries hall](https://harbour-gardens.suborned-controls.pages.dev/?look=records-enquiries-hall) · [Looking toward the square](https://harbour-gardens.suborned-controls.pages.dev/?look=records-toward-square)

## Where the stairs go

| Level | Height | Use |
| --- | ---: | --- |
| Reading room | +0.75 m | Arthur controls public admission. The stair opens off the west aisle beyond the wicket. |
| Index gallery | +5.09 m | A clerk retrieves paper index cards above the reading room. A short balcony overlooks the reader and the wicket. |
| Staff passage | +9.43 m | The passage turns behind the west wing and opens onto the existing city skywalk. |

Four return flights fit into a 3.80 × 7.48 m bay. Each flight has thirteen 167 mm risers and twelve 290 mm goings. Each is 1.60 m clear, with 1.80 m turn landings. Two flights rise 4.34 m between occupied floors. The stair leaves the central arched window clear. Broad limestone treads, an ink-blue enamel balustrade and a bronze handrail carry the finishes up from the reading room. The stair painting sets the finish and light. The section sets the geometry. [Stair section](../../paid/426-district-office-interior/design/records-stair-section.svg)

The bay occupies x = −7.80 to −4.00 and z = −19.70 to −12.22. At the top, the passage meets the west wall at x = −8.50, z = −23.10. The skywalk ends at x = −9.00. A 1.40 m opening in the west wall faces an opening in the skywalk rail. A level sill bridges the 0.50 m gap. Three traces through the packed city clear the doorway and meet the adjacent deck at +9.43 m. [Upper floor plan](../../paid/426-district-office-interior/design/records-gallery-plan.svg)

## What the cell can see

Arthur controls the appointment wicket. An admitted operative can climb to the gallery and read the ledger at the index counter. It puts Popovic in the journal with the index as its source. The other agents can keep watching the street. Arthur’s introduction grants entry from the skywalk. An operative already inside can leave by either door. [Admission rules](game/records/office_access.gd) · [Ledger interaction](game/records/records_pick.gd)

The level follows the selected operative through reception, the west stair and the staff door. Each solid wall and landing has its own visibility bounds. Movement uses the same three-dimensional thresholds as the model. The regression check drives admission, stair orders, restoring a save halfway through a flight, reading the register, descent, skywalk access and switching back to a member of the cell on the street. [Walkable floor plan](game/records/records_plan.gd) · [Playable route check](game/records/records_interior_test.gd)

## Interior materials

The public rooms use grey-green eggshell paint above the walnut dado, with a warm chalk finish on the ceiling. Framed wallpaper beside the archive and in the index repeats a copper sunrise over the civic fan. The staff passage has a washable olive lower wall. Honed limestone and satin terrazzo meet at the risers. Ink-blue enamel and champagne brass outline the wicket, and the seating is upholstered in oxblood leather. Within the archive these surfaces pick up a room-specific baked light and reflection map. [Interior material kit](INTERIOR-KIT.md)
