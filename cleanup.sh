#!/bin/bash

# URL Shortener Cleanup Script

set -e

PROJECT_NAME="url-shortner-factory"
REGION="us-east-1"
STACK_NAME="${PROJECT_NAME}-stack"
S3_BUCKET="${PROJECT_NAME}-static-website"

echo "🧹 URL Shortener Cleanup"
echo "========================"
echo "⚠️  This will permanently delete:"
echo "   • S3 bucket and all files"
echo "   • DynamoDB table and all data"
echo "   • Lambda functions"
echo "   • API Gateway"
echo "   • CloudFront distribution (if enabled)"
echo ""

read -p "❓ Are you sure you want to delete everything? (y/N): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "❌ Cleanup cancelled"
    exit 0
fi

echo "🗑️  Step 1: Emptying S3 bucket..."
aws s3 rm s3://$S3_BUCKET --recursive --region $REGION 2>/dev/null || echo "   Bucket already empty or doesn't exist"

echo "🗑️  Step 2: Deleting CloudFormation stack..."
aws cloudformation delete-stack --stack-name $STACK_NAME --region $REGION

echo "⏳ Step 3: Waiting for stack deletion..."
aws cloudformation wait stack-delete-complete --stack-name $STACK_NAME --region $REGION

echo "🧹 Step 4: Cleaning up SAM artifacts..."
rm -rf .aws-sam/ 2>/dev/null || true
rm -rf temp-static/ 2>/dev/null || true

echo ""
echo "✅ Cleanup completed successfully!"
echo "🗑️  All AWS resources have been deleted"
echo "💰 No more charges will be incurred"