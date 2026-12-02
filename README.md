# Multi-Region VPC Peering with Terraform Module

This lab sends a retail banking request through three AWS Regions. A client calls Customer Profile in Tokyo, which calls Account in Osaka, which calls Statement in Seoul. Each service runs Fake Service on a private EC2 instance and includes its downstream response in the returned JSON.

## Architecture

| Service | AWS Region | VPC CIDR | Load balancer | EC2 port |
|---|---|---|---|---|
| Customer Profile | Tokyo (`ap-northeast-1`) | `10.0.0.0/16` | Public ALB, HTTP 80 | `9091` |
| Account | Osaka (`ap-northeast-3`) | `10.2.0.0/16` | Internal ALB, HTTP 80 | `9092` |
| Statement | Seoul (`ap-northeast-2`) | `10.3.0.0/16` | Internal ALB, HTTP 80 | `9093` |

Terraform provisions each VPC with `terraform-aws-modules/vpc/aws` version `6.7.3`. Each VPC has three private subnets and one EC2 service instance. Tokyo also has two public subnets for the public ALB and a single NAT gateway.

All three VPC pairs have inter-region peering connections and private routes in both directions. The application request exercises the Tokyo–Osaka and Osaka–Seoul connections. A direct Tokyo–Seoul traffic test remains pending.

## Deploy

1. Configure the AWS profile referenced in `providers.tf`. The lab uses `thazin`.
2. Prepare a regional Packer AMI for each service. The Tokyo and Osaka AMIs need Docker and the `nicholasjackson/fake-service:v0.26.2` image preloaded. The Seoul AMI must start Statement on port `9093` at boot.
3. Copy the example configuration and set the three regional AMI IDs in `terraform.tfvars`.

   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

4. Initialize Terraform, review the plan, and apply it.

   ```bash
   terraform init
   terraform validate
   terraform plan -out=deploy.tfplan
   terraform apply deploy.tfplan
   ```

The example uses `10.0.0.0/14` as the base CIDR. Terraform derives the three VPC ranges with `cidrsubnet()` using network numbers `0`, `2`, and `3`. Private subnet numbers `201`, `202`, and `203` produce three `/24` subnets in each VPC.

## Verify the service chain

From the Terraform project directory, call the Tokyo public ALB.

```bash
url=$(terraform output -raw customer_profile_url)
curl -fsS --max-time 20 "$url" | python3 -m json.tool
```

Follow `upstream_calls` in the response from `customer-profile` to `account` and then to `statement`. In the recorded run, all three services returned `code: 200`. The innermost response identifies the Seoul Statement endpoint.

[View the recorded JSON response](evidence/service-chain.json)

To see the same request in the Fake Service UI, open the public ALB URL with `/ui` appended. On macOS:

```bash
open "$(terraform output -raw customer_profile_url)/ui"
```

## Clean up

When finished, run `terraform destroy` from the same project directory and workspace. Review the deletion plan before confirming. Packer AMIs and snapshots created separately are managed independently.