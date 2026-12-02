/*module "customer_profile_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.7.3"

  providers = {


    aws = aws.tokyo
  }

  name = "customer-profile-vpc"
  cidr = "10.0.0.0/16"

  azs = ["ap-northeast-1a", "ap-northeast-1c", "ap-northeast-1d"]

  public_subnets  = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnets = ["10.0.201.0/24", "10.0.202.0/24", "10.0.203.0/24"]

  enable_dns_hostnames = true

  enable_nat_gateway = true
  single_nat_gateway = true
}

module "account_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.7.3"

  providers = {
    aws = aws.osaka
  }

  name = "account-vpc"
  cidr = "10.2.0.0/16"

  azs             = ["ap-northeast-3a", "ap-northeast-3b", "ap-northeast-3c"]
  private_subnets = ["10.2.201.0/24", "10.2.202.0/24", "10.2.203.0/24"]

  enable_dns_hostnames = true
  create_igw           = false
  enable_nat_gateway   = false
}

module "statement_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.7.3"

  providers = {
    aws = aws.korea
  }

  name = "statement-vpc"
  cidr = "10.3.0.0/16"

  azs             = ["ap-northeast-2a", "ap-northeast-2b", "ap-northeast-2c"]
  private_subnets = ["10.3.201.0/24", "10.3.202.0/24", "10.3.203.0/24"]

  enable_dns_hostnames = true
  create_igw           = false
  enable_nat_gateway   = false
}*/

locals {
  vpc_cidrs = {
    for region, n in var.vpc_numbers :
    region => cidrsubnet(var.network_cidr, 2, n)
  }

  private_subnet_cidrs = {
    for region, cidr in local.vpc_cidrs :
    region => [for n in var.private_subnet_numbers : cidrsubnet(cidr, 8, n)]
  }

  tokyo_public_subnet_cidrs = [
    for n in var.public_subnet_numbers :
    cidrsubnet(local.vpc_cidrs.tokyo, 8, n)
  ]
}

module "customer_profile_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.7.3"

  providers = {
    aws = aws.tokyo
  }

  name = "customer-profile-vpc"
  cidr = local.vpc_cidrs.tokyo

  azs             = ["ap-northeast-1a", "ap-northeast-1c", "ap-northeast-1d"]
  public_subnets  = local.tokyo_public_subnet_cidrs
  private_subnets = local.private_subnet_cidrs.tokyo

  enable_dns_hostnames = true
  enable_nat_gateway   = true
  single_nat_gateway   = true
}

module "account_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.7.3"

  providers = {
    aws = aws.osaka
  }

  name = "account-vpc"
  cidr = local.vpc_cidrs.osaka

  azs             = ["ap-northeast-3a", "ap-northeast-3b", "ap-northeast-3c"]
  private_subnets = local.private_subnet_cidrs.osaka

  enable_dns_hostnames = true
  create_igw           = false
  enable_nat_gateway   = false
}

module "statement_vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "6.7.3"

  providers = {
    aws = aws.korea
  }

  name = "statement-vpc"
  cidr = local.vpc_cidrs.seoul

  azs             = ["ap-northeast-2a", "ap-northeast-2b", "ap-northeast-2c"]
  private_subnets = local.private_subnet_cidrs.seoul

  enable_dns_hostnames = true
  create_igw           = false
  enable_nat_gateway   = false
}