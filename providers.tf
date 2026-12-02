provider "aws" {
  alias   = "tokyo"
  region  = "ap-northeast-1"
  profile = "thazin"
}

provider "aws" {
  alias   = "osaka"
  region  = "ap-northeast-3"
  profile = "thazin"
}

provider "aws" {
  alias   = "korea"
  region  = "ap-northeast-2"
  profile = "thazin"
}