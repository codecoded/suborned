import { destinations, lineOf, interchange } from "./city-rail.js";
export function trainControls(cell, setFloor, notice) {
    const node = (id) => document.getElementById(id),
        rail = node("rail-actions"),
        button = node("ride-train"),
        select = node("rail-stop"),
        change = node("change-line"),
        quick = node("wait-train");
    let previous = null,
        stops = [],
        hastening = false;
    const agent = () => cell.agents[Math.max(0, cell.selected)];
    function update() {
        const here = cell.trainOffer(),
            waiting = agent().trainTrip?.phase === "waiting";
        if (!waiting) hastening = false;
        quick.hidden = !waiting || hastening;
        if (here === previous) return;
        previous = here;
        rail.hidden = !here;
        if (!here) return;
        stops = destinations(here);
        select.replaceChildren(...stops.map((s, i) => new Option(s.name, i)));
        select.hidden = stops.length === 1;
        button.textContent = stops.length === 1 ? "Ride to " + stops[0].name : "Board " + lineOf(here).name;
        const other = interchange(here);
        change.hidden = !other;
        if (other) change.textContent = "Change to " + lineOf(other).name;
    }
    button.onclick = () => {
        const to = stops[Number(select.value)];
        if (to && cell.bookTrain(to)) {
            setFloor(to.at.level);
            notice("Waiting for " + lineOf(to).name + " to " + to.name);
        }
    };
    change.onclick = () => {
        const other = cell.transfer();
        if (other) {
            setFloor(other.at.level);
            notice("Changing to " + lineOf(other).name + " at " + other.name);
        }
    };
    quick.onclick = () => {
        hastening = true;
        quick.hidden = true;
    };
    return { update, fastWaiting: () => hastening && agent().trainTrip?.phase === "waiting" };
}
