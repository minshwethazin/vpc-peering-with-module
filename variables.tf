variable "network_cidr" {
  type = string
}

variable "vpc_numbers" {
  type = object({
    tokyo = number
    osaka = number
    seoul = number
  })
}

variable "public_subnet_numbers" {
  type = list(number)
}

variable "private_subnet_numbers" {
  type = list(number)
}