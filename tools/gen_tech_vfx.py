"""Author AE 2024 optical sprite sheets and StudioKit micro-surface textures."""
from __future__ import annotations

import argparse
from datetime import datetime
from pathlib import Path
import shutil
import subprocess as sp
import sys
import time

import numpy as np
from PIL import Image

REPO_ROOT = Path(__file__).resolve().parent.parent
KIT_ROOT = Path(r"E:\AntigravityDownloads\StudioKit")
STAGE_ROOT = Path(r"E:\AntigravityDownloads\runeline-tech-ui")
sys.path.insert(0, str(KIT_ROOT / "scripts"))
import studio_config as cfg  # noqa: E402
from pack_spritesheet import pack_spritesheet  # noqa: E402

TEX_METAL = KIT_ROOT / "vfx_textures" / "particles" / "GoldSand" / "textures" / "Texturelabs_Metal_247L.jpg"
TEX_PAPER = KIT_ROOT / "vfx_textures" / "overlays" / "Texturelabs" / "Texturelabs_Paper_235L.jpg"

JSX_SOURCE = r"""// Runeline Tech-Illustration VFX & UI Optical Suite (AE 2024 16bpc)
(function () {
    var dir = File($.fileName).parent.fsName + "/";
    var target = new File(dir + "tech_suite.aep");
    var own = false, project;

    function write(name, text) {
        var file = new File(dir + name);
        file.encoding = "UTF-8";
        if (!file.open("w")) throw Error("Cannot write " + name);
        file.write(text);
        file.close();
    }
    function keys(prop, pairs) {
        for (var i = 0; i < pairs.length; i += 2) {
            prop.setValueAtTime(pairs[i] / 30, pairs[i + 1]);
        }
    }
    function polar(r, deg) {
        var t = deg * Math.PI / 180;
        return [r * Math.cos(t), r * Math.sin(t)];
    }
    function layer(comp, label, opPairs, scPairs, rotPairs) {
        var s = comp.layers.addShape();
        s.name = label;
        var tx = s.property("ADBE Transform Group");
        tx.property("ADBE Position").setValue([160, 160]);
        keys(tx.property("ADBE Opacity"), opPairs);
        if (scPairs) keys(tx.property("ADBE Scale"), scPairs);
        if (rotPairs) keys(tx.property("ADBE Rotate Z"), rotPairs);
        return s.property("ADBE Root Vectors Group");
    }
    function group(root, label) {
        var g = root.addProperty("ADBE Vector Group");
        g.name = label;
        return g.property("ADBE Vectors Group");
    }
    function path(g, pts, closed) {
        var p = new Shape(), z = [];
        for (var i = 0; i < pts.length; i++) z.push([0, 0]);
        p.vertices = pts;
        p.inTangents = z;
        p.outTangents = z;
        p.closed = !!closed;
        g.addProperty("ADBE Vector Shape - Group").property("ADBE Vector Shape").setValue(p);
    }
    function stroke(g, col, w) {
        var st = g.addProperty("ADBE Vector Graphic - Stroke");
        st.property("ADBE Vector Stroke Color").setValue(col);
        st.property("ADBE Vector Stroke Width").setValue(w);
        st.property("ADBE Vector Stroke Line Cap").setValue(2);
    }
    function fill(g, col) {
        g.addProperty("ADBE Vector Graphic - Fill").property("ADBE Vector Fill Color").setValue(col);
    }
    function arc(g, r, a, b, steps) {
        var pts = [], n = steps || 48;
        for (var i = 0; i <= n; i++) pts.push(polar(r, a + (b - a) * i / n));
        path(g, pts, false);
    }
    function ring(g, r) {
        arc(g, r, 0, 360, 64);
    }
    function trim(g, startPairs, endPairs) {
        var op = g.addProperty("ADBE Vector Filter - Trim");
        if (endPairs) keys(op.property("ADBE Vector Trim End"), endPairs);
        if (startPairs) keys(op.property("ADBE Vector Trim Start"), startPairs);
    }
    function diamond(cx, cy, rx, ry, deg) {
        var t = (deg || 0) * Math.PI / 180;
        var ct = Math.cos(t), st = Math.sin(t);
        function rot(dx, dy) { return [cx + dx * ct - dy * st, cy + dx * st + dy * ct]; }
        return [rot(rx, 0), rot(0, ry), rot(-rx, 0), rot(0, -ry)];
    }

    var white = [1.0, 1.0, 1.0];
    var iceCyan = [0.42, 0.88, 1.0];
    var klein = [0.06, 0.24, 1.0];
    var deepBlue = [0.03, 0.10, 0.56];

    function buildImpactComp(project) {
        var comp = project.items.addComp("RL_TechLaserImpact", 320, 320, 1, 20 / 30, 30);
        comp.bgColor = [0, 0, 0];
        var g, s, i;

        // 01 Core Aperture Star + Flash
        s = layer(comp, "01 Core Flash", [0, 100, 3, 100, 9, 25, 13, 0],
            [0, [45, 45], 2, [118, 118], 6, [100, 100], 13, [40, 40]], [0, 0, 13, 28]);
        g = group(s, "Optical Corona");
        path(g, diamond(0, 0, 62, 7, 0), true);
        path(g, diamond(0, 0, 7, 62, 0), true);
        path(g, diamond(0, 0, 26, 26, 45), true);
        fill(g, iceCyan);
        g = group(s, "Optical Spine");
        path(g, diamond(0, 0, 44, 3.2, 0), true);
        path(g, diamond(0, 0, 3.2, 44, 0), true);
        fill(g, white);

        // 02 Dual Precision Shock Rings
        s = layer(comp, "02 Shock Ring", [0, 95, 5, 90, 14, 24, 19, 0],
            [0, [28, 28], 4, [78, 78], 12, [102, 102], 19, [116, 116]], null);
        g = group(s, "Primary Ring");
        ring(g, 96);
        stroke(g, iceCyan, 3.4);
        stroke(g, white, 1.4);
        g = group(s, "Outer Halo Ring");
        ring(g, 110);
        stroke(g, klein, 2.2);

        // 03 Telemetry Lock Calipers (Rotating trim arcs)
        s = layer(comp, "03 Tech Calipers", [0, 75, 4, 100, 13, 72, 19, 0],
            [0, [68, 68], 5, [100, 100], 19, [112, 112]], [0, -32, 8, 6, 19, 34]);
        for (i = 0; i < 3; i++) {
            g = group(s, "Arc " + i);
            arc(g, 74, i * 120 + 8, i * 120 + 88, 32);
            stroke(g, i === 1 ? white : iceCyan, 3.0);
            trim(g, [3, 0, 11, 25, 19, 100], [0, 0, 5, 100]);
        }
        g = group(s, "Micro Ticks");
        for (i = 0; i < 8; i++) {
            var a = i * 45;
            path(g, [polar(58, a), polar(66, a)], false);
        }
        stroke(g, white, 2.2);

        // 04 Ionized Shard Dispersion (Smooth dissipating chevrons)
        for (i = 0; i < 8; i++) {
            var ang = i * 45 + (i % 2 === 0 ? 12 : -10);
            var r0 = (i % 2 === 0) ? 28 : 22;
            var r1 = (i % 2 === 0) ? 114 : 94;
            var ss = comp.layers.addShape();
            ss.name = "04 Ion Shard " + i;
            var tx = ss.property("ADBE Transform Group");
            var p0 = polar(r0, ang), p1 = polar(r1, ang);
            keys(tx.property("ADBE Position"), [0, [160 + p0[0], 160 + p0[1]],
                6, [160 + (p0[0] * 0.42 + p1[0] * 0.58), 160 + (p0[1] * 0.42 + p1[1] * 0.58)],
                18, [160 + p1[0], 160 + p1[1]]]);
            keys(tx.property("ADBE Opacity"), [0, 0, 2, 100, 12, 65, 19, 0]);
            keys(tx.property("ADBE Scale"), [0, [50, 50], 4, [105, 105], 19, [20, 20]]);
            var gr = group(ss.property("ADBE Root Vectors Group"), "Shard");
            path(gr, diamond(0, 0, (i % 2 === 0) ? 10 : 7, 3.0, ang), true);
            fill(gr, (i % 3 === 0) ? white : iceCyan);
        }
    }

    function buildUiBeaconComp(project) {
        var comp = project.items.addComp("RL_UiTechBeacon", 320, 320, 1, 24 / 30, 30);
        comp.bgColor = [0, 0, 0];
        var g, s, i;

        // 01 Precision 48-tick ring
        s = layer(comp, "01 Compass Ring", [0, 0, 3, 88, 17, 82, 23, 0],
            [0, [74, 74], 6, [100, 100], 23, [108, 108]], [0, -28, 10, 0, 23, 18]);
        g = group(s, "Dial Ticks");
        for (i = 0; i < 48; i++) {
            var a = i * 7.5;
            if (i % 12 === 0) continue;
            path(g, [polar((i % 4 === 0) ? 101 : 108, a), polar(114, a)], false);
        }
        stroke(g, deepBlue, 2.2);
        stroke(g, iceCyan, 1.4);
        g = group(s, "Cardinals");
        for (i = 0; i < 4; i++) {
            path(g, [polar(95, i * 90), polar(122, i * 90)], false);
        }
        stroke(g, white, 3.2);
        stroke(g, klein, 4.8);

        // 02 Klein Sweep Arcs
        s = layer(comp, "02 Klein Sweeps", [0, 0, 2, 100, 18, 96, 23, 0],
            [0, [62, 62], 6, [98, 98], 23, [110, 110]], [0, -45, 9, 0, 23, 24]);
        for (i = 0; i < 2; i++) {
            g = group(s, "Sweep " + i);
            arc(g, 88, i * 180 - 62, i * 180 + 68, 48);
            stroke(g, klein, 5.2);
            stroke(g, white, 2.0);
            trim(g, [10 + i, 0, 17 + i, 35, 22 + i, 100], [i, 0, 7 + i, 92, 10 + i, 100]);
        }

        // 03 Opposing Fine Hairline Arcs
        s = layer(comp, "03 Opposing Arc", [0, 0, 4, 96, 18, 90, 23, 0], null, [0, 42, 12, 0, 23, -22]);
        for (i = 0; i < 3; i++) {
            g = group(s, "SubArc " + i);
            arc(g, 74, i * 120 + 6, i * 120 + 92, 36);
            stroke(g, i === 1 ? white : iceCyan, 2.2);
            trim(g, [11, 0, 22, 100], [1, 0, 8, 100]);
        }

        // 04 Witness Diamonds & Aperture
        s = layer(comp, "04 Registration Seal", [0, 0, 3, 100, 16, 94, 23, 0],
            [0, [30, 30], 5, [108, 108], 10, [100, 100], 23, [76, 76]], [0, -24, 9, 0, 23, 24]);
        g = group(s, "Satellites");
        for (i = 0; i < 4; i++) {
            var d = diamond(0, 0, 8, 3.2, 45 + i * 90);
            var pt = polar(90, 45 + i * 90);
            for (var k = 0; k < 4; k++) { d[k][0] += pt[0]; d[k][1] += pt[1]; }
            path(g, d, true);
        }
        fill(g, klein);
        stroke(g, white, 1.5);
        g = group(s, "Center Aperture");
        path(g, diamond(0, 0, 28, 7, 0), true);
        path(g, diamond(0, 0, 7, 28, 0), true);
        fill(g, iceCyan);
    }

    app.beginSuppressDialogs();
    try {
        if (target.exists) throw Error("Use fresh job folder.");
        if (app.project && (app.project.file || app.project.dirty || app.project.numItems)) {
            throw Error("AE has an active project; close it first.");
        }
        if (!app.project) app.newProject();
        project = app.project;
        own = true;
        project.bitsPerChannel = 16;
        buildImpactComp(project);
        buildUiBeaconComp(project);
        project.save(target);
        write("created.txt", app.version + "\n" + target.fsName);
    } catch (err) {
        write("failed.txt", "Line " + err.line + " / " + err.toString());
    } finally {
        app.endSuppressDialogs(false);
        if (own && app.project && app.project.file && !app.project.dirty &&
                app.project.file.fsName === target.fsName && target.exists) {
            app.quit();
        }
    }
})();
"""


def _run_step(job: Path, name: str, args: list[str | Path], timeout: int = 180) -> None:
    print(f"[STEP] {name}", flush=True)
    proc = sp.run(
        [str(a) for a in args],
        cwd=str(job),
        stdout=(job / f"{name}.log").open("wb"),
        stderr=sp.STDOUT,
        creationflags=sp.CREATE_NO_WINDOW,
        timeout=timeout,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"{name} failed ({proc.returncode}); check {job / (name + '.log')}")


def _wait_ae_idle(timeout: float = 30.0) -> None:
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        running = sp.check_output(
            ["tasklist.exe", "/NH", "/FO", "CSV"],
            creationflags=sp.CREATE_NO_WINDOW,
        ).lower()
        if not any(x in running for x in (b'"afterfx.exe"', b'"afterfx.com"', b'"aerender.exe"')):
            return
        time.sleep(0.5)


def _wait_mov_ready(mov_path: Path, log_paths: list[Path], limit: float = 150.0) -> None:
    deadline = time.monotonic() + limit
    while time.monotonic() < deadline:
        for lp in log_paths:
            if lp.is_file() and b"aerender ERROR:" in lp.read_bytes():
                raise RuntimeError(f"aerender error recorded in {lp}")
        if mov_path.is_file() and mov_path.stat().st_size > 256:
            ok = sp.run(
                [
                    str(cfg.FFPROBE_EXE),
                    "-v",
                    "error",
                    "-show_entries",
                    "stream=nb_frames",
                    "-of",
                    "csv=p=0",
                    str(mov_path),
                ],
                capture_output=True,
                creationflags=sp.CREATE_NO_WINDOW,
                timeout=15,
            )
            if ok.returncode == 0 and ok.stdout.strip():
                return
        time.sleep(1.0)
    raise RuntimeError(f"Timed out waiting for rendered MOV: {mov_path}")


def _render_ae_sheets(job: Path) -> None:
    running = sp.check_output(
        ["tasklist.exe", "/NH", "/FO", "CSV"],
        creationflags=sp.CREATE_NO_WINDOW,
    ).lower()
    if any(x in running for x in (b'"afterfx.exe"', b'"afterfx.com"', b'"aerender.exe"')):
        raise RuntimeError("After Effects is currently busy; close running AE instances first.")
    ok, detail = cfg.check_ae_script_security()
    if not ok:
        raise RuntimeError(f"AE scripting security disabled: {detail}")

    jsx_path = job / "tech_suite.jsx"
    jsx_path.write_text(JSX_SOURCE, encoding="utf-8")
    _run_step(job, "01_ae_author", [cfg.AFTERFX_COM, "-m", "-r", jsx_path], timeout=150)

    if (job / "failed.txt").exists():
        raise RuntimeError((job / "failed.txt").read_text(encoding="utf-8-sig"))
    aep_path = job / "tech_suite.aep"
    if not aep_path.is_file():
        raise RuntimeError(f"Missing authored project: {aep_path}")
    _wait_ae_idle(30.0)

    comps = [
        ("RL_TechLaserImpact", 20, 5, REPO_ROOT / "assets" / "vfx" / "ae_laser_impact_sheet.png"),
        ("RL_UiTechBeacon", 24, 6, REPO_ROOT / "assets" / "vfx" / "ae_ui_beacon_sheet.png"),
    ]
    for comp_name, count, cols, out_png in comps:
        mov_path = job / f"{comp_name}.mov"
        aerender_log = job / f"{comp_name}_aerender.log"
        step_log = job / f"02_render_{comp_name}.log"
        _run_step(
            job,
            f"02_render_{comp_name}",
            [
                cfg.AERENDER_EXE,
                "-project",
                aep_path.resolve(),
                "-comp",
                comp_name,
                "-OMtemplate",
                cfg.AE_OM_PRESETS["alpha-mov"],
                "-output",
                mov_path,
                "-log",
                aerender_log,
            ],
            timeout=150,
        )
        _wait_mov_ready(mov_path, [aerender_log, step_log], limit=150.0)
        _wait_ae_idle(15.0)
        frames_dir = job / f"frames_{comp_name}"
        frames_dir.mkdir(parents=True, exist_ok=True)
        _run_step(
            job,
            f"03_unpack_{comp_name}",
            [
                cfg.FFMPEG_EXE,
                "-v",
                "error",
                "-xerror",
                "-i",
                mov_path,
                "-map",
                "0:v:0",
                "-an",
                "-vf",
                "format=gbrap16le,scale=128:128:flags=lanczos,unpremultiply=inplace=1:planes=7,format=rgba",
                "-fps_mode",
                "passthrough",
                "-frames:v",
                str(count),
                "-start_number",
                "0",
                frames_dir / "%04d.png",
            ],
            timeout=60,
        )
        out_png.parent.mkdir(parents=True, exist_ok=True)
        meta = pack_spritesheet(frames_dir, out_png, cols=cols, fps=30, padding=2)
        print(f"[PACK] {out_png.name}: {meta['sheet_size']} {meta['frame_count']}f", flush=True)


def _seamless_highpass_tile(src_path: Path, dst_path: Path, crop_size: int, out_size: int, gain: float) -> None:
    """Create a seamless neutral-128 high-pass grayscale micro-texture from StudioKit Texturelabs scans."""
    with Image.open(src_path) as im:
        gray = im.convert("L")
        w, h = gray.size
        x0 = max(0, (w - crop_size) // 2)
        y0 = max(0, (h - crop_size) // 2)
        crop = np.asarray(gray.crop((x0, y0, x0 + crop_size, y0 + crop_size)), dtype=np.float32)

    # Periodic seamless blend via cosine border feathering
    tile = np.roll(crop, crop_size // 2, axis=0)
    tile = np.roll(tile, crop_size // 2, axis=1)
    u = np.linspace(-1.0, 1.0, crop_size, dtype=np.float32)
    wx = np.clip(1.0 - np.abs(u) ** 2.4, 0.0, 1.0)[None, :]
    wy = np.clip(1.0 - np.abs(u) ** 2.4, 0.0, 1.0)[:, None]
    mask = wx * wy
    blended = crop * mask + tile * (1.0 - mask)

    # Remove low-frequency shadows so panel shaders get smooth neutral tactile grain
    small = Image.fromarray(np.clip(blended, 0, 255).astype(np.uint8), mode="L").resize(
        (24, 24), Image.Resampling.BILINEAR
    ).resize((crop_size, crop_size), Image.Resampling.BICUBIC)
    low_freq = np.asarray(small, dtype=np.float32)
    hp = 128.0 + (blended - low_freq) * gain
    out_img = Image.fromarray(np.clip(hp, 0, 255).astype(np.uint8), mode="L").resize(
        (out_size, out_size), Image.Resampling.LANCZOS
    )
    dst_path.parent.mkdir(parents=True, exist_ok=True)
    out_img.save(dst_path, optimize=True)
    print(f"[TEX ] {dst_path.name}: {out_img.size} ({dst_path.stat().st_size} bytes)", flush=True)


def _bake_beam_profile(dst_path: Path) -> None:
    """Generate a smooth 64-bit analytical Gaussian optical laser strip (zero grain, AA edges)."""
    w, h = 256, 64
    u = np.linspace(0.0, 1.0, w, dtype=np.float64)[None, :]
    v = np.linspace(-1.0, 1.0, h, dtype=np.float64)[:, None]
    r = np.abs(v)

    core = np.exp(-((r / 0.14) ** 2))
    inner = np.exp(-((r / 0.34) ** 2))
    sheath = np.exp(-((r / 0.72) ** 2)) * 0.42
    edge_fade = np.clip(1.0 - np.maximum(0.0, (r - 0.75) / 0.25), 0.0, 1.0) ** 2.0

    # Gentle clean longitudinal phase harmonic (sleek collimated optics, zero speckled noise)
    harmonic = 0.94 + 0.06 * np.sin(u * 2.0 * np.pi * 3.0)
    muzzle_tap = np.clip(u / 0.04, 0.0, 1.0) * np.clip((1.0 - u) / 0.04, 0.0, 1.0)
    beam_a = np.clip((0.92 * core + 0.68 * inner + sheath) * edge_fade * (0.28 + 0.72 * muzzle_tap), 0.0, 1.0)

    # Color mix: Klein #1430FF outer sheath -> ice-cyan #5EE0FF inner -> pure optical white core
    rgb = np.zeros((h, w, 3), dtype=np.float64)
    c_sheath = np.array([0.08, 0.28, 1.0])
    c_inner = np.array([0.36, 0.86, 1.0])
    c_core = np.array([1.0, 1.0, 1.0])
    for ch in range(3):
        col = c_sheath[ch] * (1.0 - inner) + c_inner[ch] * inner
        col = col * (1.0 - core * 0.90) + c_core[ch] * (core * 0.90)
        rgb[:, :, ch] = np.clip(col * harmonic, 0.0, 1.0)

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8)
    rgba[:, :, 3] = np.clip(beam_a * 255.0 + 0.5, 0, 255).astype(np.uint8)

    dst_path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(rgba, mode="RGBA").save(dst_path, optimize=True)
    print(f"[TEX ] {dst_path.name}: ({w}, {h}) ({dst_path.stat().st_size} bytes)", flush=True)


def main() -> int:
    parser = argparse.ArgumentParser(description="Bake AE 2024 & StudioKit optical assets")
    parser.add_argument("--skip-ae", action="store_true", help="Only regenerate StudioKit analytical/photo textures")
    args = parser.parse_args()

    _seamless_highpass_tile(TEX_METAL, REPO_ROOT / "assets" / "textures" / "ui_titanium_grain.png", 900, 256, 0.55)
    _seamless_highpass_tile(TEX_PAPER, REPO_ROOT / "assets" / "textures" / "ui_editorial_fiber.png", 900, 256, 0.45)
    _bake_beam_profile(REPO_ROOT / "assets" / "vfx" / "tech_beam_core.png")

    if not args.skip_ae:
        job = STAGE_ROOT / datetime.now().strftime("%Y%m%d-%H%M%S")
        job.mkdir(parents=True, exist_ok=False)
        print(f"[JOB ] {job}", flush=True)
        _render_ae_sheets(job)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
