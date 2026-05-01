# chewbacca-api — AWS Lambda + API Gateway

Dual-endpoint REST API deployed with Terraform. Two Lambda functions (Node.js and Python) are exposed through a single API Gateway, returning JSON responses via HTTP GET.

---

## Architecture

```
Browser / curl
      │  GET /dev/node  or  GET /dev/python
      ▼
API Gateway  (chewbacca-api — REGIONAL)
      │
      ├── /node  ──► Lambda: api_lambda_node   (Node.js 22.x)
      │
      └── /python ──► Lambda: api_lambda_python (Python 3.13)
```

API Gateway uses **AWS_PROXY** integration — the full HTTP request is forwarded to Lambda as a JSON event, and Lambda's return value is sent directly back to the caller with no transformation.

---

## Endpoints

| Path | Runtime | Handler |
|------|---------|---------|
| `GET /dev/node` | Node.js 22.x | `chewbacca-node-lambda.handler` |
| `GET /dev/python` | Python 3.13 | `chewbacca-python-lambda.lambda_handler` |

Both endpoints accept an optional `?name=YourName` query parameter.  
Auth: **NONE** — publicly accessible.

After `terraform apply`, the full URLs are printed as outputs:

```
node_endpoint   = "https://<api-id>.execute-api.us-east-1.amazonaws.com/dev/node"
python_endpoint = "https://<api-id>.execute-api.us-east-1.amazonaws.com/dev/python"
```

---

## Project Structure

```
Lambda/
├── scr/
│   ├── chewbacca-node-lambda.js        # Node.js Lambda source
│   └── chewbacca-python-lambda.py      # Python Lambda source
├── lambda/                             # Auto-generated zips (do not edit)
│   ├── node.zip
│   └── python.zip
├── 1-auth.tf                           # Provider declarations
├── 2-iam.tf                            # IAM role, policy, archive_file data sources
├── 3-function.tf                       # aws_lambda_function resources
├── 4-api-gateway.tf                    # API Gateway, methods, integrations, outputs
├── terraform.tfstate                   # Live state — source of truth
└── .terraform/                         # Provider binaries — do not commit
```

---

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install) v1.5+
- AWS CLI configured with IAM, Lambda, and API Gateway permissions
- AWS region: `us-east-1`

---

## Deploy

```bash
# 1. Clone / navigate to project
cd ~/Documents/TheoWAF/class7/Lambda

# 2. Verify source files are in place
ls scr/
# chewbacca-node-lambda.js  chewbacca-python-lambda.py

# 3. Create the zip output folder if it doesn't exist
mkdir -p lambda

# 4. Initialize Terraform (downloads providers)
terraform init

# 5. Preview the plan — expect 15 resources to create, 0 errors
terraform plan

# 6. Apply
terraform apply
# Type 'yes' when prompted

# 7. Note the output URLs
terraform output
```

---

## Test

```bash
# Browser — paste either URL directly
https://<api-id>.execute-api.us-east-1.amazonaws.com/dev/node?name=Jorun
https://<api-id>.execute-api.us-east-1.amazonaws.com/dev/python?name=Jorun

# curl
curl -s "https://<api-id>.execute-api.us-east-1.amazonaws.com/dev/node?name=Jorun"
curl -s "https://<api-id>.execute-api.us-east-1.amazonaws.com/dev/python?name=Jorun"
```

**Node response:**
```json
{ "message": "HELLO JORUN FROM NODE!" }
```

**Python response:**
```json
{
  "message": "Hello Jorun from Python!",
  "timestamp": "2026-04-30T19:00:00.000000"
}
```

---

## Redeploy After Code Changes

Terraform detects code changes automatically via `source_code_hash`. The deployment `triggers` block forces a new API Gateway snapshot whenever integrations or methods change.

```bash
# Edit scr/chewbacca-node-lambda.js or scr/chewbacca-python-lambda.py
terraform apply   # detects the change, re-zips, re-uploads, redeploys
```

---

## Teardown

```bash
terraform destroy
# Type 'yes' — removes all 15 AWS resources
```

> Source files in `scr/` and Terraform state are **not** affected. You can redeploy at any time.

---

## Terraform Resources Created (15 total)

| Resource | Type | Purpose |
|----------|------|---------|
| `aws_iam_role.api_lambda_example` | IAM Role | Lambda execution identity |
| `aws_iam_role_policy_attachment.api_lambda_attachment` | IAM Policy | Grants CloudWatch log write access |
| `aws_lambda_function.api_lambda_node` | Lambda | Node.js function |
| `aws_lambda_function.api_lambda_python` | Lambda | Python function |
| `aws_api_gateway_rest_api.main` | API Gateway | Top-level container (`chewbacca-api`) |
| `aws_api_gateway_resource.node` | Resource | `/node` path segment |
| `aws_api_gateway_resource.python` | Resource | `/python` path segment |
| `aws_api_gateway_method.node_get` | Method | `GET /node` |
| `aws_api_gateway_method.python_get` | Method | `GET /python` |
| `aws_api_gateway_integration.node` | Integration | AWS_PROXY → Node Lambda |
| `aws_api_gateway_integration.python` | Integration | AWS_PROXY → Python Lambda |
| `aws_lambda_permission.allow_apigw_node` | Permission | Allows API GW to invoke Node Lambda |
| `aws_lambda_permission.allow_apigw_python` | Permission | Allows API GW to invoke Python Lambda |
| `aws_api_gateway_deployment.main` | Deployment | Immutable API config snapshot |
| `aws_api_gateway_stage.dev` | Stage | Live `/dev` URL prefix |

---

## Provider Versions

| Provider | Version |
|----------|---------|
| `hashicorp/aws` | `~> 6.0` |
| `hashicorp/archive` | `2.7.1` |
