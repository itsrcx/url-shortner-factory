#!/bin/bash

set -e

PROJECT_NAME="url-shortner-factory"
REGION="ap-south-1"
STACK_NAME="${PROJECT_NAME}-stack"
CLOUDFRONT_STACK_NAME="${PROJECT_NAME}-cloudfront-stack"

echo "🚀 URL Shortener Deployment"
echo "==========================="
echo ""

read -p "❓ Do you want to enable CloudFront CDN? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    ENABLE_CLOUDFRONT="true"
    echo "✅ CloudFront will be enabled (S3 will be private, accessible only via HTTPS through CloudFront)"
else
    ENABLE_CLOUDFRONT="false"
    echo "❌ CloudFront will be disabled (S3 will be publicly accessible)"
fi
echo ""

echo "🔨 Step 1: Building Lambda functions..."
sam build

echo "🚀 Step 2: Deploying main infrastructure..."
sam deploy --stack-name $STACK_NAME --region $REGION --capabilities CAPABILITY_IAM --parameter-overrides ProjectName=$PROJECT_NAME --resolve-s3 --no-confirm-changeset

API_URL=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $REGION --query 'Stacks[0].Outputs[?OutputKey==`ApiGatewayUrl`].OutputValue' --output text)
WEBSITE_URL=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $REGION --query 'Stacks[0].Outputs[?OutputKey==`StaticWebsiteUrl`].OutputValue' --output text)
S3_BUCKET="${PROJECT_NAME}-static-website"

echo "📁 Step 3: Uploading static website files..."
mkdir -p temp-static
cp -r src/static-web/* temp-static/
sed -i.bak "s|{{API_GATEWAY_URL}}|$API_URL|g" temp-static/script.js
rm temp-static/script.js.bak 2>/dev/null || true

aws s3 cp temp-static/index.html s3://$S3_BUCKET/ --content-type "text/html" --region $REGION
aws s3 cp temp-static/style.css s3://$S3_BUCKET/ --content-type "text/css" --region $REGION
aws s3 cp temp-static/script.js s3://$S3_BUCKET/ --content-type "application/javascript" --region $REGION
aws s3 cp temp-static/favicon.svg s3://$S3_BUCKET/ --content-type "image/svg+xml" --region $REGION

rm -rf temp-static
echo "✅ Static files uploaded"

if [[ $ENABLE_CLOUDFRONT == "true" ]]; then
    echo ""
    echo "🚀 Step 4: Deploying CloudFront distribution..."
    aws cloudformation deploy --template-file cloudfront-template.yml --stack-name $CLOUDFRONT_STACK_NAME --region $REGION --parameter-overrides ProjectName=$PROJECT_NAME --no-fail-on-empty-changeset
    
    CLOUDFRONT_URL=$(aws cloudformation describe-stacks --stack-name $CLOUDFRONT_STACK_NAME --region $REGION --query 'Stacks[0].Outputs[?OutputKey==`CloudFrontUrl`].OutputValue' --output text)
    echo "✅ CloudFront deployed - S3 is now private and accessible only via CloudFront"
else
    echo ""
    echo "🚀 Step 4: Enabling public S3 access..."
    aws s3api put-bucket-policy --bucket $S3_BUCKET --region $REGION --policy "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Sid\":\"PublicReadGetObject\",\"Effect\":\"Allow\",\"Principal\":\"*\",\"Action\":\"s3:GetObject\",\"Resource\":\"arn:aws:s3:::${S3_BUCKET}/*\"}]}"
    echo "✅ S3 bucket is publicly accessible"
fi

echo ""
echo "✅ Deployment completed!"
echo "================================="
echo "🌐 API URL: $API_URL"

if [[ $ENABLE_CLOUDFRONT == "true" ]]; then
    echo "🚀 CloudFront URL: $CLOUDFRONT_URL"
    echo "   (Note: CloudFront may take 15-20 minutes to fully deploy)"
    echo "   S3 direct access is disabled for security"
else
    echo "🌐 Website URL: $WEBSITE_URL"
fi

echo ""
echo "🧪 Test your URL shortener:"
echo "curl -X POST $API_URL/create -H 'Content-Type: application/json' -d '{\"long_url\":\"https://example.com\"}'"