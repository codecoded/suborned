"""Prepare a short standalone iPhone/Android viewer from a portrait Harbour camera film."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile

# Source chapters in harbour_light_film.gd. Each camera move lasts three seconds.
CHAPTERS = [(7, "Exchange Gallery"), (4, "Zephyr Hall"), (2, "Sunset Lido"),
            (1, "Café arcade"), (3, "Crown Circus"), (8, "Civic Records")]


def run(*args):
    subprocess.run(tuple(map(str, args)), check=True)


def encode(movie, publish):
    probe = subprocess.check_output(["ffprobe", "-v", "error", "-select_streams", "v:0",
                                     "-show_entries", "stream=width,height", "-of", "json", str(movie)])
    size = json.loads(probe)["streams"][0]
    if size["width"] >= size["height"]:
        raise ValueError(f"The movie must be portrait. Godot rendered {size['width']} × {size['height']}.")
    out = publish / "stone" / "phone"
    out.mkdir(parents=True, exist_ok=True)
    names = "".join(f"[s{i}]" for i in range(len(CHAPTERS)))
    graph = [f"[0:v]split={len(CHAPTERS)}{names}"]
    for i, (chapter, _) in enumerate(CHAPTERS):
        graph.append(f"[s{i}]trim=start={chapter*3}:end={chapter*3+3},setpts=PTS-STARTPTS[v{i}]")
    order = "".join(f"[v{i}]" for i in range(len(CHAPTERS)))
    graph.append(f"{order}concat=n={len(CHAPTERS)}:v=1:a=0,scale=480:600:out_range=tv,format=yuv420p[film]")
    film = out / "harbour.mp4"
    run("ffmpeg", "-v", "error", "-y", "-i", movie, "-f", "lavfi", "-i", "anullsrc=r=48000:cl=mono",
        "-filter_complex", ";".join(graph), "-map", "[film]", "-map", "1:a", "-t", len(CHAPTERS)*3,
        "-c:v", "libx264", "-profile:v", "baseline", "-level", "3.1", "-g", "60", "-keyint_min", "60",
        "-sc_threshold", "0", "-b:v", "640k", "-maxrate", "850k", "-bufsize", "1280k", "-color_range", "tv",
        "-colorspace", "bt709", "-color_trc", "bt709", "-color_primaries", "bt709",
        "-c:a", "aac", "-b:a", "40k", "-movflags", "+faststart", film)
    # Individual HLS segments need a normal whole-file GET even when the host ignores byte ranges.
    run("ffmpeg", "-v", "error", "-y", "-i", film, "-c", "copy", "-f", "hls", "-hls_time", "2",
        "-hls_list_size", "0", "-hls_playlist_type", "vod", "-hls_flags", "independent_segments",
        "-hls_segment_filename", out/"part-%02d.ts", out/"harbour.m3u8")
    with tempfile.TemporaryDirectory() as temp:
        frames = Path(temp)
        run("ffmpeg", "-v", "error", "-y", "-i", film, "-t", "9", "-an", "-vf", "fps=8,scale=360:450",
            frames/"frame-%03d.png")
        run("img2webp", "-loop", "0", "-d", "125", "-lossy", "-q", "53",
            *sorted(frames.glob("frame-*.png")), "-o", out/"arcades.webp")
    run("ffmpeg", "-v", "error", "-y", "-ss", "0.75",
        "-i", film, "-frames:v", "1", "-q:v", "3", out/"poster.jpg")
    cues = [f"00:00:{i*3:02d}.000 --> 00:00:{(i+1)*3:02d}.000\n{name}" for i, (_, name) in enumerate(CHAPTERS)]
    (out/"places.vtt").write_text("WEBVTT\n\n" + "\n\n".join(cues) + "\n")
    player = (Path(__file__).with_name("harbour_watch.html")).read_text()
    (publish/"watch.html").write_text(player.replace("DOWNLOAD_SIZE", f"{film.stat().st_size/1e6:.1f} MB"))
    headers = publish/"_headers"
    previous = headers.read_text() if headers.exists() else ""
    if "/stone/phone/*.m3u8" not in previous:
        headers.write_text(previous.rstrip() + "\n/stone/phone/*.m3u8\n  Content-Type: application/vnd.apple.mpegurl\n"
                           "/stone/phone/*.ts\n  Content-Type: video/mp2t\n")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("movie", type=Path)
    cli.add_argument("publish", type=Path)
    args = cli.parse_args()
    encode(args.movie, args.publish)
