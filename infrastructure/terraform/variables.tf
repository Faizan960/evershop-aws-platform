variable "aws_region" {
  description = "Primary AWS region"
  type        = string
  default     = "ap-south-1"
}
variable "project_name" {
  description = "Project tag and resource prefix"
  type        = string
  default     = "evershop-aws-platform"
}
variable "environment" {
  description = "Environment name"
  type        = string
  default     = "lab"
}
variable "vpc_cidr" {
  description = "VPC IPv4 CIDR"
  type        = string
  default     = "10.20.0.0/16"
}
variable "enable_nat_gateway" {
  description = "Create one NAT Gateway for lab outbound access. This has ongoing charges."
  type        = bool
  default     = true
}
