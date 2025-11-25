#!/bin/bash

set -e

PROJECT_NAME="url-shortner-factory"
REGION="ap-south-1"
STACK_NAME="${PROJECT_NAME}-stack"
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
echo "🗑️  Step 1: Emptying S3 bucket..."
FILE_COUNT=$(aws s3 ls s3://${S3_BUCKET} --region ${REGION} 2>/dev/null | wc -l)
if [ "$FILE_COUNT" -gt 0 ]; then
    echo "   Found $FILE_COUNT files, deleting..."
    aws s3 rm s3://${S3_BUCKET} --recursive --region ${REGION}
    echo "   ✓ Bucket emptied"
else
    echo "   Bucket is empty or doesn't exist"
fi

echo ""
echo "🗑️  Step 2: Deleting CloudFormation stack..."
if aws cloudformation describe-stacks --stack-name "$STACK_NAME" --region "$REGION" >/dev/null 2>&1; then
    aws cloudformation delete-stack --stack-name "$STACK_NAME" --region "$REGION"
    echo "   ✓ Delete initiated"
    
    echo ""
    echo "⏳ Step 3: Waiting for stack deletion (this may take a few minutes)..."
    aws cloudformation wait stack-delete-complete --stack-name "$STACK_NAME" --region "$REGION"
    echo "   ✓ Stack deleted"
else
    echo "   Stack doesn't exist"
fi

echo ""
echo "🧹 Step 4: Cleaning local artifacts..."
rm -rf .aws-sam temp-static
echo "   ✓ Local files cleaned"

echo ""
echo "✅ Cleanup completed!"
