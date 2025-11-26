#!/bin/bash

set -e

PROJECT_NAME="url-shortner-factory"
REGION="ap-south-1"
STACK_NAME="${PROJECT_NAME}-stack"
CLOUDFRONT_STACK_NAME="${PROJECT_NAME}-cloudfront-stack"
S3_BUCKET="${PROJECT_NAME}-static-website"

echo "🧹 URL Shortener Cleanup"
echo "========================"
echo "⚠️  This will permanently delete all resources"
echo ""

read -p "❓ Are you sure? (y/N): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "❌ Cleanup cancelled"
    exit 0
fi

echo ""
echo "🗑️  Step 1: Checking for CloudFront distribution..."
if aws cloudformation describe-stacks --stack-name "$CLOUDFRONT_STACK_NAME" --region "$REGION" >/dev/null 2>&1; then
    echo "   Found CloudFront stack, deleting..."
    DIST_ID=$(aws cloudformation describe-stacks --stack-name "$CLOUDFRONT_STACK_NAME" --region "$REGION" --query 'Stacks[0].Outputs[?OutputKey==`DistributionId`].OutputValue' --output text 2>/dev/null || echo "")
    
    if [ -n "$DIST_ID" ]; then
        echo "   Disabling distribution $DIST_ID..."
        ETAG=$(aws cloudfront get-distribution-config --id "$DIST_ID" --query 'ETag' --output text)
        aws cloudfront get-distribution-config --id "$DIST_ID" --query 'DistributionConfig' > /tmp/dist-config.json
        sed -i.bak 's/"Enabled": true/"Enabled": false/' /tmp/dist-config.json
        aws cloudfront update-distribution --id "$DIST_ID" --distribution-config file:///tmp/dist-config.json --if-match "$ETAG" >/dev/null
        rm /tmp/dist-config.json /tmp/dist-config.json.bak 2>/dev/null || true
        
        echo "   Waiting for distribution to disable (this may take 5-10 minutes)..."
        aws cloudfront wait distribution-deployed --id "$DIST_ID"
    fi
    
    aws cloudformation delete-stack --stack-name "$CLOUDFRONT_STACK_NAME" --region "$REGION"
    aws cloudformation wait stack-delete-complete --stack-name "$CLOUDFRONT_STACK_NAME" --region "$REGION"
    echo "   ✓ CloudFront stack deleted"
else
    echo "   No CloudFront stack found"
fi

echo ""
echo "🗑️  Step 2: Emptying S3 bucket..."
if aws s3 ls s3://${S3_BUCKET} --region ${REGION} >/dev/null 2>&1; then
    aws s3 rm s3://${S3_BUCKET} --recursive --region ${REGION}
    echo "   ✓ Bucket emptied"
else
    echo "   Bucket doesn't exist"
fi

echo ""
echo "🗑️  Step 3: Deleting main CloudFormation stack..."
if aws cloudformation describe-stacks --stack-name "$STACK_NAME" --region "$REGION" >/dev/null 2>&1; then
    aws cloudformation delete-stack --stack-name "$STACK_NAME" --region "$REGION"
    echo "   ✓ Delete initiated"
    
    echo ""
    echo "⏳ Step 4: Waiting for stack deletion..."
    aws cloudformation wait stack-delete-complete --stack-name "$STACK_NAME" --region "$REGION"
    echo "   ✓ Stack deleted"
else
    echo "   Stack doesn't exist"
fi

echo ""
echo "🧹 Step 5: Cleaning local artifacts..."
rm -rf .aws-sam temp-static
echo "   ✓ Local files cleaned"

echo ""
echo "✅ Cleanup completed!"
