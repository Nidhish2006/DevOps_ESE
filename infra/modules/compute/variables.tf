variable "name" {
  type = string
}
variable "log_group_name" {
  type = string
}
variable "infrastructure_demo" {
  type = bool
}
variable "rehearsal_website" {
  type = bool
}
variable "log_group_arn" {
  type = string
}
variable "environment" {
  type = string
}
variable "region" {
  type = string
}
variable "tags" {
  type = map(string)
}
variable "vpc_id" {
  type = string
}
variable "public_subnets" {
  type = list(string)
}
variable "app_subnets" {
  type = list(string)
}
variable "alb_group" {
  type = string
}
variable "app_group" {
  type = string
}
variable "db_host" {
  type = string
}
variable "db_secret" {
  type = string
}
variable "certificate_arn" {
  type = string
}
variable "artifact_bucket" {
  type = string
}
variable "release_sha" {
  type = string
}
