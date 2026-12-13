output "vpc_id" {
  value = aws_vpc.this.id
}
output "public_subnets" {
  value      = [for i in range(2) : aws_subnet.tier["public-${i}"].id]
  depends_on = [aws_route_table_association.tier, aws_route.public, aws_route.app]
}
output "app_subnets" {
  value      = [for i in range(2) : aws_subnet.tier["app-${i}"].id]
  depends_on = [aws_route_table_association.tier, aws_route.public, aws_route.app]
}
output "database_subnets" {
  value      = [for i in range(2) : aws_subnet.tier["db-${i}"].id]
  depends_on = [aws_route_table_association.tier]
}
