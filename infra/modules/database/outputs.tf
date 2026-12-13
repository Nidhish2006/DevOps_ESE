output "host" {
  value = aws_db_instance.students.address
}
output "secret_arn" {
  value = aws_db_instance.students.master_user_secret[0].secret_arn
}
