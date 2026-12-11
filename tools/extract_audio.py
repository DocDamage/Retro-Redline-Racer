"""Extract the supplied Unreal SoundWaves and audio-only Unity payloads."""

import argparse
import json
from pathlib import Path, PurePosixPath
import re
import shutil
import struct
import subprocess
import tarfile
import wave


RACING_EFFECTS = {
    "DD_brake_squeal_01.wav", "DD_engine_sedan_idle_01.wav",
    "DD_engine_sedan_low_01.wav", "DD_engine_sedan_mid_01.wav",
    "DD_engine_sedan_high_01.wav", "DD_engine_sedan_start_01.wav",
    "DD_gear_shift_01.wav", "DD_skid_short_01.wav", "DD_turbo_start_01.wav",
    "DD_crate_smash_01.wav", "DD_fuel_can_01.wav", "DD_horn_sedan_01.wav",
    "DD_land_medium_01.wav", "DD_roadblock_smashed_01.wav",
    "DD_amb_suburbs_wind_loop_01.wav",
}
MENU_TRACKS = {
    "Blackout_Drive", "Burnout_Dreams", "Chrome_Rush",
    "Midnight_Rebel", "Racing_Heart", "Street_Legend",
}


def soundwave_pcm(path: Path) -> bytes:
    data = path.read_bytes()
    for match in re.finditer(b"RIFF", data[:65536]):
        offset = match.start()
        if data[offset + 8:offset + 12] != b"WAVE":
            continue
        size = struct.unpack_from("<I", data, offset + 4)[0] + 8
        if size > 44 and offset + size <= len(data):
            return data[offset:offset + size]
    raise ValueError(f"No complete inline WAV in {path}")


def extract_music(source: Path, assets: Path, ffmpeg: str) -> list[dict]:
    target = assets / "race_music"
    target.mkdir(parents=True, exist_ok=True)
    tracks = []
    for asset in sorted(source.glob("*.uasset")):
        if not re.fullmatch(r"[A-Za-z0-9_]+", asset.stem):
            raise ValueError(f"Unexpected music filename: {asset.name}")
        output = target / f"{asset.stem}.mp3"
        temporary = output.with_suffix(".mp3.tmp")
        try:
            subprocess.run(
                [ffmpeg, "-hide_banner", "-loglevel", "error", "-y", "-f", "wav",
                 "-i", "-", "-map", "0:a:0", "-c:a", "libmp3lame", "-b:a", "192k",
                 "-f", "mp3", str(temporary)],
                input=soundwave_pcm(asset), check=True,
            )
            temporary.replace(output)
        finally:
            temporary.unlink(missing_ok=True)
        title = asset.stem.replace("_", " ")
        tracks.append({"title": title, "file": output.name,
                       "playlist": "menu" if asset.stem in MENU_TRACKS else "race"})
        print(f"Music: {title}", flush=True)
    if not tracks:
        raise ValueError(f"No SoundWave assets found in {source}")
    (target / "tracks.json").write_text(json.dumps(tracks, indent=2) + "\n", encoding="utf-8")
    (source.parent / ".gdignore").touch()
    return tracks


def extract_unity_audio(source: Path, assets: Path) -> int:
    target = assets / "extracted_audio" / "DriveDestroySFXLite"
    curated = assets / "race_sfx"
    target.mkdir(parents=True, exist_ok=True)
    curated.mkdir(parents=True, exist_ok=True)
    (target.parent / ".gdignore").touch()
    extracted = set()
    with tarfile.open(source, "r:gz") as archive:
        for member in archive.getmembers():
            if not member.isfile() or not member.name.endswith("/pathname"):
                continue
            with archive.extractfile(member) as path_data:
                original = path_data.read().decode("utf-8-sig").strip()
            name = PurePosixPath(original).name
            if not re.fullmatch(r"DD_[A-Za-z0-9_]+\.wav", name):
                continue
            if name in extracted:
                raise ValueError(f"Duplicate Unity sound: {name}")
            payload = archive.getmember(member.name.rsplit("/", 1)[0] + "/asset")
            if not payload.isfile() or not 44 < payload.size <= 32 * 1024 * 1024:
                raise ValueError(f"Invalid Unity audio size: {name}")
            with archive.extractfile(payload) as stream:
                data = stream.read()
            output = target / name
            temporary = output.with_suffix(".wav.tmp")
            try:
                temporary.write_bytes(data)
                with wave.open(str(temporary), "rb") as clip:
                    if not clip.getnframes() or not clip.getframerate():
                        raise ValueError(f"Empty Unity sound: {name}")
                temporary.replace(output)
            finally:
                temporary.unlink(missing_ok=True)
            shutil.copyfile(output, curated / name)
            extracted.add(name)
    if not RACING_EFFECTS.issubset(extracted):
        raise ValueError("Missing required clips: " + ", ".join(sorted(RACING_EFFECTS - extracted)))
    (curated / "clips.json").write_text(json.dumps(sorted(extracted), indent=2) + "\n", encoding="utf-8")
    return len(extracted)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--assets", type=Path, default=Path("assets"))
    parser.add_argument("--ffmpeg", default="ffmpeg")
    args = parser.parse_args()
    count = extract_unity_audio(args.assets / "rasterloom_drive_destroy_sfx_lite.unitypackage", args.assets)
    print(f"Unity: {count} WAVs extracted for the sound library", flush=True)
    tracks = extract_music(args.assets / "RacingMusicVol1" / "SoundWaves", args.assets, args.ffmpeg)
    print(f"Unreal: {len(tracks)} tracks extracted", flush=True)


if __name__ == "__main__":
    main()
