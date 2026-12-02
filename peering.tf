resource "aws_vpc_peering_connection" "tokyo_osaka" {
  provider    = aws.tokyo
  vpc_id      = module.customer_profile_vpc.vpc_id
  peer_vpc_id = module.account_vpc.vpc_id
  peer_region = "ap-northeast-3"
  auto_accept = false

  tags = { Name = "tokyo-osaka" }
}

resource "aws_vpc_peering_connection_accepter" "tokyo_osaka" {
  provider                  = aws.osaka
  vpc_peering_connection_id = aws_vpc_peering_connection.tokyo_osaka.id
  auto_accept               = true
}

resource "aws_vpc_peering_connection" "osaka_seoul" {
  provider    = aws.osaka
  vpc_id      = module.account_vpc.vpc_id
  peer_vpc_id = module.statement_vpc.vpc_id
  peer_region = "ap-northeast-2"
  auto_accept = false

  tags = { Name = "osaka-seoul" }
}

resource "aws_vpc_peering_connection_accepter" "osaka_seoul" {
  provider                  = aws.korea
  vpc_peering_connection_id = aws_vpc_peering_connection.osaka_seoul.id
  auto_accept               = true
}

resource "aws_vpc_peering_connection" "tokyo_seoul" {
  provider    = aws.tokyo
  vpc_id      = module.customer_profile_vpc.vpc_id
  peer_vpc_id = module.statement_vpc.vpc_id
  peer_region = "ap-northeast-2"
  auto_accept = false

  tags = { Name = "tokyo-seoul" }
}

resource "aws_vpc_peering_connection_accepter" "tokyo_seoul" {
  provider                  = aws.korea
  vpc_peering_connection_id = aws_vpc_peering_connection.tokyo_seoul.id
  auto_accept               = true
}

/*locals {
  tokyo_peers = {
    "10.2.0.0/16" = aws_vpc_peering_connection_accepter.tokyo_osaka.id
    "10.3.0.0/16" = aws_vpc_peering_connection_accepter.tokyo_seoul.id
  }

  osaka_peers = {
    "10.0.0.0/16" = aws_vpc_peering_connection_accepter.tokyo_osaka.id
    "10.3.0.0/16" = aws_vpc_peering_connection_accepter.osaka_seoul.id
  }

  seoul_peers = {
    "10.0.0.0/16" = aws_vpc_peering_connection_accepter.tokyo_seoul.id
    "10.2.0.0/16" = aws_vpc_peering_connection_accepter.osaka_seoul.id
  }
}*/

locals {
  tokyo_peers = {
    (local.vpc_cidrs.osaka) = aws_vpc_peering_connection_accepter.tokyo_osaka.id
    (local.vpc_cidrs.seoul) = aws_vpc_peering_connection_accepter.tokyo_seoul.id
  }

  osaka_peers = {
    (local.vpc_cidrs.tokyo) = aws_vpc_peering_connection_accepter.tokyo_osaka.id
    (local.vpc_cidrs.seoul) = aws_vpc_peering_connection_accepter.osaka_seoul.id
  }

  seoul_peers = {
    (local.vpc_cidrs.tokyo) = aws_vpc_peering_connection_accepter.tokyo_seoul.id
    (local.vpc_cidrs.osaka) = aws_vpc_peering_connection_accepter.osaka_seoul.id
  }
}

resource "aws_route" "tokyo_private_peering" {
  provider = aws.tokyo
  for_each = {
    for pair in setproduct(
      range(length(module.customer_profile_vpc.private_route_table_ids)),
      keys(local.tokyo_peers)
    ) : "${pair[0]}-${pair[1]}" => pair
  }

  route_table_id            = module.customer_profile_vpc.private_route_table_ids[each.value[0]]
  destination_cidr_block    = each.value[1]
  vpc_peering_connection_id = local.tokyo_peers[each.value[1]]
}

resource "aws_route" "osaka_private_peering" {
  provider = aws.osaka
  for_each = {
    for pair in setproduct(
      range(length(module.account_vpc.private_route_table_ids)),
      keys(local.osaka_peers)
    ) : "${pair[0]}-${pair[1]}" => pair
  }

  route_table_id            = module.account_vpc.private_route_table_ids[each.value[0]]
  destination_cidr_block    = each.value[1]
  vpc_peering_connection_id = local.osaka_peers[each.value[1]]
}

resource "aws_route" "seoul_private_peering" {
  provider = aws.korea
  for_each = {
    for pair in setproduct(
      range(length(module.statement_vpc.private_route_table_ids)),
      keys(local.seoul_peers)
    ) : "${pair[0]}-${pair[1]}" => pair
  }

  route_table_id            = module.statement_vpc.private_route_table_ids[each.value[0]]
  destination_cidr_block    = each.value[1]
  vpc_peering_connection_id = local.seoul_peers[each.value[1]]
}