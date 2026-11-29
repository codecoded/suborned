import * as T from "three";
export function bindControls({ elements, keys, view, pan, orbit, zoom, click, select, togglePlan, toggleFollow }) {
    const contacts = new Map();
    let drag = null,
        pinch = null;
    function events(el) {
        el.oncontextmenu = (e) => e.preventDefault();
        el.onpointerdown = (e) => {
            el.setPointerCapture(e.pointerId);
            contacts.set(e.pointerId, { x: e.clientX, y: e.clientY });
            if (contacts.size === 2) {
                const [a, b] = [...contacts.values()];
                pinch = {
                    angle: Math.atan2(b.y - a.y, b.x - a.x),
                    len: Math.hypot(a.x - b.x, a.y - b.y),
                    cx: (a.x + b.x) / 2,
                    cy: (a.y + b.y) / 2,
                };
                drag = null;
                return;
            }
            drag = {
                id: e.pointerId,
                x: e.clientX,
                y: e.clientY,
                sx: e.clientX,
                sy: e.clientY,
                turn: e.button !== 0 || e.ctrlKey || e.altKey,
                moved: false,
            };
        };
        el.onpointermove = (e) => {
            if (!contacts.has(e.pointerId)) return;
            contacts.set(e.pointerId, { x: e.clientX, y: e.clientY });
            if (pinch && contacts.size === 2) {
                const [a, b] = [...contacts.values()],
                    len = Math.max(1, Math.hypot(a.x - b.x, a.y - b.y)),
                    cx = (a.x + b.x) / 2,
                    cy = (a.y + b.y) / 2;
                zoom(pinch.len / len, cx, cy);
                pan(cx - pinch.cx, cy - pinch.cy, cx, cy);
                const angle = Math.atan2(b.y - a.y, b.x - a.x);
                if (!view.map && pinch.angle !== undefined)
                    orbit(
                        (Math.atan2(Math.sin(pinch.angle - angle), Math.cos(pinch.angle - angle)) * 180) / Math.PI,
                        0,
                    );
                pinch = { len, cx, cy, angle };
                return;
            }
            if (!drag || drag.id !== e.pointerId) return;
            if (Math.hypot(e.clientX - drag.sx, e.clientY - drag.sy) > 4) drag.moved = true;
            if (drag.moved) {
                const dx = e.clientX - drag.x,
                    dy = e.clientY - drag.y;
                if (drag.turn && !view.map) orbit(-dx * 0.37, dy * 0.23);
                else pan(dx, dy, e.clientX, e.clientY);
                drag.x = e.clientX;
                drag.y = e.clientY;
            }
        };
        el.onpointerup = (e) => {
            if (drag && drag.id === e.pointerId && !drag.moved && !drag.turn) click(e.clientX, e.clientY);
            contacts.delete(e.pointerId);
            if (contacts.size < 2) pinch = null;
            drag = null;
        };
        el.onpointercancel = (e) => {
            contacts.delete(e.pointerId);
            drag = null;
            pinch = null;
        };
        el.addEventListener(
            "wheel",
            (e) => {
                e.preventDefault();
                if (!e.ctrlKey && (e.shiftKey || Math.abs(e.deltaX) > Math.max(3, Math.abs(e.deltaY) * 0.48))) {
                    const unit = e.deltaMode === 1 ? 16 : 1;
                    pan(-(e.deltaX || e.deltaY) * unit, e.shiftKey ? 0 : -e.deltaY * unit, e.clientX, e.clientY);
                    return;
                }
                zoom(
                    Math.exp(T.MathUtils.clamp(e.deltaY * (e.deltaMode === 1 ? 0.019 : 0.0014), -0.48, 0.48)),
                    e.clientX,
                    e.clientY,
                );
            },
            { passive: false },
        );
    }
    elements.forEach(events);
    window.addEventListener("keydown", (e) => {
        if (
            e.altKey ||
            e.metaKey ||
            e.ctrlKey ||
            (e.target.tagName === "SELECT" && ["ArrowDown", "ArrowUp", " "].includes(e.key))
        )
            return;
        const k = e.key.toLowerCase();
        if (
            [
                "a",
                "s",
                "d",
                "w",
                "q",
                "e",
                "m",
                "f",
                "shift",
                "arrowleft",
                "arrowright",
                "arrowup",
                "arrowdown",
                "0",
                "1",
                "2",
                "3",
                "4",
            ].includes(k)
        ) {
            e.preventDefault();
            keys.add(k);
            if (!e.repeat) {
                if (k === "m") togglePlan();
                if (k === "f") toggleFollow();
                if (/^[0-4]$/.test(k)) select(+k - 1);
            }
        }
    });
    window.addEventListener("keyup", (e) => keys.delete(e.key.toLowerCase()));
    window.addEventListener("blur", () => keys.clear());
}
