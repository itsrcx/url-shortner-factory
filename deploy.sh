#!/bin/bash

# URL Shortener Deployment Script

set -e

PROJECT_NAME="url-shortner-factory"
REGION="ap-south-1"
STACK_NAME="${PROJECT_NAME}-stack"

echo "🚀 URL Shortener Deployment"
echo "==========================="
echo "📋 Steps to be performed:"
echo "   1. Build Lambda functions"
echo "   2. Deploy AWS infrastructure"
echo "   3. Upload static website files"
echo "   4. Display service URLs"
echo ""

# Ask user about CloudFront
read -p "❓ Do you want to enable CloudFront CDN? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    ENABLE_CLOUDFRONT="true"
    echo "✅ CloudFront will be enabled"
else
    ENABLE_CLOUDFRONT="false"
    echo "❌ CloudFront will be disabled"
fi
echo ""

echo "🔨 Step 1: Building Lambda functions..."
sam build

echo "🚀 Step 2: Deploying AWS infrastructure..."
sam deploy --stack-name $STACK_NAME --region $REGION --capabilities CAPABILITY_IAM --parameter-overrides ProjectName=$PROJECT_NAME EnableCloudFront=$ENABLE_CLOUDFRONT --resolve-s3 --confirm-changeset

# Get outputs
API_URL=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $REGION --query 'Stacks[0].Outputs[?OutputKey==`ApiGatewayUrl`].OutputValue' --output text)
WEBSITE_URL=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $REGION --query 'Stacks[0].Outputs[?OutputKey==`StaticWebsiteUrl`].OutputValue' --output text)
S3_BUCKET="${PROJECT_NAME}-static-website"

echo "📁 Step 3: Uploading static website files..."
# Create temp directory for processed files
mkdir -p temp-static
cp -r src/static-web/* temp-static/

# Replace API URL placeholder in JavaScript
sed -i.bak "s|{{API_GATEWAY_URL}}|$API_URL|g" temp-static/script.js
rm temp-static/script.js.bak 2>/dev/null || true

# Upload processed files
aws s3 cp temp-static/index.html s3://$S3_BUCKET/ --content-type "text/html" --region $REGION
aws s3 cp temp-static/style.css s3://$S3_BUCKET/ --content-type "text/css" --region $REGION
aws s3 cp temp-static/script.js s3://$S3_BUCKET/ --content-type "application/javascript" --region $REGION
aws s3 cp temp-static/favicon.svg s3://$S3_BUCKET/ --content-type "image/svg+xml" --region $REGION

# Cleanup
rm -rf temp-static
echo "✅ Static files uploaded with API URL: $API_URL"

echo "📊 Step 4: Displaying service information..."
echo ""
echo "✅ Deployment completed successfully!"
echo "================================="
echo "🌐 API URL: $API_URL"
echo "🌐 Website URL: $WEBSITE_URL"

if [[ $ENABLE_CLOUDFRONT == "true" ]]; then
    CLOUDFRONT_URL=$(aws cloudformation describe-stacks --stack-name $STACK_NAME --region $REGION --query 'Stacks[0].Outputs[?OutputKey==`CloudFrontUrl`].OutputValue' --output text 2>/dev/null || echo "Deploying...")
    echo "🚀 CloudFront URL: $CLOUDFRONT_URL"
fi

echo ""
echo "🧪 Test your URL shortener:"
echo "curl -X POST $API_URL/create -H 'Content-Type: application/json' -d '{\"long_url\":\"https://example.com\"}'"