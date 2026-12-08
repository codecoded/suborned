# Inside Civic Records

Interior concept for 18 Records Square. The playable rooms fit inside the lower 17 × 21 m of the existing 118 m landmark. The city skywalk sets the upper landing height. All levels below are metres above the square pavement. The drawings describe proposed rooms and openings. [Concept board on the Studio](../../paid/426-district-office-interior/civic-records-interior.html) · [Harbour dimensions](game/records/harbour_plan.json)

## From the square to the reading room

Six shallow steps rise 0.75 m to the terrace. From the current interaction point there is another 3.76 m of covered porch before the brass door leaves. Place the front of reception at those leaves. In Godot coordinates the interaction point is at z = −2.75 and the door leaves are centred at z = −6.51. The first concept placed the doors at the interaction point. [Existing doorway](../camera-court/massing/records-flagship.js) · [Godot room bounds](game/records/office_rooms.gd)

Behind the doors, the entry narrows to a 2.64 m clear passage. A recessed oxblood bench sits on the left. On the right the enquiry counter faces the visitor through reeded glass. A hinged wicket 3.20 m inside controls entry to the 6.80 × 5.00 m reading room. Keep the walnut reading table off the west aisle. Give the optical reader and pneumatic docket return an opal lamp so the person working there is visible from the door. [Ground plan](../../paid/426-district-office-interior/design/records-ground-floor.svg)

## Where the stairs go

| Level | Height | Use |
| --- | ---: | --- |
| Reading room | +0.75 m | Arthur controls public admission. The stair opens off the west aisle beyond the wicket. |
| Index gallery | +5.09 m | A clerk retrieves paper index cards above the reading room. A short balcony overlooks the reader and the wicket. |
| Staff passage | +9.43 m | A passage turns behind the west wing to a proposed staff-controlled door onto the existing city skywalk. |

Four return flights fit into a 3.80 × 7.48 m bay. Each flight has thirteen 167 mm risers and twelve 290 mm goings. Each is 1.60 m clear, with 1.80 m turn landings. Two flights rise 4.34 m between occupied floors. The stair leaves the central arched window clear. Broad limestone treads, an ink-blue enamel balustrade and a bronze handrail carry the finishes up from the reading room. The stair painting sets the finish and light. Use the section to set the geometry. [Stair section](../../paid/426-district-office-interior/design/records-stair-section.svg)

The bay occupies x = −7.80 to −4.00 and z = −19.70 to −12.22. At the top, the passage meets the west wall at x = −8.50, z = −23.10. The skywalk ends at x = −9.00. A headless triangle check against the packed city found the wall and the adjacent deck across the proposed 1.40 m doorway. The connection needs a new door, a level sill across the 0.50 m gap and an opening in the skywalk rail. [Upper floor plan](../../paid/426-district-office-interior/design/records-gallery-plan.svg)

## What the cell can see

The Scout on the landing can see Arthur leave his post when Inez calls. The Fixer by the wicket can see the path to Popovic open. From the proposed index balcony a third agent could watch the same reading table. Staff control of the upper door preserves a reason to learn who works there. [Handover admission rules](game/records/office_access.gd)

The current build swaps the outer shell and room visuals when the selected agent enters. A first playable blockout would hollow these bays, move the walkable bounds and mission anchors behind the physical doors, and line up windows, floor heights and sightlines on both sides. Test by leaving one agent outside while another climbs to the gallery, switching between them, and ordering the walk back out. [Shell visibility](game/records/office_rooms.gd) · [Mission anchors](game/records/office_layout.gd)
