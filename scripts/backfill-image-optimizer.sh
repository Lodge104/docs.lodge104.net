#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Optimizes images that already exist in an env's CDN bucket by invoking the
# image-optimizer Lambda for each key (new uploads are handled automatically
# by the S3 trigger). Afterwards invalidates the CloudFront cache for the
# optimized paths, since CDN objects are cached for a year.
#
# Usage: scripts/backfill-image-optimizer.sh <env> [prefix] [--no-invalidate]
#   e.g. scripts/backfill-image-optimizer.sh test
#        scripts/backfill-image-optimizer.sh prod wp-content/uploads/2026/
# -----------------------------------------------------------------------------
set -euo pipefail

env="${1:?usage: $0 <env> [prefix] [--no-invalidate]}"
prefix="${2:-wp-content/uploads/}"
invalidate=true
[[ "${3:-}" == "--no-invalidate" || "$prefix" == "--no-invalidate" ]] && invalidate=false
[[ "$prefix" == "--no-invalidate" ]] && prefix="wp-content/uploads/"

region=us-east-1
project=net-lodge104-wp
bucket="${project}-${env}-cdn"
fn="${project}-${env}-image-optimizer"

echo "Listing s3://${bucket}/${prefix} ..."
aws s3api list-objects-v2 --region "$region" --bucket "$bucket" --prefix "$prefix" \
  --query 'Contents[].Key' --output text | tr '\t' '\n' |
  grep -iE '\.(jpe?g|png|webp)$' >/tmp/optimizer-keys.txt || true

total=$(wc -l </tmp/optimizer-keys.txt)
echo "$total image keys"
[[ "$total" -eq 0 ]] && exit 0

# Async (Event) invocations in batches of 10 keys; Lambda queues/throttles them.
split -l 10 /tmp/optimizer-keys.txt /tmp/optimizer-batch-
for f in /tmp/optimizer-batch-*; do
  payload=$(jq -Rn '{keys: [inputs]}' <"$f")
  aws lambda invoke --region "$region" --function-name "$fn" \
    --invocation-type Event --cli-binary-format raw-in-base64-out \
    --payload "$payload" /dev/null >/dev/null
done
rm -f /tmp/optimizer-batch-*
echo "Queued $total keys on $fn. Watch: aws logs tail /aws/lambda/$fn --follow"

if $invalidate; then
  echo "When logs show the backfill is done, invalidate the CDN cache:"
  dist=$(aws cloudfront list-distributions --query \
    "DistributionList.Items[?Origins.Items[?contains(DomainName, '${bucket}')]].Id | [0]" --output text)
  echo "  aws cloudfront create-invalidation --distribution-id ${dist} --paths '/${prefix}*'"
fi
