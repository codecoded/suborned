// The shell paints before the engine script loads. Only the engine and the first
// rendered Harbour frame can complete the two halves of the handoff.
const harbourArrival = (() => {
    const shell = document.getElementById('status');
    const bar = document.getElementById('status-progress');
    const fill = document.getElementById('progress-fill');
    const percent = document.getElementById('percent');
    const place = document.getElementById('place');
    const canvas = document.getElementById('canvas');
    let highest = 0, started = false, drawn = false, lighting = false, finished = false;
    function paint(value) {
        highest = Math.max(highest, Math.min(100, value));
        fill.style.width = highest + '%';
        percent.textContent = highest + '%';
        bar.setAttribute('aria-valuenow', String(highest));
    }
    function stage(label) {
        place.textContent = label;
        percent.textContent = '';
        bar.removeAttribute('aria-valuenow');
        bar.setAttribute('aria-label', label);
    }
    function progress(current, total) {
        if (finished || lighting || !(total > 0 && current > 0)) return;
        paint(Math.floor(100 * current / total));
        if (highest === 100) stage('Opening district');
    }
    function handoff() {
        if (finished || !started || !drawn) return;
        finished = true;
        shell.dataset.state = 'ready';
        place.textContent = 'Harbour District';
        document.getElementById('verb').textContent = 'Ready';
        bar.setAttribute('aria-label','Harbour District ready');
        paint(100);
        const motion = !matchMedia('(prefers-reduced-motion: reduce)').matches && !document.hidden;
        const release = () => {
            shell.remove();
            canvas.inert = false;
            canvas.removeAttribute('aria-busy');
            canvas.focus({preventScroll:true});
        };
        if (!motion) { release(); return; }
        setTimeout(() => {
            shell.classList.add('leaving');
            setTimeout(release, 400);
        }, 150);
    }
    window.addEventListener('harbour-graphics-start', () => {
        if (finished) return;
        lighting = true;
        stage('City lighting');
        fill.style.width = '0%';
    }, {once:true});
    window.addEventListener('harbour-graphics-progress', event => {
        if (finished || !lighting) return;
        const value = Math.min(100, Math.max(0, event.detail));
        fill.style.width = value + '%';
        percent.textContent = value + '%';
        bar.setAttribute('aria-valuenow', String(value));
        if (value === 100) stage('Opening street');
    });
    window.addEventListener('harbour-graphics-ready', () => {
        drawn = true;
        handoff();
    }, {once:true});
    window.addEventListener('harbour-load-failed', () => fail('The Harbour district could not be opened. Try loading it again.'), {once:true});
    function engineReady() {
        if (finished) return;
        started = true;
        if (!drawn && !lighting) stage('Opening district');
        handoff();
    }
    function fail(error) {
        if (finished) return;
        finished = true;
        shell.dataset.state = 'error';
        document.getElementById('readout').hidden = true;
        bar.hidden = true;
        const message = error && error.message ? error.message : String(error || 'The Harbour could not open.');
        document.getElementById('problem').textContent = message;
        document.getElementById('status-notice').hidden = false;
        document.getElementById('retry').focus({preventScroll:true});
        console.error(message);
    }
    document.getElementById('retry').addEventListener('click', () => location.reload());
    return {progress, engineReady, fail};
})();
