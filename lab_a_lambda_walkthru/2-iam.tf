data "aws_iam_policy_document" "api_lambda_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

resource "aws_iam_role" "api_lambda_example" {
  name               = "lambda_execution_role"
  assume_role_policy = data.aws_iam_policy_document.api_lambda_role.json
}


resource "aws_iam_role_policy_attachment" "api_lambda_attachment" {
  role               = aws_iam_role.api_lambda_example.name
  policy_arn         = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Package the Lambda function code
data "archive_file" "node_example" {
  type        = "zip"
  source_file = "./scr/chewbacca-node-lambda.js"
  output_path = "./lambda/node.zip"
}

# Package the Lambda function code
data "archive_file" "python_example" {
  type        = "zip"
  source_file = "./scr/chewbacca-python-lambda.py"
  output_path = "./lambda/python.zip"
}