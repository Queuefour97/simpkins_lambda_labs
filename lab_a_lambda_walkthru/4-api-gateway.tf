#
# REST API — top-level container
# 
resource "aws_api_gateway_rest_api" "main" {
  name = "chewbacca-api"
  endpoint_configuration {
    types = ["REGIONAL"]
  }
}

# 
# RESOURCES  (URL path segments)
#
# /node  — path segment for the Node.js Lambda
resource "aws_api_gateway_resource" "node" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id = aws_api_gateway_rest_api.main.root_resource_id
  path_part = "node"
}

# /python  — path segment for the Python Lambda
resource "aws_api_gateway_resource" "python" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_rest_api.main.root_resource_id
  path_part   = "python"
}

# 
# METHODS  (HTTP verbs on each resource)
# 
# GET /node
resource "aws_api_gateway_method" "node_get" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = aws_api_gateway_resource.node.id

  # The HTTP verb a caller uses to hit this endpoint.
  http_method = "GET"

  # NONE = no auth required; the endpoint is publicly callable.
  # Alternatives: AWS_IAM (SigV4 signed requests) or COGNITO_USER_POOLS.
  authorization = "NONE"
}

# GET /python
resource "aws_api_gateway_method" "python_get" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = aws_api_gateway_resource.python.id
  http_method = "GET"
  authorization = "NONE"
}

# 
# INTEGRATIONS  (how API Gateway calls the back end)
# 
# GET /node  →  Node Lambda
resource "aws_api_gateway_integration" "node" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  resource_id = aws_api_gateway_resource.node.id

  # Must match the method's http_method exactly.
  http_method = aws_api_gateway_method.node_get.http_method

  # AWS_PROXY = "Lambda Proxy Integration".
  # API Gateway forwards the entire HTTP request as a JSON event to Lambda
  # and returns whatever Lambda returns directly to the caller.
  # No mapping templates needed — the simplest and most common pattern.
  type = "AWS_PROXY"

  # Lambda is always invoked via POST internally, even when the caller uses GET.
  # AWS requires this for AWS_PROXY integrations.
  integration_http_method = "POST"

  # The ARN of the Lambda function to invoke.
  # arn:aws:apigateway:<region>:lambda:path/2015-03-31/functions/<lambda-arn>/invocations
  uri = aws_lambda_function.api_lambda_node.invoke_arn
}

# GET /python  →  Python Lambda
resource "aws_api_gateway_integration" "python" {
  rest_api_id             = aws_api_gateway_rest_api.main.id
  resource_id             = aws_api_gateway_resource.python.id
  http_method             = aws_api_gateway_method.python_get.http_method
  type                    = "AWS_PROXY"
  integration_http_method = "POST"
  uri                     = aws_lambda_function.api_lambda_python.invoke_arn
}

# 
# LAMBDA PERMISSIONS
# Allow API Gateway to invoke each Lambda function.
# Without this, API Gateway gets a 403 from Lambda even if IAM looks fine.
# 
resource "aws_lambda_permission" "allow_apigw_node" {
  # A unique label for this permission statement inside the Lambda policy.
  statement_id = "AllowAPIGatewayInvokeNode"

  # The action API Gateway needs.
  action = "lambda:InvokeFunction"

  # Which Lambda function receives this permission.
  function_name = aws_lambda_function.api_lambda_node.function_name

  # The AWS service being granted permission (API Gateway's service principal).
  principal = "apigateway.amazonaws.com"

  # Restrict this permission to requests that come from THIS API's /node GET method only.
  # Format: arn:aws:execute-api:<region>:<account>:<api-id>/<stage>/<method>/<resource>
  # The wildcard (*/*/*) allows any stage, method, and resource path — tighten in production.
  source_arn = "${aws_api_gateway_rest_api.main.execution_arn}/*/*"
}

resource "aws_lambda_permission" "allow_apigw_python" {
  statement_id  = "AllowAPIGatewayInvokePython"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.api_lambda_python.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.main.execution_arn}/*/*"
}

# 
# DEPLOYMENT  (snapshot of the API configuration)
# 
resource "aws_api_gateway_deployment" "main" {
  # The API to deploy.
  rest_api_id = aws_api_gateway_rest_api.main.id

  # Terraform needs to know that the deployment depends on both integrations
  # being complete before it tries to deploy — otherwise it can deploy an
  # incomplete API and the endpoints return 500s.
  depends_on = [
    aws_api_gateway_integration.node,
    aws_api_gateway_integration.python,
  ]

  # Force a new deployment whenever any integration or method changes.
  # Without this, Terraform re-uses the old deployment snapshot and your
  # code/config changes never go live.
  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_integration.node,
      aws_api_gateway_integration.python,
      aws_api_gateway_method.node_get,
      aws_api_gateway_method.python_get,
    ]))
  }

  # Deployments are immutable snapshots; create the new one before
  # destroying the old one so there's no downtime.
  lifecycle {
    create_before_destroy = true
  }
}

# 
# STAGE  (a named, invokable version of a deployment)
# 
resource "aws_api_gateway_stage" "dev" {
  # Link this stage to the deployment snapshot above.
  deployment_id = aws_api_gateway_deployment.main.id
  rest_api_id   = aws_api_gateway_rest_api.main.id

  # The stage name becomes part of the URL:
  # https://<api-id>.execute-api.<region>.amazonaws.com/dev/node
  stage_name = "dev"
}

# 
# OUTPUTS  (clickable URLs printed after terraform apply)
# 
output "node_endpoint" {
  description = "Invoke URL for the Node.js Lambda"
  # invoke_url is the full base URL for the stage.
  # We append the resource path to get the full endpoint.
  value = "${aws_api_gateway_stage.dev.invoke_url}/node"
}

output "python_endpoint" {
  description = "Invoke URL for the Python Lambda"
  value = "${aws_api_gateway_stage.dev.invoke_url}/python"
}
