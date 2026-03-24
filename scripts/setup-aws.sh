#!/usr/bin/env bash
# =============================================================================
# codin.no — AWS Infrastructure Setup
# Run once to provision: S3 bucket, CloudFront distribution, Route 53, ACM cert
# =============================================================================
set -euo pipefail

REGION="eu-west-1"
DOMAIN="codin.no"
BUCKET="codin-no-website"

echo "=== Step 1: Create S3 bucket ==="
aws s3api create-bucket \
  --bucket "$BUCKET" \
  --region "$REGION" \
  --create-bucket-configuration LocationConstraint="$REGION" \
  2>/dev/null || echo "Bucket already exists"

aws s3 website "s3://$BUCKET" \
  --index-document index.html \
  --error-document error.html \
  2>/dev/null || echo "Website config already set"

aws s3api put-public-access-block \
  --bucket "$BUCKET" \
  --public-access-block-configuration \
    "BlockPublicAcls=true,IgnorePublicAcks=true,BlockPublicPolicy=false,RestrictPublicBuckets=false"

BUCKET_POLICY='{"Version":"2012-10-17","Statement":[{"Sid":"AllowCloudFront","Effect":"Allow","Principal":{"Service":"cloudfront.amazonaws.com"},"Action":"s3:GetObject","Resource":"arn:aws:s3:::BUCKET_PLACEHOLDER/*"}]}'
echo "$BUCKET_POLICY" | sed "s/BUCKET_PLACEHOLDER/$BUCKET/" \
  | aws s3api put-bucket-policy --bucket "$BUCKET" --policy file:///dev/stdin

echo "=== Step 2: Request ACM certificate (in us-east-1) ==="
CERT_ARN=$(aws acm request-certificate \
  --domain-name "$DOMAIN" \
  --subject-alternative-names "www.$DOMAIN" \
  --validation-method DNS \
  --region us-east-1 \
  --query CertificateArn \
  --output text)
echo "Certificate ARN: $CERT_ARN"

echo ""
echo "=== Step 3: DNS Validation ==="
echo "Add the CNAME records shown by this command to your DNS provider:"
aws acm describe-certificate --certificate-arn "$CERT_ARN" \
  --region us-east-1 \
  --query 'Certificate.DomainValidationOptions[0]'

echo ""
read -p "Press Enter after DNS validation completes..."

echo "=== Step 4: Get Route53 hosted zone ==="
HOSTED_ZONE_ID=$(aws route53 list-hosted-zones \
  --query "HostedZones[?Name=='$DOMAIN.'].Id" \
  --output text 2>/dev/null | head -1 | sed 's/\///g')
echo "Hosted zone ID: $HOSTED_ZONE_ID"

echo "=== Step 5: Create CloudFront distribution ==="
CF_JSON=$(aws cloudfront create-distribution \
  --distribution-config "{
    \"CallerReference\": \"codin-no-$(date +%s)\",
    \"Comment\": \"codin.no\",
    \"Enabled\": true,
    \"Aliases\": {\"Quantity\": 2, \"Items\": [\"$DOMAIN\", \"www.$DOMAIN\"]},
    \"DefaultRootObject\": \"index.html\",
    \"Origins\": {
      \"Quantity\": 1,
      \"Items\": [{
        \"Id\": \"$BUCKET\",
        \"DomainName\": \"$BUCKET.s3.eu-west-1.amazonaws.com\",
        \"S3OriginConfig\": {\"OriginAccessIdentity\": \"\"}
      }]
    },
    \"DefaultCacheBehavior\": {
      \"TargetOriginId\": \"$BUCKET\",
      \"ViewerProtocolPolicy\": \"redirect-to-https\",
      \"AllowedMethods\": {\"Quantity\": 2, \"Items\": [\"GET\", \"HEAD\"], \"CachedMethods\": {\"Quantity\": 2, \"Items\": [\"GET\", \"HEAD\"]}},
      \"Compress\": true,
      \"CachePolicyId\": \"658327ea-f89d-4fab-a63d-7e88639e58f6\"
    },
    \"PriceClass\": \"PriceClass_Europe\",
    \"ViewerCertificate\": {
      \"ACMCertificateArn\": \"$CERT_ARN\",
      \"SSLSupportMethod\": \"sni-only\",
      \"MinimumProtocolVersion\": \"TLSv1.2_2021\"
    },
    \"HttpVersion\": \"http2and3\"
  }" \
  --query 'Distribution' \
  --output json)

DIST_ID=$(echo "$CF_JSON" | jq -r '.Id')
CF_DOMAIN=$(echo "$CF_JSON" | jq -r '.DomainName')
echo "Distribution ID: $DIST_ID"
echo "CloudFront domain: $CF_DOMAIN"

echo "=== Step 6: Update Route 53 ==="
if [ -n "$HOSTED_ZONE_ID" ]; then
  aws route53 change-resource-record-sets \
    --hosted-zone-id "$HOSTED_ZONE_ID" \
    --change-batch "{
      \"Changes\": [
        {\"Action\":\"UPSERT\",\"ResourceRecordSet\":{
          \"Name\":\"$DOMAIN\",\"Type\":\"A\",
          \"AliasTarget\":{\"HostedZoneId\":\"Z2FDTNDATAQYW2\",\"DNSName\":\"$CF_DOMAIN\",\"EvaluateTargetHealth\":false}}},
        {\"Action\":\"UPSERT\",\"ResourceRecordSet\":{
          \"Name\":\"www.$DOMAIN\",\"Type\":\"A\",
          \"AliasTarget\":{\"HostedZoneId\":\"Z2FDTNDATAQYW2\",\"DNSName\":\"$CF_DOMAIN\",\"EvaluateTargetHealth\":false}}}
      ]
    }"
  echo "Route53 updated."
else
  echo "No Route53 hosted zone. Add these records manually:"
  echo "  codin.no     A  $CF_DOMAIN"
  echo "  www.codin.no A  $CF_DOMAIN"
fi

echo ""
echo "=== All done! ==="
echo "Distribution ID:   $DIST_ID"
echo "CloudFront domain: $CF_DOMAIN"
echo ""
echo "In GitHub repo Settings > Secrets, add:"
echo "  AWS_ACCESS_KEY_ID"
echo "  AWS_SECRET_ACCESS_KEY"
echo "  CLOUDFRONT_DISTRIBUTION_ID=$DIST_ID"
