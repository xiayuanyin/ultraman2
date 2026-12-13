#!/usr/bin/env python3
"""Generate the documented Star Gate image set with dependency-aware batching."""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import sys
from pathlib import Path

SKILL_SCRIPTS = Path("/Users/xyy/.codex/skills/gpt-image-flare/scripts")
sys.path.insert(0, str(SKILL_SCRIPTS))
import generate_image

ROOT = Path(__file__).resolve().parents[1]
PROMPTS = ROOT / "docs/star-gate-prompts.jsonl"
OUTPUT_ROOT = ROOT / "assets/generated/star_gate"


_ORIGINAL_MULTIPART_BODY = generate_image._multipart_body


def multipart_with_string_fields(fields, images, mask):
    return _ORIGINAL_MULTIPART_BODY(
        {name: str(value) for name, value in fields.items()}, images, mask
    )


generate_image._multipart_body = multipart_with_string_fields


def load_records() -> list[dict]:
    return [json.loads(line) for line in PROMPTS.read_text().splitlines() if line.strip()]


def reference_path(reference: str) -> Path:
    path = ROOT / reference if reference.startswith("assets/") else OUTPUT_ROOT / reference
    return path


def output_path(record: dict) -> Path:
    return OUTPUT_ROOT / record["file"]


def generate_one(record: dict) -> str:
    output = output_path(record)
    if output.exists() and output.stat().st_size > 0:
        return f"SKIP {record['id']} {output}"
    references = [reference_path(item) for item in record.get("references", [])]
    size = {"1:1": "1024x1024", "3:2": "1536x1024", "4:5": "1024x1280", "45:19": "2700x1140"}[
        record["aspect_ratio"]
    ]
    saved = generate_image.generate_images(
        record["prompt"],
        [output],
        generate_image.DEFAULT_MODEL,
        size,
        generate_image.CONFIG_IMAGE_PATH,
        references=references,
        edit_path=generate_image.CONFIG_EDIT_PATH,
    )
    if not output.exists() and saved:
        saved[0].replace(output)
    return f"OK {record['id']} {saved[0]}"


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--workers", type=int, default=4)
    parser.add_argument("--ids", nargs="*", default=[])
    args = parser.parse_args()
    OUTPUT_ROOT.mkdir(parents=True, exist_ok=True)
    records = load_records()
    if args.ids:
        wanted = set(args.ids)
        records = [record for record in records if record["id"] in wanted]
    pending = {record["id"]: record for record in records}
    completed: set[str] = set()
    while pending:
        ready = []
        for record in pending.values():
            if output_path(record).exists() or all(
                reference_path(reference).exists() for reference in record.get("references", [])
            ):
                ready.append(record)
        if not ready:
            missing = ", ".join(sorted(pending))
            raise RuntimeError(f"no generation dependency is available for: {missing}")
        with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
            futures = {pool.submit(generate_one, record): record for record in ready}
            for future in concurrent.futures.as_completed(futures):
                record = futures[future]
                try:
                    print(future.result(), flush=True)
                except Exception as exc:
                    print(f"FAIL {record['id']} {exc}", file=sys.stderr, flush=True)
                    return 1
                pending.pop(record["id"], None)
                completed.add(record["id"])
    print(f"Generated or verified {len(completed)} assets in {OUTPUT_ROOT}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
