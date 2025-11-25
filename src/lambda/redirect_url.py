import json
import os
import boto3

# Initialize DynamoDB client
dynamodb = boto3.resource('dynamodb')
table_name = os.environ.get('DYNAMODB_TABLE')
table = dynamodb.Table(table_name)

def lambda_handler(event, context):
    """
    Handles GET requests to redirect a short URL to its long URL.
    Extracts the short_code from the path parameters.
    """
    try:
        path_params = event.get('pathParameters', {})
        short_code = path_params.get('short_code')

        if not short_code:
            return {
                'statusCode': 400,
                'headers': {
                    'Content-Type': 'application/json',
                    'Access-Control-Allow-Origin': '*'
                },
                'body': json.dumps({'error': 'short_code path parameter is missing'})
            }

        response = table.get_item(
            Key={'short_code': short_code}
        )

        item = response.get('Item')
        if not item:
            return {
                'statusCode': 404,
                'headers': {
                    'Content-Type': 'application/json',
                    'Access-Control-Allow-Origin': '*'
                },
                'body': json.dumps({'error': 'Short URL not found'})
            }

        long_url = item.get('long_url')
        
        # Increment click count
        try:
            table.update_item(
                Key={'short_code': short_code},
                UpdateExpression='ADD click_count :inc',
                ExpressionAttributeValues={':inc': 1}
            )
        except Exception as e:
            print(f"Failed to update click count: {e}")

        # Return the 301 redirect response
        return {
            'statusCode': 301,
            'headers': {
                'Location': long_url,
                'Access-Control-Allow-Origin': '*'
            },
            'body': ''
        }

    except Exception as e:
        print(f"An unexpected error occurred: {e}")
        return {
            'statusCode': 500,
            'headers': {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*'
            },
            'body': json.dumps({'error': 'Internal Server Error'})
        }
