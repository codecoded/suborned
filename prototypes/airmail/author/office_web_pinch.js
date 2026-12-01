// Godot Web receives ordinary wheel travel. Safari supplies a cumulative pinch
// scale and Chromium supplies Ctrl+wheel, sometimes alongside Safari's events.
document.addEventListener("DOMContentLoaded", () => {
    const canvas = document.getElementById("canvas");
    let previousScale = null;
    function pinch(event, logScale) {
        if (!Number.isFinite(logScale) || logScale === 0) return;
        // 600 CSS pixels feed 18 Godot scroll units, matching the native .5 pinch gain.
        canvas.dispatchEvent(new WheelEvent("wheel", {
            deltaY: -600 * logScale, deltaMode: WheelEvent.DOM_DELTA_PIXEL,
            clientX: event.clientX, clientY: event.clientY, bubbles: true, cancelable: true,
        }));
    }
    const capture = { capture: true, passive: false };
    canvas.addEventListener("wheel", event => {
        if (!event.ctrlKey) return;
        event.preventDefault();
        event.stopImmediatePropagation();
        if (previousScale !== null) return;
        const unit = event.deltaMode === WheelEvent.DOM_DELTA_LINE ? 16
            : event.deltaMode === WheelEvent.DOM_DELTA_PAGE ? canvas.clientHeight : 1;
        pinch(event, -event.deltaY * unit / 100);
    }, capture);
    canvas.addEventListener("gesturestart", event => {
        event.preventDefault();
        previousScale = event.scale > 0 ? event.scale : 1;
    }, capture);
    canvas.addEventListener("gesturechange", event => {
        event.preventDefault();
        if (previousScale !== null && event.scale > 0 && Number.isFinite(event.scale)) {
            pinch(event, Math.log(event.scale / previousScale));
            previousScale = event.scale;
        }
    }, capture);
    canvas.addEventListener("gestureend", event => {
        event.preventDefault();
        previousScale = null;
    }, capture);
    window.addEventListener("blur", () => { previousScale = null; });
});
