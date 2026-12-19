"""Losslessly/near-losslessly shrinks images uploaded to the CDN bucket.

Triggered by S3 ObjectCreated events (see main.tf) and also invocable directly
with {"keys": ["wp-content/uploads/...", ...]} for backfilling existing media
(scripts/backfill-image-optimizer.sh).

The optimized image is written back to the SAME key and format so URLs already
stored in WordPress keep working. Rewriting the object fires another
ObjectCreated event; the loop is broken by the `optimized` user-metadata flag.
"""

import io
import json
import logging
import os
import urllib.parse

import boto3
from PIL import Image, ImageOps

logger = logging.getLogger()
logger.setLevel(logging.INFO)

s3 = boto3.client("s3")

BUCKET = os.environ["BUCKET_NAME"]
JPEG_QUALITY = int(os.environ.get("JPEG_QUALITY", "82"))
WEBP_QUALITY = int(os.environ.get("WEBP_QUALITY", "80"))
MAX_DIMENSION = int(os.environ.get("MAX_DIMENSION", "2560"))
PNG_QUANTIZE = os.environ.get("PNG_QUANTIZE", "true").lower() == "true"
# Only replace the original if the result is at least this much smaller.
MIN_SAVING_RATIO = float(os.environ.get("MIN_SAVING_RATIO", "0.05"))

FLAG = "optimized"
Image.MAX_IMAGE_PIXELS = 100_000_000  # guard against decompression bombs


def _encode(img, fmt, original):
    out = io.BytesIO()
    if fmt == "JPEG":
        if img.mode not in ("RGB", "L"):
            img = img.convert("RGB")
        img.save(
            out,
            "JPEG",
            quality=JPEG_QUALITY,
            optimize=True,
            progressive=True,
            icc_profile=original.info.get("icc_profile"),
        )
    elif fmt == "PNG":
        if PNG_QUANTIZE and img.mode in ("RGB", "RGBA", "P"):
            # 256-colour palette (alpha preserved): large win on screenshots.
            if img.mode == "RGBA":
                img = img.quantize(colors=256, method=Image.Quantize.FASTOCTREE)
            else:
                img = img.convert("RGB").quantize(
                    colors=256, method=Image.Quantize.MEDIANCUT
                )
        img.save(out, "PNG", optimize=True)
    elif fmt == "WEBP":
        img.save(out, "WEBP", quality=WEBP_QUALITY, method=6)
    else:
        return None
    return out.getvalue()


def optimize_key(key):
    head = s3.head_object(Bucket=BUCKET, Key=key)
    if head.get("Metadata", {}).get(FLAG) == "1":
        return "skip: already optimized"

    body = s3.get_object(Bucket=BUCKET, Key=key)["Body"].read()
    original_size = len(body)

    img = Image.open(io.BytesIO(body))
    fmt = img.format
    if fmt not in ("JPEG", "PNG", "WEBP"):
        return f"skip: unsupported format {fmt}"
    if getattr(img, "is_animated", False):
        return "skip: animated"

    original = img
    img = ImageOps.exif_transpose(img)
    if max(img.size) > MAX_DIMENSION:
        img.thumbnail((MAX_DIMENSION, MAX_DIMENSION), Image.Resampling.LANCZOS)

    data = _encode(img, fmt, original)
    metadata = dict(head.get("Metadata", {}))
    metadata[FLAG] = "1"

    kwargs = {
        "Bucket": BUCKET,
        "Key": key,
        "ContentType": head.get(
            "ContentType", Image.MIME.get(fmt, "application/octet-stream")
        ),
        "Metadata": metadata,
    }
    if head.get("CacheControl"):
        kwargs["CacheControl"] = head["CacheControl"]

    if data is None or len(data) > original_size * (1 - MIN_SAVING_RATIO):
        # Not worth replacing, but flag it so we never reprocess it.
        kwargs["Body"] = body
        s3.put_object(**kwargs)
        return f"kept: {original_size} bytes (no worthwhile saving)"

    kwargs["Body"] = data
    s3.put_object(**kwargs)
    return (
        f"optimized: {original_size} -> {len(data)} bytes "
        f"({100 - 100 * len(data) // original_size}% smaller)"
    )


def handler(event, _context):
    keys = []
    for record in event.get("Records", []):
        keys.append(urllib.parse.unquote_plus(record["s3"]["object"]["key"]))
    keys.extend(event.get("keys", []))

    results = {}
    for key in keys:
        try:
            results[key] = optimize_key(key)
        except Exception as exc:  # noqa: BLE001 - never fail the whole batch
            logger.exception("failed to optimize %s", key)
            results[key] = f"error: {exc}"
        logger.info("%s -> %s", key, results[key])
    return json.loads(json.dumps(results))
