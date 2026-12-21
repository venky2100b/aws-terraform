import sys
import boto3
import json

from awsglue.context import GlueContext
from awsglue.utils import getResolvedOptions
from pyspark.context import SparkContext
from pyspark.sql.types import (
    StructType, StructField, StringType, DecimalType
)
from decimal import Decimal

args = getResolvedOptions(sys.argv, ["JOB_NAME", "SECRET_ARN"])

sc = SparkContext.getOrCreate()
glue_context = GlueContext(sc)
spark = glue_context.spark_session

# Read DynamoDB
dynamodb = boto3.resource("dynamodb", region_name="ap-southeast-2")
table = dynamodb.Table("employees")

items = []
response = table.scan()
items.extend(response.get("Items", []))

while "LastEvaluatedKey" in response:
    response = table.scan(
        ExclusiveStartKey=response["LastEvaluatedKey"]
    )
    items.extend(response.get("Items", []))

print(f"Read {len(items)} records from DynamoDB")

if not items:
    print("No records found. Nothing to write.")
    sys.exit(0)

# Define PostgreSQL-compatible schema
schema = StructType([
    StructField("employee_id", StringType(), False),
    StructField("name", StringType(), True),
    StructField("department", StringType(), True),
    StructField("salary", DecimalType(12, 2), True)
])

rows = [
    (
        str(item["employee_id"]),
        str(item.get("name", "")),
        str(item.get("department", "")),
        Decimal(str(item.get("salary", 0)))
    )
    for item in items
]

df = spark.createDataFrame(rows, schema=schema)

# Retrieve PostgreSQL credentials
secrets = boto3.client("secretsmanager", region_name="ap-southeast-2")
secret = json.loads(
    secrets.get_secret_value(SecretId=args["SECRET_ARN"])["SecretString"]
)

# Write to PostgreSQL
jdbc_url = (
    "jdbc:postgresql://"
    "pipeline-postgres-db.cryews2saaqi.ap-southeast-2.rds.amazonaws.com"
    ":5432/employeedb"
)

df.write \
    .format("jdbc") \
    .option("url", jdbc_url) \
    .option("dbtable", "employees") \
    .option("user", secret["username"]) \
    .option("password", secret["password"]) \
    .option("driver", "org.postgresql.Driver") \
    .mode("append") \
    .save()

print(f"Successfully wrote {len(items)} records to PostgreSQL")