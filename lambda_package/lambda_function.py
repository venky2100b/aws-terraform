import os
import json
import boto3
import pg8000.dbapi

REGION = os.environ["AWS_REGION"]
TABLE_NAME = os.environ["DYNAMODB_TABLE"]
SECRET_ARN = os.environ["SECRET_ARN"]
DB_HOST = os.environ["DB_HOST"]
DB_NAME = os.environ["DB_NAME"]

dynamodb = boto3.resource("dynamodb", region_name=REGION)
secrets_client = boto3.client("secretsmanager", region_name=REGION)


def lambda_handler(event, context):
    # 1. Read PostgreSQL credentials
    response = secrets_client.get_secret_value(
        SecretId=SECRET_ARN
    )

    credentials = json.loads(response["SecretString"])

    # 2. Connect to PostgreSQL
    connection = pg8000.dbapi.connect(
        host=DB_HOST,
        port=5432,
        database=DB_NAME,
        user=credentials["username"],
        password=credentials["password"],
        timeout=10
    )

    try:
        cursor = connection.cursor()

        # 3. Create employees table
        cursor.execute("""
            CREATE TABLE IF NOT EXISTS employees (
                employee_id VARCHAR(50) PRIMARY KEY,
                name VARCHAR(100),
                department VARCHAR(100),
                salary NUMERIC(12, 2)
            )
        """)

        # 4. Read DynamoDB records
        table = dynamodb.Table(TABLE_NAME)
        items = []

        response = table.scan()
        items.extend(response.get("Items", []))

        while "LastEvaluatedKey" in response:
            response = table.scan(
                ExclusiveStartKey=response["LastEvaluatedKey"]
            )
            items.extend(response.get("Items", []))

        # 5. Insert or update employees
        for item in items:
            cursor.execute("""
                INSERT INTO employees (
                    employee_id,
                    name,
                    department,
                    salary
                )
                VALUES (%s, %s, %s, %s)
                ON CONFLICT (employee_id)
                DO UPDATE SET
                    name = EXCLUDED.name,
                    department = EXCLUDED.department,
                    salary = EXCLUDED.salary
            """, (
                item["employee_id"],
                item.get("name"),
                item.get("department"),
                item.get("salary")
            ))

        connection.commit()

        print(f"Successfully processed {len(items)} employees")

        return {
            "statusCode": 200,
            "body": json.dumps({
                "message": "DynamoDB to PostgreSQL completed",
                "records_processed": len(items)
            })
        }

    except Exception:
        connection.rollback()
        raise

    finally:
        connection.close()