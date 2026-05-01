# 
# node.js Lambda
# 
resource "aws_lambda_function" "api_lambda_node" {
  filename = data.archive_file.node_example.output_path
  function_name = "api_lambda_node"
  role = aws_iam_role.api_lambda_example.arn
  handler = "chewbacca-node-lambda.handler"
  source_code_hash = data.archive_file.node_example.output_base64sha256

  runtime = "nodejs22.x"
}

# Python Lambda
resource "aws_lambda_function" "api_lambda_python" {
  filename = data.archive_file.python_example.output_path
  function_name = "api_lambda_python"
  role = aws_iam_role.api_lambda_example.arn
  handler = "chewbacca-python-lambda.lambda_handler"
  source_code_hash = data.archive_file.python_example.output_base64sha256

  runtime = "python3.13"
}
