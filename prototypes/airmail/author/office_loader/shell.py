"""Keep the export's input hooks and engine settings inside the Harbour loading page."""
import html as markup
import re
import shutil
from pathlib import Path

HERE = Path(__file__).resolve().parent
STOCK = HERE.parents[1]/"game/arrival"
ART = ("harbour-wide.webp","cell-portrait.webp","wordmark.png","jost.ttf","OFL-Jost.txt")


def render(raw, revision):
    head, divider, body = raw.partition("</head>")
    config = re.search(r'const GODOT_CONFIG\s*=\s*\{[^\n]+\};\s*const GODOT_THREADS_ENABLED\s*=\s*(?:true|false);', body)
    engine = re.search(r'<script src="([^"]+\.js)"></script>', body)
    if not divider or not config or not engine or raw.count("const engine = new Engine(GODOT_CONFIG);") != 1:
        raise ValueError("The Godot web engine bootstrap changed")
    head = head.replace("<title>The Suborned - The Handover</title>","<title>The Handover · The Suborned</title>")
    # Let devices reserve their safe areas. Pinch/wheel gestures still reach the game canvas.
    head = re.sub(r'(<meta name="viewport" content="[^"]*)(")',r'\1, viewport-fit=cover\2',head,count=1)
    css = (HERE/"screen.css").read_text()
    preloads = ('<link rel="preload" as="image" type="image/webp" media="(max-aspect-ratio:1/1)" href="arrival/cell-portrait.webp">\n'
                '<link rel="preload" as="image" type="image/webp" media="not all and (max-aspect-ratio:1/1)" href="arrival/harbour-wide.webp">')
    head, replaced = re.subn(r'<style>.*?</style>', lambda _: preloads+'\n<style>\n'+css+'</style>',head,count=1,flags=re.S)
    if replaced != 1:
        raise ValueError("The Godot web page has no style block")
    stamp = re.search(r'<meta name="suborned-build" content="([\w.-]+)">', head)
    screen = (HERE/"screen.html").read_text().replace("BUILD_ID",markup.escape(stamp[1] if stamp else revision))
    signals = (HERE/"signal.js").read_text()
    # Preserve the engine's feature checks and PWA compatibility when an export
    # includes one. The standard Harbour release uses a single-thread template.
    start = '''
const viewParams = new URLSearchParams(location.search);
const outlook = viewParams.get('look');
GODOT_CONFIG.args.push('--', viewParams.get('benchmark') === 'quay' ? '--quay-benchmark' : '--prepare-graphics');
if (viewParams.get('drone') === '1') GODOT_CONFIG.args.push('--pilot-drone');
if (viewParams.get('encounter') === 'velvet') GODOT_CONFIG.args.push('--quay-encounter');
if (viewParams.get('encounter') === 'street') GODOT_CONFIG.args.push('--quay-firefight');
if (outlook && /^[a-z]+(?:-[a-z]+)*$/.test(outlook)) GODOT_CONFIG.args.push('--outlook=' + outlook);
// Godot fires this request without awaiting it. Embedded or unfocused tabs can
// decline mouse capture. The pilot can still drag to look in those views.
const gameCanvas = document.getElementById('canvas');
if (gameCanvas.requestPointerLock) {
    const requestLock = gameCanvas.requestPointerLock.bind(gameCanvas);
    gameCanvas.requestPointerLock = async (...options) => {
        try { await requestLock(...options); }
        catch (error) { if (!(error instanceof DOMException)) throw error; }
    };
}
async function enter() {
    if (typeof Engine === 'undefined') throw new Error('The game engine could not open. Check your connection and try again.');
    const engine = new Engine(GODOT_CONFIG);
    const missing = Engine.getMissingFeatures({threads:GODOT_THREADS_ENABLED});
    if (missing.length && GODOT_CONFIG.serviceWorker && GODOT_CONFIG.ensureCrossOriginIsolationHeaders && 'serviceWorker' in navigator) {
        const registration = await Promise.race([navigator.serviceWorker.getRegistration(),new Promise(resolve=>setTimeout(resolve,2000))]);
        if (!registration) {
            await engine.installServiceWorker();
            location.reload();
            return;
        }
    }
    if (missing.length) throw new Error('This browser needs ' + missing.join(', ') + ' to open the Harbour.');
    if (typeof DecompressionStream === 'undefined') throw new Error('This browser cannot unpack the Harbour. Open the game in a browser with gzip stream support.');
    await engine.startGame({onProgress:harbourArrival.progress});
    harbourArrival.engineReady();
}
enter().catch(harbourArrival.fail);
'''
    src = markup.escape(engine[1],quote=True)
    return (head + '</head>\n<body>\n<canvas id="canvas" tabindex="-1" inert aria-busy="true" aria-label="The Handover"></canvas>\n'
            +screen+'\n<script>\n'+signals+'</script>\n<script src="'+src+'" onerror="harbourArrival.fail(\'The game engine could not download. Check your connection and try again.\')"></script>\n<script>\n'
            +config[0]+'\n'+start+'</script>\n</body>\n</html>\n')


def publish_art(directory, poster=None):
    target=directory/"arrival"
    target.mkdir(exist_ok=True)
    for name in ART:
        shutil.copy2(STOCK/name,target/name)
    if poster:
        from .art import make_art
        make_art(poster,target)
        # Older tours and download pages may still link their named still.
        shutil.copyfile(poster,directory/"civic-records.jpg")
