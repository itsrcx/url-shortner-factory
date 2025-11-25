import json
import os
import random
import string
import time
from datetime import datetime, timezone
import boto3
from botocore.exceptions import ClientError

# Initialize DynamoDB client
dynamodb = boto3.resource('dynamodb')
table_name = os.environ.get('DYNAMODB_TABLE')
table = dynamodb.Table(table_name)

def generate_short_code(length=7):
    """Generate a random alphanumeric string of a given length."""
    chars = string.ascii_letters + string.digits
    return ''.join(random.choice(chars) for _ in range(length))

def get_current_usage(ip_address):
    """Get current daily usage count for an IP."""
    today = datetime.now(timezone.utc).strftime('%Y-%m-%d')
    rate_limit_key = f"rate_limit#{ip_address}#{today}"
    
    try:
        response = table.get_item(Key={'short_code': rate_limit_key})
        if 'Item' in response:
            return response['Item'].get('count', 0)
        return 0
    except Exception:
        return 0

def check_rate_limit(ip_address):
    """Check if IP has exceeded daily limit of 10 URLs."""
    return get_current_usage(ip_address) >= 10

def get_rate_limit_headers(ip_address):
    """Get rate limit headers for response."""
    current_usage = get_current_usage(ip_address)
    return {
        'X-RateLimit-Limit': '10',
        'X-RateLimit-Remaining': str(max(0, 10 - current_usage)),
        'X-RateLimit-Used': str(current_usage)
    }

def increment_rate_limit(ip_address):
    """Increment the daily URL count for an IP."""
    today = datetime.now(timezone.utc).strftime('%Y-%m-%d')
    rate_limit_key = f"rate_limit#{ip_address}#{today}"
    
    try:
        table.update_item(
            Key={'short_code': rate_limit_key},
            UpdateExpression='ADD #count :inc SET #ttl = :ttl',
            ExpressionAttributeNames={'#count': 'count', '#ttl': 'ttl'},
            ExpressionAttributeValues={
                ':inc': 1,
                ':ttl': int(time.time()) + 86400  # 24 hours TTL
            }
        )
    except Exception:
        pass

def lambda_handler(event, context):
    """
    Handles POST requests to create a new short URL.
    Expects a JSON body with a 'long_url' key.
    """
    try:
        # Get client IP address
        ip_address = event.get('requestContext', {}).get('identity', {}).get('sourceIp', 'unknown')
        
        # Check rate limit
        if check_rate_limit(ip_address):
            return {
                'statusCode': 429,
                'headers': get_rate_limit_headers(ip_address),
                'body': json.dumps({'error': 'Daily limit of 10 URLs per IP exceeded'})
            }
        
        body = json.loads(event.get('body', '{}'))
        long_url = body.get('long_url')

        if not long_url:
            return {
                'statusCode': 400,
                'headers': get_rate_limit_headers(ip_address),
                'body': json.dumps({'error': 'long_url is required'})
            }

        # Retry logic for collision handling
        max_retries = 5
        for attempt in range(max_retries):
            short_code = generate_short_code()
            timestamp = int(time.time())

            try:
                table.put_item(
                    Item={
                        'short_code': short_code,
                        'long_url': long_url,
                        'created_at': timestamp,
                        'click_count': 0
                    },
                    ConditionExpression='attribute_not_exists(short_code)'
                )
                
                # Increment rate limit counter
                increment_rate_limit(ip_address)
                
                # Construct the full short URL to return to the user
                # Note: The domain part needs to be configured based on your API Gateway deployment
                api_domain = event.get('headers', {}).get('Host', '')
                stage = event.get('requestContext', {}).get('stage', '')
                full_short_url = f"https://{api_domain}/{stage}/{short_code}"

                return {
                    'statusCode': 201,
                    'headers': get_rate_limit_headers(ip_address),
                    'body': json.dumps({
                        'short_url': full_short_url,
                        'long_url': long_url,
                        'short_code': short_code
                    })
                }
            except ClientError as e:
                if e.response['Error']['Code'] == 'ConditionalCheckFailedException':
                    # Collision occurred, loop will generate a new code and retry
                    print(f"Collision detected for {short_code}. Retrying... (Attempt {attempt + 1})")
                    continue
                else:
                    # Handle other DynamoDB errors
                    raise e
        
        # If all retries fail
        return {
            'statusCode': 500,
            'headers': get_rate_limit_headers(ip_address),
            'body': json.dumps({'error': 'Failed to generate a unique short code after multiple attempts'})
        }

    except json.JSONDecodeError:
        ip_address = event.get('requestContext', {}).get('identity', {}).get('sourceIp', 'unknown')
        return {
            'statusCode': 400,
            'headers': get_rate_limit_headers(ip_address),
            'body': json.dumps({'error': 'Invalid JSON in request body'})
        }
    except Exception as e:
        print(f"An unexpected error occurred: {e}")
        ip_address = event.get('requestContext', {}).get('identity', {}).get('sourceIp', 'unknown')
        return {
            'statusCode': 500,
            'headers': get_rate_limit_headers(ip_address),
            'body': json.dumps({'error': 'Internal Server Error'})
        }
